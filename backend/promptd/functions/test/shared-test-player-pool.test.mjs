import test from 'node:test';
import assert from 'node:assert/strict';
import {SharedTestPlayerPool,validSharedIdentity,SHARED_LEASE_MS} from '../src/shared-test-player-pool.mjs';
function fixture(){
 let now=1000,queue=Promise.resolve();
 const ids=Array.from({length:20},(_,i)=>`promptd-shared-${String(i+1).padStart(2,'0')}`);
 const docs={'promptdTestPool/access':{authorizedUids:['a','b','c','d','e','f']},'promptdSharedPool/state':{slots:Object.fromEntries(ids.map(uid=>[uid,{username:uid,expiresAtMs:0,notBeforeMs:0,ownerUid:null}]))}};
 for(const uid of ids)docs[`promptdSharedCredentials/${uid}`]={email:`${uid}@test.invalid`,password:'fixture-only'};
 const db={doc:path=>({path,get:async()=>({data:()=>structuredClone(docs[path])})}),runTransaction:fn=>{const result=queue.then(async()=>{const writes=[];const value=await fn({get:r=>r.get(),set:(r,d)=>writes.push([r.path,d])});for(const [p,d]of writes)docs[p]=structuredClone(d);return value;});queue=result.catch(()=>{});return result;}};
 const pool=new SharedTestPlayerPool(db,()=>now);
 return{ids,docs,pool,advance:ms=>now+=ms,call:(uid,action,extra={})=>pool.manage({uid},{action,...extra}),identity:uid=>({uid,token:{auth_time:Math.ceil(now/1000)}})};
}
test('five concurrent groups of four fill twenty distinct accounts; sixth waits',async()=>{
 const f=fixture();const groups=await Promise.all(['a','b','c','d','e'].map(u=>f.call(u,'reserve',{count:4})));
 assert.equal(new Set(groups.flatMap(g=>g.players.map(p=>p.uid))).size,20);
 await assert.rejects(f.call('f','reserve',{count:4}),e=>e.code==='resource-exhausted');
});
test('round robin skips busy accounts and continues after released accounts',async()=>{
 const f=fixture();const a=await f.call('a','reserve',{count:4});await f.call('a','release');
 const b=await f.call('b','reserve',{count:4});assert.equal(b.players[0].uid,f.ids[4]);
 await f.call('c','reserve',{count:8});const d=await f.call('d','reserve',{count:8});
 assert.deepEqual(d.players.map(p=>p.uid),[...f.ids.slice(16),...a.players.map(p=>p.uid)]);
 assert.deepEqual((await f.call('d','resume')).players,d.players);
 assert.deepEqual((await f.call('b','reserve',{count:4})).players,b.players);
});
test('credentials are scoped to assigned players and never use Auth admin operations',async()=>{
 const f=fixture();const a=await f.call('a','reserve',{count:4});const b=await f.call('b','reserve',{count:4});
 await assert.rejects(f.call('b','credentials',{uid:a.players[0].uid}),e=>e.code==='permission-denied');
 const credentials=await f.call('a','credentials',{uid:a.players[0].uid});assert.equal(credentials.signInDelayMs,1000);
 assert.equal(credentials.password,'fixture-only');assert.ok(!JSON.stringify(a).includes('password'));
 f.advance(1000);const identity=f.identity(a.players[0].uid);
 await f.pool.manage(identity,{action:'credentials',uid:a.players[1].uid});
});
test('release and reassignment reject previous login even in the same second',async()=>{
 const f=fixture();const a=await f.call('a','reserve',{count:8});f.advance(1000);const old=f.identity(a.players[0].uid);
 await f.pool.assertIdentity(old);await f.call('a','release');
 await f.call('b','reserve',{count:8});await f.call('c','reserve',{count:8});
 assert.equal(validSharedIdentity(old,f.docs['promptdSharedPool/state'].slots,2000),false);
 await assert.rejects(f.pool.manage(old,{action:'renew'}),e=>e.code==='permission-denied');
});
test('abandoned leases expire without password changes',async()=>{
 const f=fixture();const a=await f.call('a','reserve',{count:4});f.advance(1000);const old=f.identity(a.players[0].uid);
 f.advance(SHARED_LEASE_MS);await assert.rejects(f.pool.assertIdentity(old),e=>e.code==='permission-denied');
 assert.equal(f.docs[`promptdSharedCredentials/${a.players[0].uid}`].password,'fixture-only');
});
test('reject unauthenticated, unauthorized and invalid counts',async()=>{
 const f=fixture();await assert.rejects(f.pool.manage(null,{action:'reserve',count:4}),e=>e.code==='unauthenticated');
 await assert.rejects(f.call('outsider','reserve',{count:4}),e=>e.code==='permission-denied');
 for(const count of [3,9,20,4.5,'4'])await assert.rejects(f.call('a','reserve',{count}),e=>e.code==='invalid-argument');
});
