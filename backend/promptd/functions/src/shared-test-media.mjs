import {randomUUID} from 'node:crypto';
import {PromptError} from './errors.mjs';
export class SharedTestMedia {
  constructor(pool,bucket){this.pool=pool;this.bucket=bucket;}
  async manage(auth,data){
    if(!/^promptd-shared-(0[1-9]|1[0-9]|20)$/.test(auth?.uid??''))throw new PromptError('permission-denied','Shared players only.');
    await this.pool.assertIdentity(auth);
    if(!data||Object.keys(data).some(k=>!['action','path','base64'].includes(k)))throw new PromptError('invalid-argument','Invalid media request.');
    const uid=auth.uid;
    const party=new RegExp(`^partySessionsMedia/[0-9]{6}/${uid}/$`);
    if(data.action==='clear'&&typeof data.path==='string'&&party.test(data.path)){
      const [files]=await this.bucket.getFiles({prefix:data.path,maxResults:1000,autoPaginate:false});
      for(const file of files){await this.pool.assertIdentity(auth);await file.delete({ignoreNotFound:true});}
      return {cleared:true};
    }
    const upload=new RegExp(`^(partySessionsMedia/[0-9]{6}/${uid}/|users/${uid}/profile/)[a-zA-Z0-9_.-]{1,128}$`);
    if(data.action!=='upload'||typeof data.path!=='string'||!upload.test(data.path)||typeof data.base64!=='string'||data.base64.length>7000000||(data.base64.length%4!==0||!/^[A-Za-z0-9+/]*={0,2}$/.test(data.base64)))throw new PromptError('invalid-argument','Invalid photo upload.');
    const bytes=Buffer.from(data.base64,'base64');
    if(!bytes.length||bytes.length>5*1024*1024)throw new PromptError('invalid-argument','Photo must be between 1 byte and 5 MB.');
    // Unique objects prevent an old in-flight request overwriting a new session.
    const name=data.path+'-'+randomUUID(),file=this.bucket.file(name),token=randomUUID();
    await file.save(bytes,{resumable:false,metadata:{contentType:'image/jpeg',metadata:{firebaseStorageDownloadTokens:token}}});
    try {await this.pool.assertIdentity(auth);}catch(e){await file.delete({ignoreNotFound:true});throw e;}
    return {imageUrl:`https://firebasestorage.googleapis.com/v0/b/${this.bucket.name}/o/${encodeURIComponent(name)}?alt=media&token=${token}`};
  }
}
