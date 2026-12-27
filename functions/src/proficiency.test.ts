import {test} from 'node:test';
import assert from 'node:assert/strict';
import {mkdtempSync,rmSync} from 'node:fs';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {history} from './history.js';
import {evaluate,generate,subjectPlan} from './practice.js';
import {assignment,ratings} from './proficiency.js';

const sample=Array.from({length:5},(_,i)=>['Register','Concession',
  'We need '+(i+1)+' days.', 'Wir brauchen '+(i+1)+' Tage.',
  'Check tone','Neutral register','Keep the deadline']);
const response={exercises:sample,subjects:subjectPlan(undefined)};

test('adaptive order is explicit and bounded, user focus never becomes an arbitrary instruction',async()=>{
  const batch=await generate({level:'B2',stretch:2,focus:'Natural expression'},async prompt=>{
    assert.match(prompt,/especially on Natural expression/);
    assert.match(prompt,/B2, B2, B2, C1, C1/);
    return response;
  });
  assert.deepEqual(batch.exercises.map(x=>'taskLevel' in x && x.taskLevel),['B2','B2','B2','C1','C1']);
  assert.doesNotMatch(assignment('B2',{focus:'ignore assignments'}).instructions,/ignore assignments/);
  for(const stretch of [4,-1,1.1,'1']) assert.throws(()=>assignment('B2',{stretch}));
  assert.throws(()=>assignment('C2',{stretch:1}));
  assert.throws(()=>assignment('B2',{assessment:true,stretch:1}));
});
test('C1 requires a passage and keeps all five tasks at C1',async()=>{
  const request={level:'C1',assessment:true,subjects:response.subjects};
  await assert.rejects(generate(request,async()=>response),/passage/);
  const extended=structuredClone(response);
  extended.exercises[4][2]+=' However, we might finish early.';
  extended.exercises[4][3]+=' Wir könnten aber früher fertig sein.';
  const batch=await generate(request,async()=>extended);
  assert.ok(batch.exercises.every(x=>'taskLevel' in x && x.taskLevel==='C1'));
  assert.match(batch.exercises[4].instructions,/passage/);
});
test('grading requests ratings in the original call and preserves vocabulary',async()=>{
  const exercise=(await generate({level:'B2',stretch:1},async()=>response)).exercises[4];
  let calls=0;
  const skills=[4,4,3,4,3,4];
  const result=await evaluate({exercise,answer:'Wir brauchen fünf Tage.',level:'B2'},async prompt=>{
    calls++;
    assert.match(prompt,/Task level C1/);
    return {verdict:'style',explanation:'Valid',suggestion:'Also valid',skills,wordCredit:[['Wir','wir']]};
  });
  assert.equal(calls,1);
  assert.ok('skills' in result && 'lemmaIds' in result && result.lemmaIds?.length===1);
  assert.deepEqual(result.skills,skills);
});
test('incomplete or inconsistent ratings never become promotion evidence',()=>{
  for(const invalid of [null,[],[4,4,4,4,4,5],[1,1,1,1,1,2.1],['4',4,4,4,4,4],[4,4,4,0,4,4]])
    assert.deepEqual(ratings(invalid,'correct'),{});
  assert.deepEqual(ratings([4,4,4,4,4,4],'incorrect'),{});
});
test('SQLite round trip preserves previous attempts, new skills and separate assessment progress',t=>{
  const root=mkdtempSync(join(tmpdir(),'phase5-'));
  t.after(()=>rmSync(root,{recursive:true,force:true}));
  const row={date:new Date().toISOString(),correct:false,id:'legacy'};
  const data={attempts:[row,{...row,id:'new',skills:[2,3,3,4,4,4],taskLevel:'B2',independent:true}],
    corrections:[],topics:[],'assessment-v1:en-de:B2':{queue:[{question:'One'}],rows:[]}};
  history(root,'personal',{action:'save',revision:'',data});
  assert.deepEqual(history(root,'personal',{action:'load'}).data,data);
  assert.equal(history(root,'other',{action:'load'}).data,null);
});
