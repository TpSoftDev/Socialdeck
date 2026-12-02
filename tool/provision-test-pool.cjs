// Administrator-only, run once after the pool callable and rules are deployed.
// Uses an existing Firebase CLI login. Never creates passwords or credential files.
const {createRequire}=require('node:module');
const {resolve}=require('node:path');
const req=createRequire(resolve(__dirname,'../backend/promptd/functions/package.json'));
const cli=require('../backend/promptd/node_modules/firebase-tools/lib/auth.js');
const {initializeApp}=req('firebase-admin/app');
const {getAuth}=req('firebase-admin/auth');
async function main(){
 const email=process.env.SOCIALDECK_ADMIN_EMAIL;
 const account=cli.getAllAccounts().find(a=>a.user.email===email);
 if(!account)throw Error('Set SOCIALDECK_ADMIN_EMAIL to an existing administrator Firebase CLI login.');
 const access=await cli.getAccessToken(account.tokens.refresh_token,[]);
 initializeApp({projectId:'socialdeck-dev',credential:{getAccessToken:async()=>({access_token:access.access_token,expires_in:3600})}});
 const headers={Authorization:'Bearer '+access.access_token,'Content-Type':'application/json'};
 const base='https://firestore.googleapis.com/v1/projects/socialdeck-dev/databases/(default)/documents/';
 const state=await fetch(base+'promptdTestPool/state',{headers});
 if(state.ok){console.log('Pool state already exists; nothing changed.');return;}
 if(state.status!==404)throw Error('Cannot inspect pool state.');
 const slots={};
 for(let i=1;i<=16;i++){
  const uid=`promptd-pool-${String(i).padStart(2,'0')}`;
  const username=`TestPlayer${String(i).padStart(2,'0')}`;
  // Existing pool UIDs are preserved for an interrupted provisioning retry.
  try {await getAuth().getUser(uid);}catch(e){if(e.code!=='auth/user-not-found')throw e;await getAuth().createUser({uid,displayName:username});}
  const profile=await fetch(base+'users/'+uid+'?currentDocument.exists=false',{method:'PATCH',headers,body:JSON.stringify({fields:{username:{stringValue:username},username_insensitive:{stringValue:username.toLowerCase()},onboardingComplete:{booleanValue:true}}})});
  if(!profile.ok&&profile.status!==409)throw Error('Could not create pool profile; existing data was not overwritten.');
  slots[uid]={mapValue:{fields:{username:{stringValue:username},expiresAtMs:{integerValue:'0'}}}};
 }
 const result=await fetch(base+'promptdTestPool/state?currentDocument.exists=false',{method:'PATCH',headers,body:JSON.stringify({fields:{slots:{mapValue:{fields:slots}}}})});
 if(!result.ok)throw Error('Pool state was not initialized. Existing state was not overwritten.');
 console.log('Created and initialized 16 shared test players. Existing accounts were not modified.');
}
main().catch(e=>{console.error(e.code||e.message);process.exitCode=1;});
