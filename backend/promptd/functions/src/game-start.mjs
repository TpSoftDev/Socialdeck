import {rankLeaderboard,leaderboardDurationMs} from './leaderboard.mjs';
import {scoreMatch,resultsDurationMs} from './match-results.mjs';
// IA: Server-authoritative local Start integration; clients never supply profiles/rosters/prompts.
import {randomUUID} from 'node:crypto';
import {buildGameplayJob} from './gameplay.mjs';
import {matchRounds} from './matchups.mjs';
import {fail} from './errors.mjs';
const partyKey=id=>`parties/${id}`;
const runtimeKey=id=>`${partyKey(id)}/promptdRuntime/current`;
function checkId(id){if(typeof id!=='string'||!/^\d{6}$/.test(id))fail('invalid-argument','Invalid party code.');}
// The phone reads this object. It does not decide the winner.
export function matchDisplay(matchId,match,playerIds){
 const votes=match.votes||{};
 const counts=Object.fromEntries((match.players||[]).map(id=>[id,0]));
 for(const choice of Object.values(votes))if(counts[choice]!=null)counts[choice]+=1;
 const players=(match.players||[]).map(id=>({playerId:id,votes:counts[id]||0}));
 const top=players.reduce((max,player)=>Math.max(max,player.votes),0);
 const winnerIds=players.filter(player=>player.votes===top&&top>0).map(player=>player.playerId);
 // Every ballot on one card is still a winner and a loser. It is not a
 // kill or a Double Kill. Those stay off this count.
 let outcome='winner';
 if(winnerIds.length!==1)outcome='tie';
 const missingVoters=(playerIds||[]).filter(id=>!(match.players||[]).includes(id)&&!(typeof votes[id]==='string'&&votes[id].length>0));
 return {matchId,outcome,winnerIds,players,missingVoters};
}
// A pair stays two sides. A throuple keeps three players on display and
// sends only the two highest vote counts to the scorer.
export function pairSides(match){
 const counted=matchDisplay('',match,[]);
 const ranked=counted.players.map((player,index)=>({...player,index}))
  .sort((a,b)=>b.votes-a.votes||a.index-b.index)
  .slice(0,2);
 return {sides:ranked.map(({playerId,votes})=>({playerId,votes}))};
}
function voteReward(votes){return 5*votes*(votes+1);}
export function ledgerPlayers(game,pairMatches){
 const prior=new Map((game.players||[]).map(player=>[player.playerId,player]));
 const scores=game.scores||{};
 const players=(game.playerIds||[]).map(id=>{
  const old=prior.get(id);
  return {
   playerId:id,
   playerName:old?.playerName||id,
   points:old?.points??scores[id]??0,
   totalVotes:old?.totalVotes??0,
   matchWins:old?.matchWins??0,
  };
 });
 const byId=new Map(players.map(player=>[player.playerId,player]));
 for(const match of pairMatches){
  const [a,b]=match.sides;
  for(const [side,opponent] of [[a,b],[b,a]]){
   const player=byId.get(side.playerId);
   if(!player)continue;
   const earned=voteReward(side.votes);
   const penalty=Math.max(0,opponent.votes-side.votes)*10;
   player.points=Math.max(0,player.points+earned-penalty);
   player.totalVotes+=side.votes;
   if(side.votes>opponent.votes)player.matchWins+=1;
  }
 }
 return players;
}
export class GameStartService {
 constructor(db,clock=Date.now,sleep=(ms)=>new Promise(resolve=>setTimeout(resolve,ms))){this.db=db;this.clock=clock;this.sleep=sleep;}
 async finish(uid,gameId,mode){
  if(!uid)fail('unauthenticated','Sign in.');
  if(typeof gameId!=='string'||!gameId||gameId.includes('/')||!['lobby','settings','replay'].includes(mode))fail('invalid-argument','Invalid game action.');
  return this.db.runTransaction(async tx=>{
   const gRef=this.db.doc(`promptdGames/${gameId}`),gDoc=await tx.get(gRef),g=gDoc.data();
   if(!g)fail('not-found','Game unavailable.');
   const pRef=this.db.doc(partyKey(g.partyId)),pDoc=await tx.get(pRef),p=pDoc.data();
   if(!p?.memberIds?.includes(uid)||!g.playerIds?.includes(uid))fail('permission-denied','Only game members can return.');
   if(mode!=='lobby'&&p.hostId!==uid)fail('permission-denied','Only the host can replay or change settings.');
   if(g.phase==='completed')return {partyId:g.partyId};
   const began=g.standingsStartedAt?.toMillis?.()??new Date(g.standingsStartedAt).getTime();
   if(g.phase!=='standings'||g.currentRound<g.roundAmount||!Number.isFinite(began)||this.clock()<began+4500+leaderboardDurationMs(g.standings||[]))fail('failed-precondition','Wait for final results to finish.');
   if(p.activeGameId!==gameId)fail('failed-precondition','The party has moved to another game.');
   const members=Object.fromEntries(Object.entries(p.members).map(([id,m])=>[id,{...m,ready:mode==='replay'&&m.cardCount===7&&m.selectionRevision===p.revision}]));
   tx.update(pRef,{phase:'lobby',activeGameId:null,members,updatedAt:new Date(this.clock())});
   tx.update(gRef,{phase:'completed',status:'completed',completedAt:new Date(this.clock())});
   tx.delete(this.db.doc(runtimeKey(g.partyId)));
   return {partyId:g.partyId};
  });
 }
 async start(uid,partyId,testActionSeconds=null){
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
    partyId,playerIds:ids,roundAmount:p.game.rounds,currentRound:1,startedAt:new Date(this.clock()),
    actionSeconds:testActionSeconds===30?30:null,voteRevealSeconds:18,resultsFlowVersion:1,phase:tutorial?'tutorial':'picking',tutorialEnabled:tutorial,tutorialSkipVotes:{},
    scores:Object.fromEntries(ids.map(id=>[id,0])),
    status:'playing',lastScoredRound:0,totalRounds:p.game.rounds,
    players:ids.map(id=>({playerId:id,playerName:p.members[id]?.name||id,points:0,totalVotes:0,matchWins:0})),
   };
   if(tutorial){
    // 4s shared intro, then the 40s rule strip. Picking starts when it ends.
    game.tutorialStartedAt=new Date(this.clock());
    game.tutorialEndsAt=new Date(this.clock()+44000);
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
   const endsMs=typeof game.pickEndsAt?.toMillis==='function'?game.pickEndsAt.toMillis():new Date(game.pickEndsAt).getTime();
   const expired=Number.isFinite(endsMs)&&this.clock()>=endsMs+5000;
   if(!expired)return {phase:'picking'};
   const ordered=[...matchesSnap.docs].sort((a,b)=>String(a.id||'').localeCompare(String(b.id||'')));
   const firstId=ordered[0]?.id||`r${game.currentRound}m1`;
   // One clock for the match that is open. The next match gets a new one.
   tx.update(gameRef,{phase:'voting',voteOpensAt:new Date(this.clock()+(game.voteRevealSeconds??15)*1000),voteEndsAt:new Date(this.clock()+((game.voteRevealSeconds??15)+(game.actionSeconds??15))*1000),currentVoteMatchId:firstId});
   return {phase:'voting'};
  });
 }
 async openPick(uid,gameId){
  if(!uid)fail('unauthenticated','Sign in.');
  if(typeof gameId!=='string'||!gameId.trim())fail('invalid-argument','Invalid game id.');
  return this.db.runTransaction(async tx=>{
   const gameRef=this.db.doc(`promptdGames/${gameId}`);
   const game=(await tx.get(gameRef)).data();
   if(!game||!Array.isArray(game.playerIds)||!game.playerIds.includes(uid))fail('permission-denied','You are not in this game.');
   if(game.phase!=='picking')return {phase:game.phase};
   // First reveal starts four seconds of reading, then twenty seconds to pick.
   if(game.pickEndsAt)return {pickEndsAt:game.pickEndsAt};
   const pickOpensAt=new Date(this.clock()+4000);
   const pickEndsAt=new Date(pickOpensAt.getTime()+(game.actionSeconds===30?30000:20000));
   tx.update(gameRef,{pickOpensAt,pickEndsAt});
   return {pickOpensAt,pickEndsAt};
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
   tx.update(gameRef,{phase:'picking'});
   return {phase:'picking'};
  });
 }
 async castVote(uid,ballot){
  if(!uid)fail('unauthenticated','Sign in.');
  const {gameId,round,matchId,voterPlayerId,submissionPlayerId}=ballot??{};
  if(typeof gameId!=='string'||!gameId.trim())fail('invalid-argument','Invalid game id.');
  if(!Number.isInteger(round)||round<1)fail('invalid-argument','Invalid round.');
  if(typeof matchId!=='string'||!/^r\d+m\d+$/.test(matchId))fail('invalid-argument','Invalid match id.');
  if(typeof submissionPlayerId!=='string'||!submissionPlayerId.trim())fail('invalid-argument','Choose a player in the match.');
  // The body can name another uid. The stored key is the signed-in player.
  if(voterPlayerId!==uid)fail('permission-denied','A phone can store only its own ballot.');
  return this.db.runTransaction(async tx=>{
   const gameRef=this.db.doc(`promptdGames/${gameId}`);
   const matchRef=this.db.doc(`promptdGames/${gameId}/matches/${matchId}`);
   const ballotRef=this.db.doc(`promptdGames/${gameId}/roundBallots/${round}`);
   const [gameDoc,matchDoc]=await tx.getAll(gameRef,matchRef);
   const game=gameDoc.data(),match=matchDoc.data();
   // playerIds is the roster frozen at start. A later join is not on it.
   if(!game||!Array.isArray(game.playerIds)||!game.playerIds.includes(uid))fail('permission-denied','You are not in this game.');
   if(game.phase!=='voting'||game.currentRound!==round)fail('failed-precondition','This round is not open for votes.');
   if(!match||match.round!==round||!Array.isArray(match.players))fail('failed-precondition','That match is not in this round.');
   if(match.players.includes(uid))fail('permission-denied','A player in the match cannot vote.');
   if(!match.players.includes(submissionPlayerId))fail('invalid-argument','Choose a player in the match.');
   if(match.voteLocked===true)fail('failed-precondition','Voting is closed.');
   if(game.currentVoteMatchId&&game.currentVoteMatchId!==matchId)fail('failed-precondition','That match is not open for votes.');
   const voteOpens=typeof game.voteOpensAt?.toMillis==='function'?game.voteOpensAt.toMillis():new Date(game.voteOpensAt).getTime();
   if(Number.isFinite(voteOpens)&&this.clock()<voteOpens)fail('failed-precondition','The card reveal is still playing.');
   const voteEnds=typeof game.voteEndsAt?.toMillis==='function'?game.voteEndsAt.toMillis():new Date(game.voteEndsAt).getTime();
   if(Number.isFinite(voteEnds)&&this.clock()>=voteEnds)fail('failed-precondition','Voting is closed.');
   // One ballot on the match and the round tally. Pair sides are a later write.
   tx.update(matchRef,{[`votes.${uid}`]:submissionPlayerId});
   tx.set(ballotRef,{[`matches.${matchId}.votes.${uid}`]:submissionPlayerId},{merge:true});
   return {matchId,voterPlayerId:uid};
  });
 }
 async closeVote(uid,gameId){
  if(!uid)fail('unauthenticated','Sign in.');
  if(typeof gameId!=='string'||!gameId.trim())fail('invalid-argument','Invalid game id.');
  const advanced=await this._advanceResults(uid,gameId);
  if(advanced)return advanced;
  let locked=await this._lockCurrentMatch(uid,gameId);
  // The phone already shows 0 for the whole last second. Hold that call
  // until voteEndsAt, then close it. Farther ahead is a clean no-lock.
  if(locked.waitMs!=null){
   if(locked.waitMs>1000)return {voteLocked:false};
   await this.sleep(locked.waitMs);
   locked=await this._lockCurrentMatch(uid,gameId);
   if(locked.waitMs!=null)return {voteLocked:false};
  }
  if(locked.done)return locked.body;
  return this._publishVote(uid,gameId,locked.matchId);
 }
 // Writes the lock for the open match only. A read of the other matches
 // in this same transaction is what Firestore rejects.
 async _lockCurrentMatch(uid,gameId){
  return this.db.runTransaction(async tx=>{
   const gameRef=this.db.doc(`promptdGames/${gameId}`);
   const game=(await tx.get(gameRef)).data();
   if(!game||!Array.isArray(game.playerIds)||!game.playerIds.includes(uid))fail('permission-denied','You are not in this game.');
   // A repeat after the round has moved returns that phase and writes nothing.
   if(game.phase!=='voting')return {done:true,body:{voteLocked:false,phase:game.phase}};
   const matchId=game.currentVoteMatchId;
   if(typeof matchId!=='string'||!matchId)return {done:true,body:{voteLocked:false}};
   const matchRef=this.db.doc(`promptdGames/${gameId}/matches/${matchId}`);
   const match=(await tx.get(matchRef)).data();
   if(!match||!Array.isArray(match.players))fail('failed-precondition','That match is not in this round.');
   const opensMs=typeof game.voteOpensAt?.toMillis==='function'?game.voteOpensAt.toMillis():new Date(game.voteOpensAt).getTime();
   if(Number.isFinite(opensMs)&&this.clock()<opensMs)return {done:true,body:{voteLocked:false}};
   const endsMs=typeof game.voteEndsAt?.toMillis==='function'?game.voteEndsAt.toMillis():new Date(game.voteEndsAt).getTime();
   const expired=Number.isFinite(endsMs)&&this.clock()>=endsMs;
   // Keep the full voting window, even after every eligible player has voted.
   if(!match.voteLocked&&!expired){
    const waitMs=Number.isFinite(endsMs)?endsMs-this.clock():null;
    return {waitMs:waitMs>0?waitMs:null,matchId};
   }
   if(!match.voteLocked)tx.update(matchRef,{voteLocked:true});
   return {matchId};
  });
 }
 async _advanceResults(uid,gameId){
  return this.db.runTransaction(async tx=>{
   const ref=this.db.doc(`promptdGames/${gameId}`);
   const game=(await tx.get(ref)).data();
   if(!game||!game.playerIds?.includes(uid))fail('permission-denied','You are not in this game.');
   if(game.phase==='standings'){
    const end=game.standingsEndsAt?.toMillis?.() ?? new Date(game.standingsEndsAt).getTime();
    if(game.currentRound>=game.roundAmount || !Number.isFinite(end) || this.clock()<end)return {phase:'standings'};
    tx.update(ref,{phase:'picking',currentRound:game.currentRound+1,pickOpensAt:null,pickEndsAt:null,standingsStartedAt:null,standingsEndsAt:null});
    return {phase:'picking'};
   }
   if(game.phase!=='results')return null;
   const end=typeof game.resultsEndsAt?.toMillis==='function'?game.resultsEndsAt.toMillis():new Date(game.resultsEndsAt).getTime();
   if(!Number.isFinite(end)||this.clock()<end)return {phase:'results'};
   const snap=await tx.get(ref.collection('matches').where('round','==',game.currentRound));
   const next=snap.docs.filter(d=>d.id!==game.currentVoteMatchId&&!d.data().voteLocked).map(d=>d.id).sort()[0];
   if(next){
    tx.update(ref,{phase:'voting',currentVoteMatchId:next,voteOpensAt:new Date(this.clock()+(game.voteRevealSeconds??15)*1000),voteEndsAt:new Date(this.clock()+((game.voteRevealSeconds??15)+(game.actionSeconds??15))*1000),resultsStartedAt:null,resultsEndsAt:null});
    return {phase:'voting',currentVoteMatchId:next};
   }
   tx.set(this.db.doc(`promptdGames/${gameId}/finalizedVotes/${game.currentRound}`),{status:'finalized'},{merge:true});
   const standings=rankLeaderboard(game.players||[]);
   const started=new Date(this.clock());
   tx.update(ref,{phase:'standings',lastScoredRound:game.currentRound,standings,
    standingsStartedAt:started,standingsEndsAt:game.currentRound>=game.roundAmount?null:new Date(started.getTime()+leaderboardDurationMs(standings)),
    resultsStartedAt:null,resultsEndsAt:null});
   return {phase:'standings'};
  });
 }
 // Reads the round only after the lock transaction has committed, then
 // writes the result. A second call sees the new phase and does not advance again.
 async _publishVote(uid,gameId,matchId){
  return this.db.runTransaction(async tx=>{
   const gameRef=this.db.doc(`promptdGames/${gameId}`);
   const game=(await tx.get(gameRef)).data();
   if(!game||!Array.isArray(game.playerIds)||!game.playerIds.includes(uid))fail('permission-denied','You are not in this game.');
   if(game.phase!=='voting')return {voteLocked:false,phase:game.phase};
   if(game.currentVoteMatchId!==matchId)return {voteLocked:true,currentVoteMatchId:game.currentVoteMatchId};
   const match=(await tx.get(this.db.doc(`promptdGames/${gameId}/matches/${matchId}`))).data();
   if(!match||!Array.isArray(match.players))fail('failed-precondition','That match is not in this round.');
   if(game.resultsFlowVersion===1){
    const result=scoreMatch(game,match,matchId);
    const started=new Date(this.clock());
    tx.set(this.db.doc(`promptdGames/${gameId}/finalizedVotes/${game.currentRound}`),{
     status:'open',gameId,round:game.currentRound,display:{[matchId]:result.display}
    },{merge:true});
    tx.update(gameRef,{phase:'results',players:result.players,resultsStartedAt:started,resultsEndsAt:new Date(started.getTime()+resultsDurationMs(result.display))});
    return {phase:'results',matchId};
   }
   const round=game.currentRound;
   let roundDocs=[{id:matchId,data:()=>({...match,voteLocked:true})}];
   if(typeof gameRef.collection==='function'){
    const snap=await tx.get(gameRef.collection('matches').where('round','==',round));
    if(snap.docs?.length)roundDocs=snap.docs.map(doc=>doc.id===matchId?{id:doc.id,data:()=>({...doc.data(),voteLocked:true})}:doc);
   }
   const unlocked=roundDocs.map(doc=>doc.id).filter(id=>id&&id!==matchId&&roundDocs.find(doc=>doc.id===id)?.data()?.voteLocked!==true).sort();
   const nextId=unlocked[0]||null;
   const finished=!nextId;
   const display=matchDisplay(matchId,match,game.playerIds);
   const pairs=roundDocs.map(doc=>pairSides(doc.data()));
   const voteRef=this.db.doc(`promptdGames/${gameId}/finalizedVotes/${round}`);
   // Display keeps every player, including a throuple. Pair sides are length 2.
   tx.set(voteRef,{
    status:finished?'finalized':'open',gameId,round,
    ...(finished?{matches:pairs}:{}),
    display:{[matchId]:display},
   },{merge:true});
   const ledger=finished?{
    status:'playing',
    totalRounds:game.totalRounds??game.roundAmount,
    lastScoredRound:round,
    players:ledgerPlayers(game,pairs),
   }:{};
   if(nextId){
    tx.update(gameRef,{currentVoteMatchId:nextId,voteOpensAt:new Date(this.clock()+(game.voteRevealSeconds??15)*1000),voteEndsAt:new Date(this.clock()+((game.voteRevealSeconds??15)+(game.actionSeconds??15))*1000)});
    return {voteLocked:true,currentVoteMatchId:nextId};
   }
   const total=game.roundAmount;
   // The last locked match of a round opens the next pick. The last round
   // stops on Final Two. This does not build the leaderboard.
   if(Number.isInteger(total)&&round<total){
    // The old pick clock is already past. A new round gets its own 20s.
    tx.update(gameRef,{phase:'picking',currentRound:round+1,pickOpensAt:null,pickEndsAt:null,...ledger});
    return {phase:'picking',currentRound:round+1};
   }
   if(Number.isInteger(total)&&round>=total){
    tx.update(gameRef,{phase:'final-two',...ledger});
    return {phase:'final-two'};
   }
   return {voteLocked:true,currentVoteMatchId:matchId};
  });
 }
}
