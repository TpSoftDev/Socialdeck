import {test} from 'node:test';
import assert from 'node:assert/strict';
import {GameStartService, ledgerPlayers, matchDisplay, pairSides} from '../src/game-start.mjs';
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
 assert.equal(fourGame.pickEndsAt, undefined);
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
  assert.equal(skipped.updates[0].pickEndsAt, undefined);

  const timed = tutorialDb({ p1: true }, 2_000);
  const expired = await new GameStartService(timed.db, () => 2_000).closeTutorial('p3', 'game');
  assert.equal(expired.phase, 'picking');
});

test('openPick starts a 20s clock once the hand is showing', async () => {
  const updates = [];
  const stored = {
    playerIds: ['p1', 'p2', 'p3', 'p4'],
    phase: 'picking',
    currentRound: 1,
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
  const first = await new GameStartService(db, () => 10_000).openPick('p1', 'g1');
  assert.equal(first.pickEndsAt.getTime(), 34_000);
  assert.equal(first.pickOpensAt.getTime(), 14_000);
  assert.equal(first.pickEndsAt - first.pickOpensAt, 20_000);
  const second = await new GameStartService(db, () => 12_000).openPick('p2', 'g1');
  assert.equal(second.pickEndsAt.getTime(), 34_000);
  assert.equal(updates.length, 1);
});

test('closePick waits for the deadline even when every player has chosen', async () => {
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

  // Every player can still change their choice before the shared deadline.
  const filled = closeDb(baseGame, fullMatches);
  assert.deepEqual(await new GameStartService(filled.db, () => 20_999).closePick('p1', 'g1'), { phase: 'picking' });
  assert.equal(filled.updates.length, 0);
  assert.deepEqual(await new GameStartService(filled.db, () => 21_000).closePick('p1', 'g1'), { phase: 'picking' });
  assert.deepEqual(await new GameStartService(filled.db, () => 25_999).closePick('p1', 'g1'), { phase: 'picking' });
  assert.deepEqual(await new GameStartService(filled.db, () => 26_000).closePick('p1', 'g1'), { phase: 'voting' });
  assert.equal(filled.updates[0].voteEndsAt-filled.updates[0].voteOpensAt,15_000);

  // Deadline reached with an empty slot -> voting
  const timedOut = closeDb(baseGame, openMatches);
  assert.deepEqual(await new GameStartService(timedOut.db, () => 26_000).closePick('p1', 'g1'), { phase: 'voting' });
  assert.equal(timedOut.updates[0].phase, 'voting');
  assert.equal(timedOut.updates[0].voteEndsAt.getTime(), 56_000);
});

test('closeVote locks a match when the clock ends, even with a missing ballot', async () => {
  const writes = [];
  const docs = {
    'promptdGames/game': {
      playerIds: ['a', 'b', 'c', 'd'],
      phase: 'voting',
      currentRound: 1,
      currentVoteMatchId: 'r1m1',
      voteEndsAt: { toMillis: () => 1_000 },
    },
    'promptdGames/game/matches/r1m1': {
      round: 1,
      players: ['a', 'b'],
      votes: { c: 'a' },
    },
  };
  const db = {
    doc: path => path,
    runTransaction: action => action({
      get: async ref => ({ data: () => docs[ref] ?? null }),
      getAll: async (...refs) => refs.map(ref => ({ data: () => docs[ref] ?? null })),
      update: (ref, value) => writes.push([ref, value]),
      set: () => {},
    }),
  };
  const open = await new GameStartService(db, () => -500).closeVote('d', 'game');
  assert.deepEqual(open, { voteLocked: false });
  const closed = await new GameStartService(db, () => 1_000).closeVote('d', 'game');
  assert.deepEqual(closed, { voteLocked: true, currentVoteMatchId: 'r1m1' });
  assert.deepEqual(writes, [['promptdGames/game/matches/r1m1', { voteLocked: true }]]);
  await assert.rejects(
    new GameStartService(db, () => 1_000).castVote('d', {
      gameId: 'game',
      round: 1,
      matchId: 'r1m1',
      voterPlayerId: 'd',
      submissionPlayerId: 'a',
    }),
    error => error.code === 'failed-precondition',
  );
});

test('closeVote 90ms before voteEndsAt still locks and writes finalizedVotes', async () => {
  let now = 1_000;
  const sets = [];
  const docs = {
    'promptdGames/game': {
      playerIds: ['a', 'b', 'c', 'd'],
      phase: 'voting',
      currentRound: 1,
      roundAmount: 3,
      currentVoteMatchId: 'r1m1',
      voteEndsAt: { toMillis: () => 1_090 },
    },
    'promptdGames/game/matches/r1m1': {
      round: 1,
      players: ['a', 'b'],
      votes: { c: 'a' },
    },
  };
  const db = {
    doc: path => path,
    runTransaction: action => action({
      get: async ref => ({ data: () => docs[ref] ?? null }),
      update: (ref, value) => {
        if (String(ref).endsWith('/r1m1')) docs[ref].voteLocked = true;
        else Object.assign(docs[ref], value);
      },
      set: (ref, value) => sets.push([ref, value]),
    }),
  };
  const service = new GameStartService(db, () => now, async (ms) => {
    now += ms;
  });
  const early = await new GameStartService(db, () => 0).closeVote('d', 'game');
  assert.deepEqual(early, { voteLocked: false });
  assert.equal(sets.length, 0);
  const closed = await service.closeVote('d', 'game');
  assert.deepEqual(closed, { phase: 'picking', currentRound: 2 });
  assert.equal(docs['promptdGames/game/matches/r1m1'].voteLocked, true);
  assert.equal(sets[0][0], 'promptdGames/game/finalizedVotes/1');
  assert.equal(sets[0][1].display.r1m1.matchId, 'r1m1');
  const again = await service.closeVote('d', 'game');
  assert.deepEqual(again, { voteLocked: false, phase: 'picking' });
  assert.equal(docs['promptdGames/game'].currentRound, 2);
  assert.equal(sets.length, 1);
});

test('two voters can close the same match together and the round is still written once', async () => {
  const sets = [];
  const docs = {
    'promptdGames/game': {
      playerIds: ['a', 'b', 'c', 'd'],
      phase: 'voting',
      currentRound: 1,
      roundAmount: 3,
      currentVoteMatchId: 'r1m1',
      voteEndsAt: { toMillis: () => 1_000 },
    },
    'promptdGames/game/matches/r1m1': {
      round: 1,
      players: ['a', 'b'],
      votes: { c: 'a', d: 'b' },
    },
  };
  const matchDocs = () => [{
    id: 'r1m1',
    data: () => docs['promptdGames/game/matches/r1m1'],
  }];
  let tail = Promise.resolve();
  const db = {
    doc: path => ({
      path,
      collection: name => ({
        where: () => ({ collection: name, round: 1 }),
      }),
    }),
    runTransaction: action => {
      const run = tail.then(async () => {
        let wrote = false;
        return action({
          get: async ref => {
            if (wrote && ref.round != null) throw new Error('read other matches after the lock write');
            if (ref.round != null) return { docs: matchDocs() };
            return { data: () => docs[ref.path] ?? null };
          },
          update: (ref, value) => {
            wrote = true;
            const path = ref.path ?? ref;
            if (String(path).endsWith('/r1m1')) docs[path].voteLocked = true;
            else Object.assign(docs[path], value);
          },
          set: (ref, value) => {
            wrote = true;
            sets.push([ref.path ?? ref, value]);
          },
        });
      });
      tail = run.then(() => {}, () => {});
      return run;
    },
  };
  const service = new GameStartService(db, () => 1_000);
  const [first, second] = await Promise.all([
    service.closeVote('c', 'game'),
    service.closeVote('d', 'game'),
  ]);
  assert.equal(first.phase, 'picking');
  assert.deepEqual(second, { voteLocked: false, phase: 'picking' });
  assert.equal(docs['promptdGames/game/matches/r1m1'].voteLocked, true);
  assert.equal(sets.length, 1);
  assert.equal(sets[0][0], 'promptdGames/game/finalizedVotes/1');
  assert.equal(sets[0][1].status, 'finalized');
  assert.equal(sets[0][1].display.r1m1.matchId, 'r1m1');
  assert.equal(docs['promptdGames/game'].currentRound, 2);
});

test('a locked round opens the next pick, and the last round is Final Two', async () => {
  function roundDb(round, roundAmount) {
    const updates = [];
    const docs = {
      'promptdGames/game': {
        playerIds: ['a', 'b', 'c', 'd'],
        phase: 'voting',
        currentRound: round,
        roundAmount,
        currentVoteMatchId: `r${round}m2`,
        voteEndsAt: { toMillis: () => 1_000 },
      },
      [`promptdGames/game/matches/r${round}m2`]: {
        round,
        players: ['c', 'd'],
        votes: { a: 'c' },
      },
    };
    return {
      updates,
      db: {
        doc: path => path,
        runTransaction: action => action({
          get: async ref => ({ data: () => docs[ref] ?? null }),
          update: (ref, value) => updates.push([ref, value]),
          set: () => {},
        }),
      },
    };
  }
  const next = roundDb(1, 3);
  const opened = await new GameStartService(next.db, () => 5_000).closeVote('a', 'game');
  assert.deepEqual(opened, { phase: 'picking', currentRound: 2 });
  const gameUpdate = next.updates.find(([ref]) => ref === 'promptdGames/game')?.[1];
  assert.equal(gameUpdate.phase, 'picking');
  assert.equal(gameUpdate.currentRound, 2);
  assert.equal(gameUpdate.pickEndsAt, null);

  const last = roundDb(3, 3);
  const done = await new GameStartService(last.db, () => 5_000).closeVote('a', 'game');
  assert.deepEqual(done, { phase: 'final-two' });
});

test('a new round waits for its introduction before opening the reading clock', async () => {
  const updates = [];
  const docs = {
    'promptdGames/game': {
      playerIds: ['a', 'b', 'c', 'd'],
      phase: 'voting',
      currentRound: 1,
      roundAmount: 3,
      currentVoteMatchId: 'r1m2',
      pickEndsAt: { toMillis: () => 1_000 },
      voteEndsAt: { toMillis: () => 1_000 },
    },
    'promptdGames/game/matches/r1m2': {
      round: 1,
      players: ['c', 'd'],
      votes: { a: 'c' },
    },
  };
  const db = {
    doc: path => path,
    runTransaction: action => action({
      get: async ref => ({ data: () => docs[ref] ?? null }),
      update: (ref, value) => updates.push([ref, value]),
      set: () => {},
    }),
  };
  const clock = 50_000;
  const opened = await new GameStartService(db, () => clock).closeVote('a', 'game');
  assert.deepEqual(opened, { phase: 'picking', currentRound: 2 });
  const gameUpdate = updates.find(([ref]) => ref === 'promptdGames/game')?.[1];
  assert.equal(gameUpdate.pickEndsAt, null);
  assert.equal(gameUpdate.pickOpensAt, null);
});

test('finalized pair sides are length 2 and a throuple keeps three players on display', () => {
  const pair = pairSides({ players: ['a', 'b'], votes: { c: 'a', d: 'b' } });
  assert.equal(pair.sides.length, 2);
  const throuple = pairSides({ players: ['a', 'b', 'c'], votes: { d: 'c', e: 'c', f: 'a' } });
  assert.deepEqual(throuple.sides.map(side => side.playerId), ['c', 'a']);
  const display = matchDisplay('r1m2', { players: ['a', 'b', 'c'], votes: { d: 'c', e: 'c', f: 'a' } }, ['a', 'b', 'c', 'd', 'e', 'f']);
  assert.equal(display.players.length, 3);
  const players = ledgerPlayers({
    playerIds: ['a', 'b', 'c'],
    players: ['a', 'b', 'c'].map(id => ({ playerId: id, playerName: id, points: 0, totalVotes: 0, matchWins: 0 })),
  }, [throuple]);
  assert.equal(players.find(player => player.playerId === 'b').points, 0);
  assert.equal(players.find(player => player.playerId === 'c').points, 30);
  assert.equal(players.find(player => player.playerId === 'a').points, 0);
});

test('matchDisplay names the four outcomes and a missing ballot', () => {
  const roster = ['a', 'b', 'c', 'd', 'e'];
  assert.equal(matchDisplay('r1m1', { players: ['a', 'b'], votes: { c: 'a', d: 'b' } }, roster).outcome, 'tie');
  assert.equal(matchDisplay('r1m1', { players: ['a', 'b'], votes: { c: 'a', d: 'a', e: 'b' } }, roster).outcome, 'winner');
  const unanimous = matchDisplay('r1m1', { players: ['a', 'b'], votes: { c: 'a', d: 'a', e: 'a' } }, roster);
  assert.equal(unanimous.outcome, 'winner');
  assert.deepEqual(unanimous.winnerIds, ['a']);
  assert.equal(matchDisplay('r1m2', { players: ['a', 'b', 'c'], votes: { d: 'a', e: 'a' } }, roster).outcome, 'winner');
});

test('two ballots in one transaction both remain, and a late vote does not rewrite display', async () => {
  const sets = [];
  const docs = {
    'promptdGames/game': {
      playerIds: ['a', 'b', 'c', 'd'],
      phase: 'voting',
      currentRound: 1,
      roundAmount: 3,
      currentVoteMatchId: 'r1m1',
      voteEndsAt: { toMillis: () => 1_000 },
    },
    'promptdGames/game/matches/r1m1': {
      round: 1,
      players: ['a', 'b'],
      votes: {},
    },
  };
  const tx = {
    get: async ref => ({ data: () => docs[ref] ?? null }),
    getAll: async (...refs) => refs.map(ref => ({ data: () => docs[ref] ?? null })),
    update: (ref, value) => {
      if (String(ref).endsWith('/r1m1')) {
        for (const [key, choice] of Object.entries(value)) {
          if (key.startsWith('votes.')) docs[ref].votes[key.slice(6)] = choice;
        }
      }
    },
    set: (ref, value) => sets.push([ref, value]),
  };
  const db = { doc: path => path, runTransaction: action => action(tx) };
  const service = new GameStartService(db, () => 1_000);
  await tx.update('promptdGames/game/matches/r1m1', { 'votes.c': 'a', 'votes.d': 'b' });
  assert.deepEqual(docs['promptdGames/game/matches/r1m1'].votes, { c: 'a', d: 'b' });
  await service.closeVote('c', 'game');
  const display = sets.at(-1)[1].display.r1m1;
  await assert.rejects(
    new GameStartService(db, () => 1_000).castVote('c', {
      gameId: 'game',
      round: 1,
      matchId: 'r1m1',
      voterPlayerId: 'c',
      submissionPlayerId: 'b',
    }),
    error => error.code === 'failed-precondition',
  );
  assert.equal(docs['promptdGames/game/matches/r1m1'].votes.c, 'a');
  assert.deepEqual(sets.at(-1)[1].display.r1m1, display);
  await assert.rejects(
    service.castVote('new', {
      gameId: 'game',
      round: 1,
      matchId: 'r1m1',
      voterPlayerId: 'new',
      submissionPlayerId: 'a',
    }),
    error => error.code === 'permission-denied',
  );
});

test('castVote replaces one ballot until the match locks', async () => {
  const writes = [];
  const docs = {
    'promptdGames/game': {
      playerIds: ['a', 'b', 'c', 'd'],
      phase: 'voting',
      currentRound: 1,
      currentVoteMatchId: 'r1m1',
      voteEndsAt: { toMillis: () => 20_000 },
    },
    'promptdGames/game/matches/r1m1': {
      round: 1,
      players: ['a', 'b'],
      votes: {},
    },
  };
  const db = {
    doc: path => path,
    runTransaction: action => action({
      getAll: async (...refs) => refs.map(ref => ({ data: () => docs[ref] ?? null })),
      update: (ref, value) => {
        writes.push(value);
        const key = Object.keys(value)[0];
        docs['promptdGames/game/matches/r1m1'].votes.c = value[key];
      },
      set: () => {},
    }),
  };
  const service = new GameStartService(db, () => 1_000);
  const ballot = { gameId: 'game', round: 1, matchId: 'r1m1', voterPlayerId: 'c', submissionPlayerId: 'a' };
  await service.castVote('c', ballot);
  await service.castVote('c', { ...ballot, submissionPlayerId: 'b' });
  assert.equal(docs['promptdGames/game/matches/r1m1'].votes.c, 'b');
  docs['promptdGames/game/matches/r1m1'].voteLocked = true;
  await assert.rejects(
    service.castVote('c', { ...ballot, submissionPlayerId: 'a' }),
    error => error.code === 'failed-precondition',
  );
  assert.equal(docs['promptdGames/game/matches/r1m1'].votes.c, 'b');
  assert.equal(writes.length, 2);
});

test('castVote stores one ballot for the signed-in voter', async () => {
  const writes = [];
  const docs = {
    'promptdGames/game': {
      playerIds: ['a', 'b', 'c', 'd'],
      phase: 'voting',
      currentRound: 1,
    },
    'promptdGames/game/matches/r1m1': {
      round: 1,
      players: ['a', 'b'],
    },
  };
  const db = {
    doc: path => path,
    runTransaction: action => action({
      getAll: async (...refs) => refs.map(ref => ({ data: () => docs[ref] ?? null })),
      update: (ref, value) => writes.push(['update', ref, value]),
      set: (ref, value) => writes.push(['set', ref, value]),
    }),
  };
  const ballot = {
    gameId: 'game',
    round: 1,
    matchId: 'r1m1',
    voterPlayerId: 'c',
    submissionPlayerId: 'a',
  };
  await new GameStartService(db, () => 1_000).castVote('c', ballot);
  assert.deepEqual(writes, [
    ['update', 'promptdGames/game/matches/r1m1', { 'votes.c': 'a' }],
    ['set', 'promptdGames/game/roundBallots/1', { 'matches.r1m1.votes.c': 'a' }],
  ]);
  assert.equal(writes.some(([, path]) => String(path).includes('finalizedVotes')), false);

  await assert.rejects(
    new GameStartService(db, () => 1_000).castVote('a', { ...ballot, voterPlayerId: 'a' }),
    error => error.code === 'permission-denied',
  );
  await assert.rejects(
    new GameStartService(db, () => 1_000).castVote('c', { ...ballot, voterPlayerId: 'd' }),
    error => error.code === 'permission-denied',
  );
  assert.equal(writes.length, 2);
});


test('vote opening time rejects early ballots and permits the full voting window', async () => {
 const writes=[];
 const docs={
  'promptdGames/g':{playerIds:['a','b','c','d'],phase:'voting',currentRound:1,currentVoteMatchId:'r1m1',voteOpensAt:new Date(15000),voteEndsAt:new Date(30000)},
  'promptdGames/g/matches/r1m1':{round:1,players:['a','b']}
 };
 const db={doc:p=>p,runTransaction:fn=>fn({getAll:async(...refs)=>refs.map(p=>({data:()=>docs[p]})),update:(...args)=>writes.push(args),set:()=>{}})};
 const ballot={gameId:'g',round:1,matchId:'r1m1',voterPlayerId:'c',submissionPlayerId:'a'};
 await assert.rejects(new GameStartService(db,()=>14999).castVote('c',ballot),e=>e.code==='failed-precondition');
 assert.equal(writes.length,0);
 await new GameStartService(db,()=>15000).castVote('c',ballot);
 await new GameStartService(db,()=>29999).castVote('c',ballot);
 await assert.rejects(new GameStartService(db,()=>30000).castVote('c',ballot),e=>e.code==='failed-precondition');
 assert.equal(writes.length,2);
});


test('all ballots submitted still waits until the exact voting deadline', async () => {
 const writes=[];
 const game={playerIds:['a','b','c','d'],phase:'voting',currentRound:1,currentVoteMatchId:'r1m1',voteOpensAt:new Date(15000),voteEndsAt:new Date(30000)};
 const match={round:1,players:['a','b'],votes:{c:'a',d:'b'}};
 const db={doc:p=>p,runTransaction:fn=>fn({get:async p=>({data:()=>p.endsWith('r1m1')?match:game}),update:(...args)=>writes.push(args)})};
 for(const now of [15000,20000,29999]) {
  const result=await new GameStartService(db,()=>now)._lockCurrentMatch('c','g');
  assert.equal(result.waitMs,30000-now);
  assert.equal(writes.length,0);
 }
 const closed=await new GameStartService(db,()=>30000)._lockCurrentMatch('c','g');
 assert.equal(closed.matchId,'r1m1');
 assert.deepEqual(writes,[['promptdGames/g/matches/r1m1',{voteLocked:true}]]);
});

test('test games keep thirty-second picking and voting clocks separate from reveals',async()=>{
 const fixture=recordingDb(readyParty(['host','b','c','d']));
 const {gameId}=await new GameStartService(fixture.db,()=>1000).start('host','123456',30);
 const game=fixture.created.find(([p])=>p===`promptdGames/${gameId}`)[1];
 assert.equal(game.actionSeconds,30);
 let now=1000;
 const match={players:['host','b'],picks:{host:'x',b:'y'}};
 const ref={collection:()=>({where:()=>({matches:true})})};
 const db={doc:()=>ref,runTransaction:fn=>fn({get:async r=>r.matches?{docs:[{id:'r1m1',data:()=>match}]}:{data:()=>game},update:(_,patch)=>Object.assign(game,patch)})};
 const service=new GameStartService(db,()=>now);
 await service.openPick('host','g');
 assert.equal(game.pickOpensAt.getTime(),5000);
 assert.equal(game.pickEndsAt-game.pickOpensAt,30000);
 now=34999;await service.closePick('host','g');assert.equal(game.phase,'picking');
 now=35000;await service.closePick('host','g');assert.equal(game.phase,'picking');
 now=40000;await service.closePick('host','g');assert.equal(game.phase,'voting');
 assert.equal(game.voteOpensAt.getTime()-now,18000);
 assert.equal(game.voteEndsAt-game.voteOpensAt,30000);
});

function finishedFixture(){
 const party=readyParty(['host','p2','p3','p4']);party.phase='playing';party.activeGameId='old';
 const game={partyId:'123456',playerIds:party.memberIds,phase:'standings',currentRound:1,roundAmount:1,standingsStartedAt:new Date(0),standings:[]};
 const docs={'parties/123456':party,'promptdGames/old':game};
 const db={doc:path=>path,runTransaction:fn=>fn({get:async ref=>({data:()=>docs[ref]}),update:(ref,value)=>Object.assign(docs[ref],value),delete:ref=>delete docs[ref]})};
 return {db,party,game};
}
test('conclusion refuses early requests, nonmembers and player replay',async()=>{
 const f=finishedFixture();
 await assert.rejects(()=>new GameStartService(f.db,()=>100).finish('host','old','replay'));
 await assert.rejects(()=>new GameStartService(f.db,()=>30000).finish('outsider','old','lobby'));
 await assert.rejects(()=>new GameStartService(f.db,()=>30000).finish('p2','old','replay'));
 assert.equal(f.party.phase,'playing');
});
test('return preserves settings and cards, clears ready, and retry cannot reset a new game',async()=>{
 const f=finishedFixture(),service=new GameStartService(f.db,()=>30000);
 await service.finish('p2','old','lobby');
 assert.equal(f.party.phase,'lobby');assert.equal(f.party.game.rounds,1);
 assert.equal(f.party.members.p2.cardCount,7);assert.equal(f.party.members.p2.ready,false);
 f.party.phase='playing';f.party.activeGameId='new';
 await service.finish('p2','old','lobby');assert.equal(f.party.activeGameId,'new');assert.equal(f.party.phase,'playing');
});
test('replay preserves ready selections for fresh start',async()=>{
 const f=finishedFixture();await new GameStartService(f.db,()=>30000).finish('host','old','replay');
 assert.equal(f.game.phase,'completed');assert.equal(f.party.members.host.ready,true);
 assert.equal(f.party.members.p2.cardCount,7);
});
