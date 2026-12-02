const {before,after,beforeEach,test}=require('node:test');
const {readFileSync}=require('node:fs');
const {resolve}=require('node:path');
const {initializeTestEnvironment,assertSucceeds,assertFails}=require('@firebase/rules-unit-testing');
const {doc,setDoc,getDoc}=require('firebase/firestore');
const {ref,uploadBytes}=require('firebase/storage');
let env;
const uid='promptd-pool-01';
before(async()=>{env=await initializeTestEnvironment({projectId:'demo-socialdeck-pool',
  firestore:{host:'127.0.0.1',port:8087,rules:readFileSync(resolve(__dirname,'../../firestore.rules'),'utf8')},
  storage:{host:'127.0.0.1',port:9197,rules:readFileSync(resolve(__dirname,'../../storage.rules'),'utf8')}});});
after(async()=>{await env?.cleanup();});
beforeEach(async()=>{
 await env.clearFirestore();
 await env.withSecurityRulesDisabled(async ctx=>{
  await setDoc(doc(ctx.firestore(),'promptdTestPool/state'),{slots:{[uid]:{leaseId:'current',ownerUid:'tester',expiresAtMs:Date.now()+60000}}});
 });
});
test('ordinary user keeps profile access but cannot access another profile',async()=>{
 const db=env.authenticatedContext('normal').firestore();
 await assertSucceeds(setDoc(doc(db,'users/normal'),{privateField:true}));
 await assertFails(setDoc(doc(db,'users/other'),{privateField:true}));
});
test('active pool lease can save profile and decks',async()=>{
 const db=env.authenticatedContext(uid,{promptdPoolLease:'current'}).firestore();
 await assertSucceeds(setDoc(doc(db,'users',uid),{privateField:true}));
 await assertSucceeds(setDoc(doc(db,'users',uid,'partyDecks','one'),{name:'Deck'}));
});
test('claimless, forged and expired pool leases cannot write',async()=>{
 for(const claims of [{},{promptdPoolLease:'old'}]){
  await assertFails(setDoc(doc(env.authenticatedContext(uid,claims).firestore(),'users',uid),{privateField:true}));
 }
 await env.withSecurityRulesDisabled(ctx=>setDoc(doc(ctx.firestore(),'promptdTestPool/state'),{slots:{[uid]:{leaseId:'current',expiresAtMs:1}}}));
 await assertFails(setDoc(doc(env.authenticatedContext(uid,{promptdPoolLease:'current'}).firestore(),'users',uid),{privateField:true}));
});
test('released session cannot read private data after reassignment',async()=>{
 const old=env.authenticatedContext(uid,{promptdPoolLease:'current'}).firestore();
 await assertSucceeds(setDoc(doc(old,'users',uid),{privateField:true}));
 await env.withSecurityRulesDisabled(ctx=>setDoc(doc(ctx.firestore(),'promptdTestPool/state'),{slots:{[uid]:{leaseId:'new',expiresAtMs:Date.now()+60000}}}));
 await assertFails(getDoc(doc(old,'users',uid)));
 await assertSucceeds(getDoc(doc(env.authenticatedContext(uid,{promptdPoolLease:'new'}).firestore(),'users',uid)));
});
test('pool state and allowlist cannot be read or edited by clients',async()=>{
 for(const ctx of [env.authenticatedContext('normal'),env.authenticatedContext(uid,{promptdPoolLease:'current'})]){
  for(const path of ['promptdTestPool/state','promptdTestPool/access']){
   await assertFails(getDoc(doc(ctx.firestore(),path)));
   await assertFails(setDoc(doc(ctx.firestore(),path),{authorizedUids:['normal']}));
  }
 }
});
test('storage allows normal and current-lease uploads, rejects stale lease',async()=>{
 for(const [id,claims,allowed] of [['normal',{},true],[uid,{promptdPoolLease:'current'},true],[uid,{promptdPoolLease:'old'},false]]){
  const promise=uploadBytes(ref(env.authenticatedContext(id,claims).storage(),`users/${id}/profile/test`),new Uint8Array([1,2,3]));
  await (allowed?assertSucceeds(promise):assertFails(promise));
 }
});
