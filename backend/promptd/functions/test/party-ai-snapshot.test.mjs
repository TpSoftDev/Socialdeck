import {test} from 'node:test';
import assert from 'node:assert/strict';
import {preservePartyAiSetup} from '../src/party-ai-snapshot.mjs';
import {GameStartService} from '../src/game-start.mjs';
import {matchRounds} from '../src/matchups.mjs';

function fixture() {
  const profile={contractVersion:1,groupTypes:['close_friends'],groupNote:'',styleLevel:'bold',moreOf:['funny'],moreOfNote:'',lessOf:[],lessOfNote:'',groupDescription:'Friends',safeMode:true};
  const prompts=Array.from({length:5},(_,i)=>({id:`p${i}`,text:`Example ${i}`}));
  const session={owner:'host',profile,prompts,feedback:prompts.map(p=>({promptId:p.id,accepted:true})),effective:{personal:1,energy:2,intensity:2,novelty:2},history:[]};
  const party={hostId:'host',memberIds:['host'],members:{},revision:1,phase:'lobby',game:{id:'promptd',rounds:5,safeMode:true}};
  const setup={revision:1,sessionId:'session',savedBy:'host',settings:{rounds:5},prompts};
  const docs=new Map([
    ['parties/123456',party], ['parties/123456/aiSetup/current',setup],
    ['promptdSessions/session',{value:session,expiresAt:{toMillis:()=>10000}}],
  ]);
  const wrap=ref=>({data:()=>docs.get(ref)});
  const db={doc:path=>path,runTransaction:async action=>{
    const writes=[];
    const result=await action({getAll:async(...refs)=>refs.map(wrap),get:async ref=>wrap(ref),
      set:(r,v)=>writes.push(()=>docs.set(r,v)),create:(r,v)=>writes.push(()=>docs.set(r,v)),
      update:(r,v)=>writes.push(()=>Object.assign(docs.get(r),v))});
    writes.forEach(write=>write());return result;
  }};
  return {db,docs,party,setup,session};
}

test('approved setup survives invites, kick/re-add, host transfer and session expiry for every room size',async()=>{
  for(const count of [4,5,6,7,8]) {
    const f=fixture();
    await preservePartyAiSetup(f.db,'host','123456',1000);
    // Setup was saved while alone. Invite later, remove/re-add, then transfer host.
    const ids=['host',...Array.from({length:count-1},(_,i)=>`guest${i}`)];
    f.party.memberIds=ids.slice(0,-1);
    f.party.memberIds=[...ids];
    f.party.hostId='guest0';
    f.party.members=Object.fromEntries(ids.map(id=>[id,{name:id,ready:true,cardCount:7,selectionRevision:1}]));
    f.docs.delete('promptdSessions/session');
    const {gameId}=await new GameStartService(f.db,()=>86400000).start('guest0','123456');
    const job=f.docs.get(`promptdGameplay/${gameId}`).value;
    assert.deepEqual(job.playerIds,ids);
    assert.deepEqual(job.session.profile,f.session.profile);
    assert.deepEqual(job.session.feedback,f.session.feedback);
    assert.equal(job.count,Math.floor(count/2));
    for (const matches of matchRounds(ids,5)) assert.equal(matches.length,job.count);
    assert.ok(job.session.history.includes('Example 0'));
    const again=await new GameStartService(f.db,()=>86400001).start('guest0','123456');
    assert.equal(again.gameId,gameId);
    assert.equal(f.docs.get(`promptdGameplay/${gameId}`).value,job);
  }
});

test('changed settings cannot reuse an old snapshot; unapproved or foreign sessions are rejected',async()=>{
  for(const change of ['settings','session','revision','owner','feedback']) {
    const f=fixture();
    await preservePartyAiSetup(f.db,'host','123456',1000);
    if(change==='settings')f.setup.settings.rounds=3;
    if(change==='session')f.setup.sessionId='other';
    if(change==='revision')f.party.revision++;
    if(change==='owner')f.setup.savedBy='someoneElse';
    if(change==='feedback'){
      f.setup.sessionId='unapproved';f.session.feedback=[];
      f.docs.set('promptdSessions/unapproved',{value:f.session,expiresAt:{toMillis:()=>10000}});
    } else f.docs.delete('promptdSessions/session');
    await assert.rejects(preservePartyAiSetup(f.db,'host','123456',2000),{code:'failed-precondition'});
  }
});

test('only current lobby host may preserve; repeated saves are idempotent',async()=>{
  const f=fixture();
  await assert.rejects(preservePartyAiSetup(f.db,'stranger','123456',1000),{code:'permission-denied'});
  await preservePartyAiSetup(f.db,'host','123456',1000);
  const snapshot=f.docs.get('promptdPartySetups/123456');
  f.docs.delete('promptdSessions/session');
  await preservePartyAiSetup(f.db,'host','123456',90000000);
  assert.equal(f.docs.get('promptdPartySetups/123456'),snapshot);
  f.party.phase='closed';
  await assert.rejects(preservePartyAiSetup(f.db,'host','123456',1000),{code:'permission-denied'});
});
