// One-time administrator provisioning. Creates only new promptd-shared-* users.
// Fixed credentials are stored in server-only Firestore, never in files or logs.
const {createRequire}=require('node:module');
const {resolve}=require('node:path');
const {randomBytes}=require('node:crypto');
const req=createRequire(resolve(__dirname,'../backend/promptd/functions/package.json'));
const cli=require('../backend/promptd/node_modules/firebase-tools/lib/auth.js');
const {initializeApp}=req('firebase-admin/app');const {getAuth}=req('firebase-admin/auth');
async function main(){
 const account=cli.getAllAccounts().find(a=>a.user.email===process.env.SOCIALDECK_ADMIN_EMAIL);
 if(!account)throw Error('Administrator CLI login required.');
 const access=await cli.getAccessToken(account.tokens.refresh_token,[]);
 initializeApp({projectId:'socialdeck-dev',credential:{getAccessToken:async()=>({access_token:access.access_token,expires_in:3600})}});
 const headers={Authorization:'Bearer '+access.access_token,'Content-Type':'application/json'};
 const base='https://firestore.googleapis.com/v1/projects/socialdeck-dev/databases/(default)/documents/';
 const get=async path=>{const r=await fetch(base+path,{headers});if(r.status===404)return null;if(!r.ok)throw Error('Read failed');return r.json();};
 const create=async(path,fields)=>{const r=await fetch(base+path+'?currentDocument.exists=false',{method:'PATCH',headers,body:JSON.stringify({fields})});if(!r.ok)throw Error('Create failed; existing data was not overwritten.');};
 if(await get('promptdSharedPool/state')){console.log('Shared pool already configured; nothing changed.');return;}
 const slots={};
 for(let i=1;i<=20;i++){
  const uid=`promptd-shared-${String(i).padStart(2,'0')}`,username=`SharedPlayer${String(i).padStart(2,'0')}`;
  const path=`promptdSharedCredentials/${uid}`;
  let credentials=await get(path);
  if(!credentials){
   // Refuse to take over any pre-existing identity in this namespace.
   let exists=false;try{await getAuth().getUser(uid);exists=true;}catch(e){if(e.code!=='auth/user-not-found')throw e;}
   if(exists)throw Error('Unexpected existing identity; no credentials changed.');
   const fields={email:{stringValue:`${uid}@socialdeck-test.invalid`},password:{stringValue:randomBytes(32).toString('base64url')}};
   await create(path,fields);credentials={fields};
  }
  try{await getAuth().getUser(uid);}catch(e){if(e.code!=='auth/user-not-found')throw e;await getAuth().createUser({uid,displayName:username,email:credentials.fields.email.stringValue,password:credentials.fields.password.stringValue});}
  if(!await get('users/'+uid))await create('users/'+uid,{username:{stringValue:username},username_insensitive:{stringValue:username.toLowerCase()},onboardingComplete:{booleanValue:true}});
  slots[uid]={mapValue:{fields:{username:{stringValue:username},expiresAtMs:{integerValue:'0'},notBeforeMs:{integerValue:'0'},ownerUid:{nullValue:null}}}};
 }
 await create('promptdSharedPool/state',{slots:{mapValue:{fields:slots}},cursor:{integerValue:'0'}});
 console.log('Created 20 new fixed-credential shared players. No existing account was modified.');
}
main().catch(e=>{console.error(e.code||e.message);process.exitCode=1;});
