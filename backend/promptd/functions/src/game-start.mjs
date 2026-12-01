// IA: Server-authoritative local Start integration; clients never supply profiles/rosters/prompts.
import {randomUUID} from 'node:crypto';
import {buildGameplayJob} from './gameplay.mjs';
import {matchRounds} from './matchups.mjs';
import {fail} from './errors.mjs';
const partyKey=id=>`parties/${id}`;
const runtimeKey=id=>`${partyKey(id)}/promptdRuntime/current`;
function checkId(id){if(typeof id!=='string'||!/^\d{6}$/.test(id))fail('invalid-argument','Invalid party code.');}
export class GameStartService {
 constructor(db,clock=Date.now){this.db=db;this.clock=clock;}
 async start(uid,partyId){
  if(!uid)fail('unauthenticated','Sign in.');checkId(partyId);
  const gameId=randomUUID();
  return this.db.runTransaction(async tx=>{
   const pRef=this.db.doc(partyKey(partyId)),rRef=this.db.doc(runtimeKey(partyId));
   const [pDoc,rDoc,setupDoc]=await tx.getAll(pRef,rRef,this.db.doc(`${partyKey(partyId)}/aiSetup/current`));
   const p=pDoc.data(),runtime=rDoc.data(),setup=setupDoc.data();
   if(!p||p.hostId!==uid||!p.memberIds.includes(uid))fail('permission-denied','Only the current party host can start.');
   if(p.phase==='playing'&&runtime)return {gameId:runtime.gameId};
   if(p.phase!=='lobby'||p.game?.id!=='promptd')fail('failed-precondition','This party is not ready to start.');
   const ids=p.memberIds;
   if(ids.length<4||ids.length>8)fail('failed-precondition','A game has 4 to 8 players.');
   if(new Set(ids).size!==ids.length||!ids.every(id=>p.members[id]?.ready&&p.members[id].cardCount===7&&p.members[id].selectionRevision===p.revision))fail('failed-precondition','Every player must pick seven cards and be ready.');
   if(!setup||setup.revision!==p.revision||!setup.sessionId)fail('failed-precondition','Save the approved AI setup before starting.');
   const sessionDoc=await tx.get(this.db.doc(`promptdSessions/${setup.sessionId}`));
   const record=sessionDoc.data(),session=record?.value;
   if(!session||record.expiresAt.toMillis()<=this.clock()||session.owner!==setup.savedBy||session.prompts.length!==5||!session.prompts.every(p=>session.feedback.some(f=>f.promptId===p.id&&f.accepted)))fail('failed-precondition','The approved AI session has expired or is incomplete. Ask the host to save AI setup again.');
   if(session.profile.safeMode!==p.game.safeMode||setup.settings.rounds!==p.game.rounds)fail('failed-precondition','AI settings changed. Save setup again.');
   // The prompt job still rejects a throuple. The match records do not.
   if([4,6,8].includes(ids.length)){
    const job=buildGameplayJob({gameId,playerIds:ids,rounds:p.game.rounds,session},this.clock());
    tx.create(this.db.doc(`promptdGameplay/${gameId}`),{value:job,expiresAt:new Date(this.clock()+86400000)});
    tx.create(this.db.doc(`promptdRuntimeJobs/${gameId}`),{partyId,status:'queued',createdAt:this.clock()});
   }
   const schedule=matchRounds(ids,p.game.rounds);
   const tutorial=p.tutorialEnabled===true;
   const game={
    partyId,playerIds:ids,roundAmount:p.game.rounds,currentRound:1,
    phase:tutorial?'tutorial':'picking',tutorialEnabled:tutorial,tutorialSkipVotes:{},
    scores:Object.fromEntries(ids.map(id=>[id,0])),
   };
   if(tutorial){
    // 4s shared intro, then the 40s rule strip. Picking starts when it ends.
    game.tutorialStartedAt=new Date(this.clock());
    game.tutorialEndsAt=new Date(this.clock()+44000);
   }else{
    // 10s for Intro + Round Intro animations, plus a full 20s to pick a card.
    game.pickEndsAt=new Date(this.clock()+30000);
   }
   tx.create(this.db.doc(`promptdGames/${gameId}`),game);
   schedule.forEach((matches,roundIndex)=>{
    matches.forEach((players,matchIndex)=>{
     tx.create(this.db.doc(`promptdGames/${gameId}/matches/r${roundIndex+1}m${matchIndex+1}`),{
      round:roundIndex+1,players,promptId:'',picks:Object.fromEntries(players.map(id=>[id,''])),
     });
    });
   });
   tx.set(rRef,{gameId,startedAt:this.clock(),currentRound:1});
   // activeGameId is readable by every member so non-hosts can enter the game.
   tx.update(pRef,{phase:'playing',activeGameId:gameId,updatedAt:new Date(this.clock())});
   return {gameId};
  });
 }
 async status(uid,partyId){
  if(!uid)fail('unauthenticated','Sign in.');checkId(partyId);
  // IA: Transaction keeps membership/current game consistent; unrevealed rounds stay private.
  return this.db.runTransaction(async tx=>{
   const [pDoc,rDoc]=await tx.getAll(this.db.doc(partyKey(partyId)),this.db.doc(runtimeKey(partyId)));
   const p=pDoc.data(),r=rDoc.data();
   if(!p||!p.memberIds.includes(uid)||p.phase==='closed')fail('permission-denied','You are no longer in this party.');
   if(p.phase!=='playing'||!r)return {phase:'lobby',serverNow:this.clock()};
   const snap=await tx.get(this.db.doc(`promptdGameplay/${r.gameId}`));const job=snap.data()?.value;
   if(!job)fail('failed-precondition','Game preparation is unavailable.');
   const result={gameId:r.gameId,phase:job.status,startedAt:r.startedAt,serverNow:this.clock(),readyRounds:job.ready.length,totalRounds:job.rounds,currentRound:r.currentRound,canRetry:p.hostId===uid&&job.status==='failed'};
   // IA: Temporary local pairing contract only. Replace with the gameplay team's authoritative schedule.
   // Round 1 pairs first/last, second/second-last; both opponents get the same slot.
   const index=job.playerIds.indexOf(uid),slot=Math.min(index,job.playerIds.length-1-index);
   if(index<0)fail('permission-denied','You were not in this game roster.');
   // IA: Generation readiness has no presentation delay; the frontend owns countdown/reveal timing.
   if(job.ready[r.currentRound-1]){
    result.prompt=job.ready[r.currentRound-1].prompts[slot];
    result.opponent=p.members[job.playerIds[job.playerIds.length-1-index]]?.name??'Opponent';
   }
   return result;
  });
 }
 async retry(uid,partyId){
  checkId(partyId);
  return this.db.runTransaction(async tx=>{
   const [pDoc,rDoc]=await tx.getAll(this.db.doc(partyKey(partyId)),this.db.doc(runtimeKey(partyId)));
   const p=pDoc.data(),r=rDoc.data();if(!uid||!p||p.hostId!==uid||p.phase!=='playing'||!r)fail('permission-denied','Only the current host can retry.');
   const ref=this.db.doc(`promptdGameplay/${r.gameId}`),snap=await tx.get(ref),record=snap.data();
   if(record?.value.status!=='failed')fail('failed-precondition','Preparation does not need a retry.');
   record.value.status='preparing';record.value.failureCount=0;delete record.value.lastError;
   tx.set(ref,record);tx.update(this.db.doc(`promptdRuntimeJobs/${r.gameId}`),{status:'queued'});return {gameId:r.gameId};
  });
 }
 async closePick(uid,gameId){
  if(!uid)fail('unauthenticated','Sign in.');
  if(typeof gameId!=='string'||!gameId.trim())fail('invalid-argument','Invalid game id.');
  return this.db.runTransaction(async tx=>{
   const gameRef=this.db.doc(`promptdGames/${gameId}`);
   const gameDoc=await tx.get(gameRef);
   const game=gameDoc.data();
   if(!game||!Array.isArray(game.playerIds)||!game.playerIds.includes(uid))fail('permission-denied','You are not in this game.');
   if(game.phase!=='picking')return {phase:game.phase};
   const matchesSnap=await tx.get(gameRef.collection('matches').where('round','==',game.currentRound));
   const allFilled=matchesSnap.docs.length>0&&matchesSnap.docs.every(doc=>{
    const match=doc.data(),picks=match.picks||{};
    return Array.isArray(match.players)&&match.players.every(id=>typeof picks[id]==='string'&&picks[id].length>0);
   });
   const endsMs=typeof game.pickEndsAt?.toMillis==='function'?game.pickEndsAt.toMillis():new Date(game.pickEndsAt).getTime();
   const expired=Number.isFinite(endsMs)&&this.clock()>=endsMs;
   if(!allFilled&&!expired)return {phase:'picking'};
   tx.update(gameRef,{phase:'voting'});
   return {phase:'voting'};
  });
 }
 async closeTutorial(uid,gameId){
  if(!uid)fail('unauthenticated','Sign in.');
  if(typeof gameId!=='string'||!gameId.trim())fail('invalid-argument','Invalid game id.');
  return this.db.runTransaction(async tx=>{
   const gameRef=this.db.doc(`promptdGames/${gameId}`);
   const gameDoc=await tx.get(gameRef);
   const game=gameDoc.data();
   if(!game||!Array.isArray(game.playerIds)||!game.playerIds.includes(uid))fail('permission-denied','You are not in this game.');
   if(game.phase!=='tutorial')return {phase:game.phase};
   const votes=game.tutorialSkipVotes||{};
   const skipCount=game.playerIds.filter(id=>votes[id]===true).length;
   const endsMs=typeof game.tutorialEndsAt?.toMillis==='function'?game.tutorialEndsAt.toMillis():new Date(game.tutorialEndsAt).getTime();
   const expired=Number.isFinite(endsMs)&&this.clock()>=endsMs;
   // Everyone skips together, or the shared timer ends. One vote cannot leave early.
   if(skipCount<game.playerIds.length&&!expired)return {phase:'tutorial',skipCount};
   tx.update(gameRef,{phase:'picking',pickEndsAt:new Date(this.clock()+26000)});
   return {phase:'picking'};
  });
 }
}
