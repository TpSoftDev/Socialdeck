import {test} from 'node:test';
import assert from 'node:assert/strict';
import {publishCurrentPrompts,deliverGameplay} from '../src/gameplay-delivery.mjs';
function fixture(){
 const game={partyId:'123456',status:'playing',currentRound:1};
 const party={phase:'playing',activeGameId:'g'};
 const job={ready:[],status:'preparing'};
 const rows=[{id:'r1m2',value:{promptId:''}},{id:'r1m1',value:{promptId:''}}];
 const writes=[];
 const ref=path=>({path,collection:()=>({where:()=>({query:true})}),get:async()=>({data:()=>data(path)}),update:async value=>{writes.push([path,value]);}});
 const data=path=>path==='promptdGames/g'?game:path==='parties/123456'?party:path==='promptdGameplay/g'?{value:job}:{};
 const wrap=r=>({data:()=>data(r.path)});
 const tx={getAll:async(...refs)=>refs.map(wrap),get:async r=>r.query?{docs:rows.map(row=>({id:row.id,ref:ref(row.id),data:()=>row.value}))}:wrap(r),update:(r,v)=>{writes.push([r.path,v]);const row=rows.find(x=>x.id===r.path);if(row)Object.assign(row.value,v);}};
 return {game,party,job,rows,writes,db:{doc:ref,runTransaction:fn=>fn(tx)}};
}
test('only current round is published in match order; duplicates do not overwrite',async()=>{
 const f=fixture();f.job.ready=[{round:1,prompts:[{id:'a',text:'First'},{id:'b',text:'Second'}]},{round:2,prompts:[{id:'c',text:'Hidden'}]}];
 await publishCurrentPrompts(f.db,'g');
 assert.deepEqual(f.writes,[['r1m1',{promptId:'First',promptKey:'a'}],['r1m2',{promptId:'Second',promptKey:'b'}]]);
 await publishCurrentPrompts(f.db,'g');assert.equal(f.writes.length,2);
});
test('stale/disbanded game never receives generated prompts',async()=>{
 const f=fixture();f.party.activeGameId='new';
 assert.equal(await publishCurrentPrompts(f.db,'g'),false);assert.equal(f.writes.length,0);
});
test('worker publishes round one before generating later rounds',async()=>{
 const f=fixture();let calls=0;
 const worker={read:async()=>f.job,prepareNext:async()=>{
  calls++;if(calls===2)assert.equal(f.rows[0].value.promptId,'Second');
  f.job.ready.push({round:calls,prompts:[{id:'a',text:'First'},{id:'b',text:'Second'}]});
  if(calls===2)f.job.status='complete';return f.job;
 }};
 await deliverGameplay(f.db,worker,'g');assert.equal(calls,2);
 assert.deepEqual(f.writes.at(-1),['promptdRuntimeJobs/g',{status:'complete'}]);
});
test('failed generation reports failure without publishing placeholders',async()=>{
 const f=fixture();f.job.status='failed';
 await deliverGameplay(f.db,{read:async()=>f.job},'g');
 assert.ok(f.writes.some(([p,v])=>p==='promptdGames/g'&&v.promptPreparationStatus==='failed'));
 assert.equal(f.rows[0].value.promptId,'');
});

test('host transfer and removing a member during generation do not reset ready rounds',async()=>{
 const f=fixture();let calls=0;
 f.party.memberIds=['host','b','c','d'];f.party.hostId='host';
 const worker={read:async()=>f.job,prepareNext:async()=>{
  calls++;
  if(calls===1){f.party.hostId='b';f.party.memberIds=['b','c','d'];}
  else assert.equal(f.rows[1].value.promptId,'Round 1 A');
  f.job.ready.push({round:calls,prompts:[{id:`${calls}a`,text:`Round ${calls} A`},{id:`${calls}b`,text:`Round ${calls} B`}]});
  if(calls===3)f.job.status='complete';
 }};
 await deliverGameplay(f.db,worker,'g');
 assert.equal(calls,3);assert.equal(f.job.ready.length,3);
 assert.equal(f.rows[1].value.promptId,'Round 1 A');
 assert.deepEqual(f.writes.at(-1),['promptdRuntimeJobs/g',{status:'complete'}]);
});
