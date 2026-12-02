const {before,after,beforeEach,test}=require('node:test');
const {readFileSync}=require('node:fs');const {resolve}=require('node:path');
const {initializeTestEnvironment,assertSucceeds,assertFails}=require('@firebase/rules-unit-testing');
const {doc,setDoc,getDoc}=require('firebase/firestore');
const {ref,uploadBytes}=require('firebase/storage');
let env;const uid='promptd-shared-01';
before(async()=>{env=await initializeTestEnvironment({projectId:'demo-socialdeck-pool',firestore:{host:'127.0.0.1',port:8087,rules:readFileSync(resolve(__dirname,'../../firestore.rules'),'utf8')},storage:{host:'127.0.0.1',port:9197,rules:readFileSync(resolve(__dirname,'../../storage.rules'),'utf8')}});});
after(async()=>env?.cleanup());
beforeEach(async()=>{await env.clearFirestore();await env.withSecurityRulesDisabled(ctx=>setDoc(doc(ctx.firestore(),'promptdSharedPool/state'),{slots:{[uid]:{ownerUid:'tester',expiresAtMs:Date.now()+60000,notBeforeMs:2000}}}));});
test('new password sign-in can read/write owned data, earlier session cannot',async()=>{
 const current=env.authenticatedContext(uid,{auth_time:2}).firestore();
 await assertSucceeds(setDoc(doc(current,'users',uid),{private:true}));
 const old=env.authenticatedContext(uid,{auth_time:1}).firestore();
 await assertFails(getDoc(doc(old,'users',uid)));
 await assertFails(setDoc(doc(old,'users',uid),{private:true}));
});
test('shared credentials and assignments remain server-only',async()=>{
 for(const who of ['normal',uid])for(const path of ['promptdSharedPool/state','promptdSharedCredentials/'+uid]){
  const db=env.authenticatedContext(who,{auth_time:2}).firestore();
  await assertFails(getDoc(doc(db,path)));await assertFails(setDoc(doc(db,path),{password:'no'}));
 }
});
test('Storage accepts fresh sign-in and denies stale or released sessions',async()=>{
 const put=time=>uploadBytes(ref(env.authenticatedContext(uid,{auth_time:time}).storage(),`users/${uid}/profile/check`),new Uint8Array([1]));
 await assertSucceeds(put(2));await assertFails(put(1));
 await env.withSecurityRulesDisabled(ctx=>setDoc(doc(ctx.firestore(),'promptdSharedPool/state'),{slots:{[uid]:{ownerUid:null,expiresAtMs:0,notBeforeMs:2000}}}));
 await assertFails(put(2));
});
