import {test} from 'node:test';
import assert from 'node:assert/strict';
import {GameStartService} from '../src/game-start.mjs';
test('generation status exposes ready current-round prompt immediately, without countdown delay',async()=>{
 const job={status:'preparing',ready:[],rounds:5,playerIds:['host','b','c','d']};
 const party={phase:'playing',hostId:'host',memberIds:job.playerIds,members:{d:{name:'Dana'}}};
 const runtime={gameId:'game',startedAt:100,currentRound:1};
 const wrap=value=>({data:()=>value});
 const db={doc:path=>path,runTransaction:action=>action({getAll:async()=>[wrap(party),wrap(runtime)],get:async()=>wrap({value:job})})};
 const service=new GameStartService(db,()=>101);
 assert.equal((await service.status('host','123456')).prompt,undefined);
 job.ready=[{prompts:[{id:'p1',text:'A ready prompt.'},{id:'p2',text:'Other pair.'}]}];
 const status=await service.status('host','123456');
 assert.equal(status.prompt.id,'p1');assert.equal(status.readyRounds,1);assert.equal(status.ready,undefined);
});

const profile={contractVersion:1,groupTypes:['close_friends'],groupNote:'',styleLevel:'wild',moreOf:['dark_humor'],moreOfNote:'',lessOf:[],lessOfNote:'',groupDescription:'We are adults and want swearing.',safeMode:true};
function readyParty(ids){
 return {hostId:ids[0],memberIds:ids,phase:'lobby',revision:1,game:{id:'promptd',rounds:1,safeMode:true},members:Object.fromEntries(ids.map(id=>[id,{ready:true,cardCount:7,selectionRevision:1}]))};
}
function approvedSession(owner){
 const prompts=[1,2,3,4,5].map(n=>({id:`p${n}`,text:`Prompt ${n}`}));
 return {owner,prompts,feedback:prompts.map(p=>({promptId:p.id,accepted:true})),profile,effective:{personal:1,energy:2,intensity:2,novelty:2},history:[]};
}
function recordingDb(party){
 const created=[];
 const updates=[];
 const docs={
  'parties/123456':party,
  'parties/123456/aiSetup/current':{revision:1,sessionId:'sess',savedBy:party.hostId,settings:{rounds:party.game.rounds}},
  'promptdSessions/sess':{value:approvedSession(party.hostId),expiresAt:{toMillis:()=>10_000}},
 };
 const tx={
  getAll:async(...refs)=>refs.map(ref=>({data:()=>docs[ref]??null})),
  get:async ref=>({data:()=>docs[ref]??null}),
  create:(ref,value)=>created.push([ref,value]),
  set(){},
  update:(ref,value)=>updates.push([ref,value]),
 };
 return {created,updates,db:{doc:path=>path,runTransaction:action=>action(tx)}};
}
test('start writes the circle matches for a pair room and a throuple room',async()=>{
 const four=recordingDb(readyParty(['host','b','c','d']));
 const fourId=(await new GameStartService(four.db,()=>1_000).start('host','123456')).gameId;
 const fourGame=four.created.find(([path])=>path===`promptdGames/${fourId}`)?.[1];
 assert.equal(fourGame.phase,'picking');
 assert.equal(fourGame.pickEndsAt.getTime(),31_000);
 assert.deepEqual(four.updates.find(([path])=>path==='parties/123456')?.[1],{phase:'playing',activeGameId:fourId,updatedAt:new Date(1_000)});
 assert.deepEqual(four.created.filter(([path])=>path.includes('/matches/')).map(([,value])=>value.players),[['host','d'],['b','c']]);
 assert.ok(four.created.some(([path])=>path===`promptdGameplay/${fourId}`));
 const five=recordingDb(readyParty(['host','b','c','d','e']));
 const fiveId=(await new GameStartService(five.db,()=>1_000).start('host','123456')).gameId;
 const players=five.created.filter(([path])=>path.includes('/matches/')).map(([,value])=>value.players);
 assert.equal(players.filter(match=>match.length===3).length,1);
 assert.equal(five.created.some(([path])=>path.startsWith('promptdGameplay/')),false);
 assert.ok(fiveId);
});

test('rooms of 4, 6, 8 write only pairs and rooms of 5, 7 write one throuple', async () => {
  for (const count of [4, 6, 8]) {
    const ids = Array.from({ length: count }, (_, i) => `p${i + 1}`);
    const run = recordingDb(readyParty(ids));
    const { gameId } = await new GameStartService(run.db, () => 1_000).start('p1', '123456');
    const matches = run.created.filter(([path]) => path.startsWith(`promptdGames/${gameId}/matches/`)).map(([, value]) => value);
    assert.ok(matches.length > 0);
    assert.ok(matches.every(m => m.players.length === 2));
    assert.ok(matches.every(m => m.players.every(id => m.picks[id] === '')));
  }
  for (const count of [5, 7]) {
    const ids = Array.from({ length: count }, (_, i) => `p${i + 1}`);
    const run = recordingDb(readyParty(ids));
    const { gameId } = await new GameStartService(run.db, () => 1_000).start('p1', '123456');
    const matches = run.created.filter(([path]) => path.startsWith(`promptdGames/${gameId}/matches/`)).map(([, value]) => value);
    assert.equal(matches.filter(m => m.players.length === 3).length, 1);
    assert.ok(matches.every(m => m.players.length === 2 || m.players.length === 3));
    assert.ok(matches.every(m => m.players.every(id => m.picks[id] === '')));
  }
});

test('reopening during playing returns the existing gameId without resetting pickEndsAt', async () => {
  const party = { ...readyParty(['host', 'b', 'c', 'd']), phase: 'playing' };
  const runtime = { gameId: 'existing-game', startedAt: 1_000, currentRound: 1 };
  const created = [];
  const wrap = value => ({ data: () => value });
  const db = {
    doc: path => path,
    runTransaction: action => action({
      getAll: async () => [wrap(party), wrap(runtime), wrap(null)],
      create: (ref, value) => created.push([ref, value]),
    }),
  };
  const result = await new GameStartService(db, () => 12_000).start('host', '123456');
  assert.equal(result.gameId, 'existing-game');
  assert.equal(created.length, 0);
});

test('tutorial on waits for every skip or the shared timer before picking', async () => {
  const run = recordingDb({ ...readyParty(['host', 'b', 'c', 'd']), tutorialEnabled: true });
  const { gameId } = await new GameStartService(run.db, () => 1_000).start('host', '123456');
  const game = run.created.find(([path]) => path === `promptdGames/${gameId}`)?.[1];
  assert.equal(game.phase, 'tutorial');
  assert.equal(game.tutorialEndsAt.getTime(), 45_000);
  assert.equal(game.pickEndsAt, undefined);

  function tutorialDb(votes, endsAt) {
    const updates = [];
    const stored = {
      playerIds: ['p1', 'p2', 'p3', 'p4'],
      phase: 'tutorial',
      tutorialSkipVotes: votes,
      tutorialEndsAt: { toMillis: () => endsAt },
    };
    const db = {
      doc: () => 'game',
      runTransaction: action => action({
        get: async () => ({ data: () => stored }),
        update: (ref, patch) => {
          updates.push(patch);
          Object.assign(stored, patch);
        },
      }),
    };
    return { db, updates };
  }

  const waiting = tutorialDb({ p1: true }, 50_000);
  const held = await new GameStartService(waiting.db, () => 2_000).closeTutorial('p1', 'game');
  assert.equal(held.phase, 'tutorial');
  assert.equal(waiting.updates.length, 0);

  const skipped = tutorialDb({ p1: true, p2: true, p3: true, p4: true }, 50_000);
  const begun = await new GameStartService(skipped.db, () => 2_000).closeTutorial('p2', 'game');
  assert.equal(begun.phase, 'picking');
  assert.equal(skipped.updates[0].pickEndsAt.getTime(), 28_000);

  const timed = tutorialDb({ p1: true }, 2_000);
  const expired = await new GameStartService(timed.db, () => 2_000).closeTutorial('p3', 'game');
  assert.equal(expired.phase, 'picking');
});

test('closePick flips picking to voting only when all slots are filled or pickEndsAt arrives', async () => {
  function closeDb(game, matches) {
    const updates = [];
    const gameRef = {
      collection: () => ({ where: () => ({ _matches: matches }) }),
    };
    const db = {
      doc: () => gameRef,
      runTransaction: action => action({
        get: async ref => ref._matches
          ? { docs: ref._matches.map(m => ({ data: () => m })) }
          : { data: () => game },
        update: (ref, patch) => updates.push(patch),
      }),
    };
    return { db, updates };
  }

  const baseGame = {
    playerIds: ['p1', 'p2', 'p3', 'p4'],
    currentRound: 1,
    phase: 'picking',
    pickEndsAt: { toMillis: () => 21_000 },
  };
  const openMatches = [
    { round: 1, players: ['p1', 'p4'], picks: { p1: 'img1', p4: '' } },
    { round: 1, players: ['p2', 'p3'], picks: { p2: 'img2', p3: 'img3' } },
  ];
  const fullMatches = [
    { round: 1, players: ['p1', 'p4'], picks: { p1: 'img1', p4: 'img4' } },
    { round: 1, players: ['p2', 'p3'], picks: { p2: 'img2', p3: 'img3' } },
  ];

  // Still open before deadline
  const early = closeDb(baseGame, openMatches);
  assert.deepEqual(await new GameStartService(early.db, () => 10_000).closePick('p1', 'g1'), { phase: 'picking' });
  assert.equal(early.updates.length, 0);

  // All slots filled before deadline -> voting
  const filled = closeDb(baseGame, fullMatches);
  assert.deepEqual(await new GameStartService(filled.db, () => 10_000).closePick('p1', 'g1'), { phase: 'voting' });
  assert.deepEqual(filled.updates, [{ phase: 'voting' }]);

  // Deadline reached with an empty slot -> voting
  const timedOut = closeDb(baseGame, openMatches);
  assert.deepEqual(await new GameStartService(timedOut.db, () => 21_000).closePick('p1', 'g1'), { phase: 'voting' });
  assert.deepEqual(timedOut.updates, [{ phase: 'voting' }]);
});
