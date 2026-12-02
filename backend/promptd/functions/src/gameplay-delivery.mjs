// Publish only the active round. Future prompts remain in the private job.
export async function publishCurrentPrompts(db, gameId) {
 return db.runTransaction(async tx => {
  const gameRef=db.doc(`promptdGames/${gameId}`);
  const [g,j]=await tx.getAll(gameRef,db.doc(`promptdGameplay/${gameId}`));
  const game=g.data(), job=j.data()?.value;
  if(!game||!job||game.status!=='playing')return false;
  const party=(await tx.get(db.doc(`parties/${game.partyId}`))).data();
  if(party?.phase!=='playing'||party.activeGameId!==gameId)return false;
  const ready=job.ready.find(r=>r.round===game.currentRound);
  if(!ready)return false;
  const matches=await tx.get(gameRef.collection('matches').where('round','==',game.currentRound));
  const docs=[...matches.docs].sort((a,b)=>a.id.localeCompare(b.id));
  if(!docs.length||docs.length!==ready.prompts.length)throw Error('Prompt/match count mismatch');
  if(!game.startedAt && Number.isFinite(job.createdAt))tx.update(gameRef,{startedAt:new Date(job.createdAt)});
  docs.forEach((doc,i)=>{
   const prompt=ready.prompts[i];
   if(!prompt.text?.trim())throw Error('Empty generated prompt');
   // Existing UI contract calls the displayed text promptId.
   if(!doc.data().promptId)tx.update(doc.ref,{promptId:prompt.text,promptKey:prompt.id});
  });
  return true;
 });
}

export async function deliverGameplay(db, worker, gameId) {
 const task=db.doc(`promptdRuntimeJobs/${gameId}`);
 while(true){
  const job=await worker.read(gameId);
  if(!job)return;
  const game=(await db.doc(`promptdGames/${gameId}`).get()).data();
  const party=game?(await db.doc(`parties/${game.partyId}`).get()).data():null;
  if(!game||party?.phase!=='playing'||party.activeGameId!==gameId){
   await task.update({status:'cancelled'});return;
  }
  await publishCurrentPrompts(db,gameId);
  if(job.status==='complete'){await task.update({status:'complete'});return;}
  if(job.status==='failed'){
   await task.update({status:'failed'});
   await db.doc(`promptdGames/${gameId}`).update({promptPreparationStatus:'failed'});
   return;
  }
  // Persist round 1 before doing any work on later rounds; lease prevents
  // duplicate deliveries from paying for the same round simultaneously.
  await worker.prepareNext(gameId);
 }
}
