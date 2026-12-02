import test from 'node:test';
import assert from 'node:assert/strict';
import {scoreMatch, resultsDurationMs} from '../src/match-results.mjs';
import {GameStartService} from '../src/game-start.mjs';

test('competitor formula, voter rewards, missing penalty and score floor',()=>{
 const game={playerIds:['a','b','c','d','e','f','g','h'],players:[{playerId:'h',points:15}]};
 const result=scoreMatch(game,{players:['a','b'],votes:{c:'a',d:'a',e:'a',f:'b',g:'b',a:'a',outsider:'b'}},'m');
 assert.equal(result.display.awards.a.delta,60);
 assert.equal(result.display.awards.b.delta,20);
 assert.equal(result.display.awards.c.delta,20);
 assert.equal(result.display.awards.f.delta,10);
 assert.equal(result.display.awards.h.delta,-50);
 assert.equal(result.display.awards.h.points,0);
 assert.equal(result.display.awards.h.change,-15);
 assert.equal(Object.keys(result.display.ballots).length,5);
 assert.equal(result.display.awards.a.role,'competitor');
});
test('ties award participants ten; zero votes give only eligible abstainers a penalty',()=>{
 const game={playerIds:['a','b','c','d']};
 const tie=scoreMatch(game,{players:['a','b'],votes:{c:'a',d:'b'}},'m');
 assert.equal(tie.display.outcome,'tie');
 assert.equal(tie.display.awards.c.delta,10);
 assert.equal(tie.display.awards.d.delta,10);
 const empty=scoreMatch(game,{players:['a','b'],votes:{}},'m');
 assert.equal(empty.display.awards.a.delta,0);
 assert.equal(empty.display.awards.b.delta,0);
 assert.equal(empty.display.awards.c.delta,-50);
 assert.deepEqual(empty.display.winnerIds,[]);
});

function database(docs){
 let queue=Promise.resolve();
 const ref=path=>({path,collection:name=>({where:(_,__,round)=>({prefix:path+'/'+name+'/',round})})});
 return {doc:ref,runTransaction:fn=>{
  const result=queue.then(()=>fn({
   get:async r=>r.prefix?{docs:Object.entries(docs).filter(([p,v])=>p.startsWith(r.prefix)&&v.round===r.round).map(([p,v])=>({id:p.split('/').at(-1),data:()=>structuredClone(v)}))}:{data:()=>structuredClone(docs[r.path])},
   update:(r,v)=>Object.assign(docs[r.path],structuredClone(v)),
   set:(r,v)=>{const old=docs[r.path]||{};docs[r.path]={...old,...structuredClone(v),...(v.display?{display:{...old.display,...structuredClone(v.display)}}:{})};},
  }));queue=result.catch(()=>{});return result;
 }};
}
for(const rounds of [1,2,5])for(const count of [4,6,8])test(`${count} players, ${rounds} rounds: one score application and timed results per matchup`,async()=>{
 const ids=Array.from({length:count},(_,i)=>'p'+i);
 const docs={'promptdGames/g':{playerIds:ids,resultsFlowVersion:1,phase:'voting',currentRound:1,roundAmount:rounds,currentVoteMatchId:'r1m1',voteOpensAt:new Date(0),voteEndsAt:new Date(15000)}};
 for(let round=1;round<=rounds;round++)for(let i=0;i<count/2;i++){
  const players=[ids[i*2],ids[i*2+1]];
  docs[`promptdGames/g/matches/r${round}m${i+1}`]={round,players,picks:{},votes:Object.fromEntries(ids.filter(p=>!players.includes(p)).map((p,j)=>[p,players[j%2]]))};
 }
 let now=14999;const service=new GameStartService(database(docs),()=>now,()=>Promise.resolve());
 // Test the lock directly to avoid the callable's last-second retry sleep.
 assert.equal((await service._lockCurrentMatch(ids[0],'g')).waitMs,1);
 assert.equal(docs['promptdGames/g'].players,undefined);
 for(let round=1;round<=rounds;round++)for(let i=0;i<count/2;i++){
  const game=docs['promptdGames/g'];
  if(game.phase==='picking')Object.assign(game,{phase:'voting',currentVoteMatchId:`r${round}m1`,voteOpensAt:new Date(now),voteEndsAt:new Date(now+15000)});
  now=game.voteEndsAt.getTime();
  await Promise.all([service.closeVote(ids[0],'g'),service.closeVote(ids[1],'g')]);
  assert.equal(game.phase,'results');
  const saved=structuredClone(game.players);
  await service.closeVote(ids[2],'g');
  assert.deepEqual(game.players,saved);
  assert.equal(game.currentVoteMatchId,`r${round}m${i+1}`);
  now=game.resultsEndsAt.getTime()-1;
  await service.closeVote(ids[0],'g');
  assert.equal(game.phase,'results');
  now++;
  await service.closeVote(ids[0],'g');
  assert.deepEqual(game.players,saved);
  if(i===count/2-1){
   assert.equal(game.phase,'standings');
   assert.equal(game.standings.length,count);
   if(round<rounds){
    now=game.standingsEndsAt.getTime()-1;
    await service.closeVote(ids[0],'g');assert.equal(game.phase,'standings');
    now++;await service.closeVote(ids[0],'g');assert.equal(game.phase,'picking');
   } else {
    now+=60000;await service.closeVote(ids[0],'g');assert.equal(game.phase,'standings');
   }
  }
 }
 assert.equal(docs['promptdGames/g'].phase,'standings');
 assert.equal(docs['promptdGames/g'].lastScoredRound,rounds);
 assert.equal(Object.keys(docs[`promptdGames/g/finalizedVotes/${rounds}`].display).length,count/2);
});

test('results reserve side pauses, total reading, six score seconds and exit fade',()=>{
 for(const count of [0,2,6]) {
  const ballots=Object.fromEntries(Array.from({length:count},(_,i)=>['p'+i,'a']));
  assert.equal(resultsDurationMs({ballots,players:[{votes:count}]}),1500+count*600+(count?2000:0)+3000+1000+6000+600);
 }
});

test('dense ranks share podium colors and alphabetical order only breaks display ties',async()=>{
 const {rankLeaderboard}=await import('../src/leaderboard.mjs');
 const p=(playerName,points,totalVotes=3,matchWins=1)=>({playerId:playerName,playerName,points,totalVotes,matchWins});
 const ranked=rankLeaderboard([p('Dana',50),p('Cal',80),p('Amy',100),p('Ben',80)]);
 assert.deepEqual(ranked.map(p=>[p.playerName,p.rank]),[['Amy',1],['Ben',2],['Cal',2],['Dana',3]]);
 assert.deepEqual(rankLeaderboard([p('Amy',50,2),p('Zed',50,3)]).map(p=>p.playerName),['Zed','Amy']);
 assert.deepEqual(rankLeaderboard([p('Amy',50,3,1),p('Zed',50,3,2)]).map(p=>p.playerName),['Zed','Amy']);
});
