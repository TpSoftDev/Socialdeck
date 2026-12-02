// Explicit live smoke test; uses existing local test credentials, never prints them.
// Run only when the pool is free. Releases reservations and removes smoke artifacts.
const fs=require('node:fs');
const path=require('node:path');
const assert=require('node:assert/strict');
const {randomUUID}=require('node:crypto');
async function main(){
 const file=process.env.SOCIALDECK_TEST_ACCOUNTS_FILE;
 if(!file)throw Error('Set SOCIALDECK_TEST_ACCOUNTS_FILE to the existing private test roster.');
 const saved=JSON.parse(fs.readFileSync(file,'utf8'));
 const accounts=(Array.isArray(saved)?saved:saved.accounts).slice(0,4);
 const config=JSON.parse(fs.readFileSync(path.join(__dirname,'../android/app/google-services.json'),'utf8'));
 const key=config.client[0].api_key[0].current_key;
 const project=config.project_info.project_id;
 assert.equal(project,'socialdeck-dev');
 const base=`https://us-central1-${project}.cloudfunctions.net/`;
 async function json(url,body,token){
  const r=await fetch(url,{method:'POST',headers:{'Content-Type':'application/json',...(token?{Authorization:'Bearer '+token}:{})},body:JSON.stringify(body),signal:AbortSignal.timeout(60000)});
  let data;try{data=await r.json();}catch{data={error:{message:'Non-JSON response'}};}
  return {status:r.status,data};
 }
 const signIn=async(body,method)=>{
  const r=await json(`https://identitytoolkit.googleapis.com/v1/accounts:${method}?key=${key}`,{...body,returnSecureToken:true});
  if(!r.data.idToken)throw Error(`Sign-in failed (${r.status})`);
  return r.data.idToken;
 };
 const owners=await Promise.all(accounts.map(a=>signIn({email:a.email,password:a.password},'signInWithPassword')));
 const call=(token,action,extra={})=>json(base+'managePromptdSharedPlayers',{data:{action,...extra}},token);
 const ok=async(p,label)=>{const r=await p;if(r.status!==200||r.data.error)throw Error(`${label}: ${r.status} ${r.data.error?.status||''} ${r.data.error?.message||''}`);return r.data.result;};
 const deny=async(p,label)=>{const r=await p;assert.ok(r.status>=400||r.data.error,label);};
 const firestore=`https://firestore.googleapis.com/v1/projects/${project}/databases/(default)/documents/`;
 const marker='pool-smoke-'+randomUUID();
 let deckUrl,storageUrl,cleanupToken;
 try{
  const [a,b]=await Promise.all(owners.slice(0,2).map(t=>ok(call(t,'reserve',{count:8}),'reserve')));
  assert.equal(new Set([...a.players,...b.players].map(p=>p.uid)).size,16);
  console.log('PASS: two live testers reserve eight distinct players each');
  await ok(call(owners[2],'reserve',{count:4}),'remaining four');
  await deny(call(owners[3],'reserve',{count:4}),'exhaustion');
  console.log('PASS: twenty-player pool fills as 8 + 8 + 4; next tester waits');
  const uid=a.players[0].uid;
  await deny(call(owners[1],'credentials',{uid}),'cross-session token');
  const issued=await ok(call(owners[0],'credentials',{uid}),'shared credentials');
  await new Promise(resolve=>setTimeout(resolve,issued.signInDelayMs));
  const player=await signIn({email:issued.email,password:issued.password},'signInWithPassword');
  cleanupToken=player;
  console.log('PASS: email/password sign-in; other tester cannot obtain that identity');
  deckUrl=firestore+`users/${uid}/partyDecks/${marker}`;
  const write=token=>fetch(deckUrl,{method:'PATCH',headers:{Authorization:'Bearer '+token,'Content-Type':'application/json'},body:JSON.stringify({fields:{name:{stringValue:'Pool check'}}})});
  assert.equal((await write(player)).status,200);
  console.log('PASS: current lease can save a deck online');
  storageUrl=`partySessionsMedia/987654/${uid}/`;
  const upload=token=>json(base+'managePromptdSharedMedia',{data:{action:'upload',path:storageUrl+marker+'.jpg',base64:'AQID'}},token);
  const uploaded=await ok(upload(player),'server-checked media upload');
  assert.equal((await fetch(uploaded.imageUrl)).status,200);
  console.log('PASS: active shared player uploads and retrieves a photo through server lease checks');
  await ok(call(owners[0],'release'),'release');
  const c=await ok(call(owners[3],'reserve',{count:8}),'reuse');
  assert.deepEqual(c.players,a.players);
  await deny(call(player,'resume'),'old pool session');
  assert.equal((await write(player)).status,403);
  assert.ok((await upload(player)).status>=400);
  await deny(json(base+'getPromptdServerTime',{data:{}},player),'stale gameplay access');
  console.log('PASS: reassignment blocks old sessions in callable, Firestore and Storage');
  const next=await ok(call(owners[3],'credentials',{uid}),'new token');
  await new Promise(resolve=>setTimeout(resolve,next.signInDelayMs));
  cleanupToken=await signIn({email:next.email,password:next.password},'signInWithPassword');
  await ok(json(base+'getPromptdServerTime',{data:{}},cleanupToken),'pool gameplay access');
  await ok(json(base+'getPromptdServerTime',{data:{}},owners[0]),'ordinary gameplay access');
  console.log('PASS: new lease and normal account can use gameplay callable');
 }finally{
  if(deckUrl&&cleanupToken)await fetch(deckUrl,{method:'DELETE',headers:{Authorization:'Bearer '+cleanupToken}});
  if(storageUrl&&cleanupToken)await json(base+'managePromptdSharedMedia',{data:{action:'clear',path:storageUrl}},cleanupToken);
  for(const token of owners)await call(token,'release');
  console.log('Test reservations released (where allocated).');
 }
}
main().catch(e=>{console.error(e.message);process.exitCode=1;});
