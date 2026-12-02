import {PromptError} from './errors.mjs';
export const SHARED_PREFIX='promptd-shared-';
export const SHARED_LEASE_MS=30*60*1000;
const fail=(code,message)=>{throw new PromptError(code,message);};
export function validSharedIdentity(auth,slots,now=Date.now()) {
  if(!auth?.uid)return false;
  if(!auth.uid.startsWith(SHARED_PREFIX))return true;
  const slot=slots?.[auth.uid];
  return !!slot?.ownerUid && slot.expiresAtMs>now &&
    Number.isInteger(auth.token?.auth_time) && auth.token.auth_time*1000>=slot.notBeforeMs;
}
// Fixed credentials belong to twenty deliberately shared test accounts.
// This service never changes passwords, claims or existing Auth sessions.
export class SharedTestPlayerPool {
  constructor(db,now=Date.now){this.db=db;this.now=now;}
  async assertIdentity(auth){
    const state=(await this.db.doc('promptdSharedPool/state').get()).data();
    if(!validSharedIdentity(auth,state?.slots,this.now()))fail('permission-denied','Test session ended. Sign in to your own account to reserve players.');
  }
  async manage(auth,data){
    if(!auth?.uid)fail('unauthenticated','Sign in to your own account first.');
    if(!data||!['reserve','resume','renew','credentials','release'].includes(data.action)||Object.keys(data).some(k=>!['action','count','uid'].includes(k)))fail('invalid-argument','Invalid pool request.');
    if(data.action==='reserve'&&(!Number.isInteger(data.count)||data.count<4||data.count>8))fail('invalid-argument','Choose 4 to 8 players.');
    const ref=this.db.doc('promptdSharedPool/state');
    return this.db.runTransaction(async tx=>{
      const state=(await tx.get(ref)).data();
      const access=(await tx.get(this.db.doc('promptdTestPool/access'))).data();
      const slots=structuredClone(state?.slots??{}), now=this.now();
      const shared=auth.uid.startsWith(SHARED_PREFIX);
      if(shared&&!validSharedIdentity(auth,slots,now))fail('permission-denied','Your test session has ended.');
      const owner=shared?slots[auth.uid].ownerUid:auth.uid;
      if(!access?.authorizedUids?.includes(owner))fail('permission-denied','This account is not authorized for multiplayer testing.');
      let cursor=state?.cursor??0;
      let entries=Object.entries(slots).filter(([,s])=>s.ownerUid===owner&&s.expiresAtMs>now).sort((a,b)=>(a[1].order??0)-(b[1].order??0));
      if(data.action==='reserve'){
        if(entries.length&&entries.length!==data.count)fail('failed-precondition','Finish testing before choosing a different player count.');
        if(!entries.length){
          const all=Object.entries(slots).sort(([a],[b])=>a.localeCompare(b));
          const free=[...all.slice(cursor),...all.slice(0,cursor)].filter(([,s])=>!s.ownerUid||s.expiresAtMs<=now);
          if(free.length<data.count)fail('resource-exhausted',`Only ${free.length} players are free. Choose fewer or wait for another tester to finish.`);
          entries=free.slice(0,data.count);
          entries.forEach(([,s],order)=>Object.assign(s,{ownerUid:owner,order,notBeforeMs:(Math.floor(now/1000)+1)*1000,expiresAtMs:now+SHARED_LEASE_MS}));
          cursor=(all.findIndex(([uid])=>uid===entries.at(-1)[0])+1)%all.length;
        }
      }
      if(!entries.length)fail('failed-precondition','No active reservation. Start fresh to reserve players.');
      if(data.action==='release'){
        for(const [,s]of entries)Object.assign(s,{ownerUid:null,expiresAtMs:0});
        tx.set(ref,{slots,cursor});return {released:true};
      }
      let credentials;
      if(data.action==='credentials'){
        if(!entries.some(([uid])=>uid===data.uid))fail('permission-denied','That player is not reserved for you.');
        credentials=(await tx.get(this.db.doc(`promptdSharedCredentials/${data.uid}`))).data();
        if(!credentials?.email||!credentials?.password)fail('failed-precondition','Test player is not configured.');
      }
      for(const [,s]of entries)s.expiresAtMs=now+SHARED_LEASE_MS;
      tx.set(ref,{slots,cursor});
      return credentials?{email:credentials.email,password:credentials.password,signInDelayMs:Math.max(0,slots[data.uid].notBeforeMs-now)}:
        {players:entries.map(([uid,s])=>({uid,username:s.username})),expiresAtMs:now+SHARED_LEASE_MS};
    });
  }
}
