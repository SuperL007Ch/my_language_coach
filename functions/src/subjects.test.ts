import test from 'node:test';
import assert from 'node:assert/strict';
import {generate,similar,subjectPlan} from './practice.js';

test('five subjects by default, balanced subsets and rotating extra slots',()=>{
  assert.deepEqual(subjectPlan(undefined),['Daily life','Politics','Sport','Economics','Technology']);
  const six=[...subjectPlan(undefined),'My technical field'];
  for(let n=1;n<=6;n++){
    const choices=six.slice(0,n);
    const all=choices.flatMap((_,i)=>subjectPlan(choices,i));
    for(const choice of choices) assert.equal(all.filter(x=>x===choice).length,5);
  }
  assert.throws(()=>subjectPlan([]));
  assert.throws(()=>subjectPlan(['unknown']));
  assert.throws(()=>subjectPlan(['Politics'],-1));
});
const sample=[
 ['The train is late.','Der Zug hat Verspätung.'],
 ['The council will vote tomorrow.','Der Rat stimmt morgen ab.'],
 ['Our team won.','Unsere Mannschaft hat gewonnen.'],
 ['Prices have risen.','Die Preise sind gestiegen.'],
 ['We tested the sensor.','Wir haben den Sensor getestet.']
].map(([en,de])=>['Word order','Verb placement',en,de,'Find the verb','Verb second','Preserve meaning']);
test('subject assignment is separate from grammar and similar keeps its subject',async()=>{
 const result=await generate({subjects:['Daily life','Politics','Sport','Economics','My technical field'],technicalField:'automotive engineering',topics:['Word order']},async(_,data)=>{
   assert.equal((data.subjectPlan as string[])[4],'My technical field');
   assert.equal(data.technicalField,'automotive engineering');
   return {exercises:sample,subjects:data.subjectPlan};
 });
 assert.equal(result.exercises[1].category,'Word order');
 assert.equal(result.exercises[1].subject,'Politics');
 const next=await similar({subjects:['Politics'],exercise:result.exercises[1],technicalField:'private'},async(_,data)=>{
   assert.deepEqual(data.subjectPlan,['Politics']);
   assert.ok(!('technicalField' in data));
   return {subjects:['Politics'],item:['Word order','Verb placement','We voted yesterday.','Wir haben gestern abgestimmt.','Find the verb','Verb second','Meaning']};
 });
 assert.equal(next.subject,'Politics');
});
test('rejects a mixed batch when only sport was selected',async()=>{
  await assert.rejects(generate({subjects:['Sport'],technicalField:'example'},async(_,data)=>{
    assert.deepEqual(data.subjectPlan,Array(5).fill('Sport'));
    assert.equal('technicalField' in data,false);
    return {subjects:subjectPlan(undefined),exercises:sample};
  }),/do not match/);
});

test('general technology stays separate and all six subjects take turns',async()=>{
  for(let i=0;i<6;i++) {
    const plan=subjectPlan(undefined,i);
    assert.equal(new Set(plan).size,5);
    assert.ok(!plan.includes(subjectPlan(undefined,i+1)[0]));
  }
  await generate({subjects:['Technology'],technicalField:'private'},async(_,data)=>{
    assert.deepEqual(data.subjectPlan,Array(5).fill('Technology'));
    assert.ok(!('technicalField' in data));
    return {subjects:data.subjectPlan,exercises:sample};
  });
});
