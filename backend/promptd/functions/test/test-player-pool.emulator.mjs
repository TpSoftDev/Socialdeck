// Run explicitly with FIRESTORE_EMULATOR_HOST; never connects to a real project.
import test from 'node:test';
import assert from 'node:assert/strict';
import {initializeApp} from 'firebase-admin/app';
import {getFirestore} from 'firebase-admin/firestore';
import {TestPlayerPool} from '../src/test-player-pool.mjs';
if (!process.env.FIRESTORE_EMULATOR_HOST) throw Error('Firestore emulator required');
const app=initializeApp({projectId:'demo-socialdeck-pool'},'pool-transactions');
const db=getFirestore(app);
test('actual Firestore transactions allocate sixteen slots without overlap under contention',async()=>{
 await db.doc('promptdTestPool/access').set({authorizedUids:['a','b','c','d','e']});
 await db.doc('promptdTestPool/state').set({slots:Object.fromEntries(Array.from({length:16},(_,i)=>[
  `promptd-pool-${String(i+1).padStart(2,'0')}`,{username:`Player ${i+1}`,expiresAtMs:0}
 ]))});
 const pool=new TestPlayerPool(db,{createCustomToken:async()=> 'local-test-only'});
 const reserve=uid=>pool.manage({uid},{action:'reserve',count:4});
 const results=await Promise.all(['a','b','c','d'].map(reserve));
 assert.equal(new Set(results.flatMap(r=>r.players.map(p=>p.uid))).size,16);
 await assert.rejects(reserve('e'),e=>e.code==='resource-exhausted');
 await pool.manage({uid:'b'},{action:'release'});
 assert.deepEqual((await reserve('e')).players,results[1].players);
 const sameOwner=await Promise.all([reserve('a'),reserve('a')]);
 assert.deepEqual(sameOwner[0].players,sameOwner[1].players);
 await db.terminate();
});
