import test from 'node:test';
import assert from 'node:assert/strict';
import {TestPlayerPool, validPoolIdentity, LEASE_MS} from '../src/test-player-pool.mjs';
function fixture() {
  let time = 1000, queue = Promise.resolve();
  const docs = {'promptdTestPool/access': {authorizedUids: ['a','b','c','d','e']}, 'promptdTestPool/state': {slots: Object.fromEntries(Array.from({length:16}, (_,i)=>[`promptd-pool-${i+1}`, {username:`Player ${i+1}`, expiresAtMs:0}]))}};
  const db = {doc: path => ({path, get: async()=>({data:()=>structuredClone(docs[path])})}), runTransaction: action => {
    const result = queue.then(async()=>{ const writes = []; const value = await action({get: ref=>ref.get(), set:(ref,data)=>writes.push([ref.path, data])}); for (const [path,data] of writes) docs[path]=structuredClone(data); return value; });
    queue=result.catch(()=>{}); return result;
  }};
  const minted=[];
  const pool=new TestPlayerPool(db, {createCustomToken:async(uid,claims)=>{minted.push({uid,claims});return 'test-token';}}, ()=>time);
  return {pool, docs, minted, advance:ms=>time+=ms, current:()=>time,
    call:(uid, action, extra={})=>pool.manage({uid,token:{}},{action,...extra}),
    identity:uid=>({uid,token:{promptdPoolLease:docs['promptdTestPool/state'].slots[uid].leaseId}})};
}
const rejects = (promise,code)=>assert.rejects(promise,e=>e.code===code);
test('two simultaneous eight-player reservations never overlap; pool exhaustion does not steal',async()=>{
 const f=fixture(); const [a,b]=await Promise.all([f.call('a','reserve',{count:8}),f.call('b','reserve',{count:8})]);
 assert.equal(new Set([...a.players,...b.players].map(p=>p.uid)).size,16);
 await rejects(f.call('c','reserve',{count:4}),'resource-exhausted');
 assert.deepEqual((await f.call('a','resume')).players,a.players);
});
test('four testers can reserve four players each',async()=>{
 const f=fixture(); const results=await Promise.all(['a','b','c','d'].map(uid=>f.call(uid,'reserve',{count:4})));
 assert.equal(new Set(results.flatMap(r=>r.players.map(p=>p.uid))).size,16);
});
test('repeat reserve is idempotent and resize cannot leak players',async()=>{
 const f=fixture();const a=await f.call('a','reserve',{count:4});assert.deepEqual((await f.call('a','reserve',{count:4})).players,a.players);
 await rejects(f.call('a','reserve',{count:8}),'failed-precondition');
});
test('requires an authorized identity and validates player count',async()=>{
 const f=fixture();await rejects(f.pool.manage(null,{action:'reserve',count:4}),'unauthenticated');
 await rejects(f.call('stranger','reserve',{count:4}),'permission-denied');
 for(const count of [0,3,9,16,4.5,'4',null])await rejects(f.call('a','reserve',{count}),'invalid-argument');
 await rejects(f.call('a','unknown'),'invalid-argument');
});
test('token only targets caller lease; never personal accounts or another tester',async()=>{
 const f=fixture();const a=await f.call('a','reserve',{count:4});const b=await f.call('b','reserve',{count:4});
 for(const uid of ['a',b.players[0].uid,'promptd-pool-99'])await rejects(f.call('a','token',{uid}),'permission-denied');
 const uid=a.players[0].uid;assert.equal((await f.call('a','token',{uid})).token,'test-token');
 assert.equal(f.minted[0].uid,uid);assert.ok(f.minted[0].claims.promptdPoolLease);
});
test('a leased player can switch within its own session and renew it',async()=>{
 const f=fixture();const a=await f.call('a','reserve',{count:4});const identity=f.identity(a.players[0].uid);
 f.advance(100);const renewed=await f.pool.manage(identity,{action:'renew'});assert.equal(renewed.expiresAtMs,f.current()+LEASE_MS);
 await f.pool.manage(identity,{action:'token',uid:a.players[1].uid});assert.equal(f.minted.length,1);
});
test('release frees players immediately; previous token is invalid after reassignment',async()=>{
 const f=fixture();const a=await f.call('a','reserve',{count:8});const old=f.identity(a.players[0].uid);
 await f.pool.manage(old,{action:'release'});await f.call('b','reserve',{count:8});
 assert.equal(validPoolIdentity(old,f.docs['promptdTestPool/state'].slots,f.current()),false);
 await rejects(f.pool.manage(old,{action:'token',uid:a.players[1].uid}),'permission-denied');
 await rejects(f.pool.assertIdentity(old),'permission-denied');
});
test('abandoned leases expire; expired holders cannot revive or release reassigned players',async()=>{
 const f=fixture();const a=await f.call('a','reserve',{count:8});const old=f.identity(a.players[0].uid);f.advance(LEASE_MS);
 await rejects(f.pool.manage(old,{action:'renew'}),'permission-denied');
 await f.call('b','reserve',{count:8});await rejects(f.pool.manage(old,{action:'release'}),'permission-denied');
});
test('normal player identity checks do not read Firestore or change auth',async()=>{
 const pool=new TestPlayerPool({doc:()=>{throw Error('Unexpected database read');}},null);
 await pool.assertIdentity({uid:'ordinary-user',token:{}});
});
test('missing or forged lease claims fail closed',async()=>{
 const f=fixture();const a=await f.call('a','reserve',{count:4});const uid=a.players[0].uid;
 for(const token of [{},{promptdPoolLease:'forged'}])await rejects(f.pool.manage({uid,token},{action:'resume'}),'permission-denied');
});
test('removing tester access stops new tokens even during an existing lease',async()=>{
 const f=fixture();const a=await f.call('a','reserve',{count:4});const identity=f.identity(a.players[0].uid);
 f.docs['promptdTestPool/access'].authorizedUids=[];
 await rejects(f.pool.manage(identity,{action:'token',uid:a.players[1].uid}),'permission-denied');
});
test('missing cloud token-signing permission produces an actionable error',async()=>{
 const f=fixture();const a=await f.call('a','reserve',{count:4});
 f.pool.auth.createCustomToken=async()=>{throw Object.assign(new Error('Permission iam.serviceAccounts.signBlob denied'),{code:'auth/insufficient-permission'});};
 await assert.rejects(f.call('a','token',{uid:a.players[0].uid}),e=>e.code==='failed-precondition'&&e.message.includes('administrator'));
});
