import test from 'node:test';
import assert from 'node:assert/strict';
import {generate,evaluate,similar} from './practice.js';
import {history} from './history.js';
import {mkdtempSync,rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';

const pairs=[
 ['en-de','English','Swiss Standard German','We see the city','Wir sehen die Stadt','sehen'],
 ['de-en','Swiss Standard German','English','Wir sehen die Stadt','We see the city','see'],
 ['de-fr','Swiss Standard German','French','Wir sehen die Stadt','Nous voyons la ville','voir'],
 ['de-la','Swiss Standard German','Classical Latin','Wir sehen die Stadt','Urbem videmus','video'],
 ['la-de','Classical Latin','Swiss Standard German','Urbem videmus','Wir sehen die Stadt','sehen']
];
for(const [course,source,target,question,answer,lemma] of pairs){
 test(course+' generation, similar, discussion, vocabulary, feedback and regrade',async()=>{
   const check=(prompt:string)=>assert.ok(prompt.includes('from '+source+' to '+target));
   const row=(n:number)=>['Grammar','Verb',question+' '+n,answer+' '+n,'Check agreement','Subject','Meaning'];
   const {exercises}=await generate({course,level:'A2'},async prompt=>{
     check(prompt);
     return {exercises:[1,2,3,4,5].map(row)};
   });
   const exercise=exercises[0];
   assert.equal(exercise.course,course);
   assert.equal(exercise.question,question+' 1');
   const fresh=await similar({course,exercise},async prompt=>{check(prompt);return {item:row(6)};});
   assert.equal(fresh.course,course);
   for(const mode of ['grade','challenge','explain','vocabulary','discuss']){
     const response=await evaluate({course,exercise,mode,answer,question:'Why?'},async prompt=>{
       check(prompt);
       assert.ok(prompt.includes('feedback in '+(course==='en-de'?'English':'German')));
       return {verdict:'partial',suggestion:answer,explanation:'Example',reply:'OK',wordCredit:[[answer.split(' ')[1],lemma]]};
     });
     if(mode==='discuss') assert.deepEqual(response,{reply:'OK'});
     else if(mode!=='explain') assert.ok('lemmaIds' in response && Array.isArray(response.lemmaIds) && response.lemmaIds.length===1);
   }
   await assert.rejects(evaluate({course:course==='de-fr'?'en-de':'de-fr',exercise,answer},async()=>({})),/another course/);
 });
}
test('unknown language pair never reaches the model',async()=>{
 await assert.rejects(generate({course:'de-it'},async()=>({})),/unknown course/);
});
test('SQLite recovery keeps matching exercise IDs in different courses and deduplicates legacy rows',t=>{
 const root=mkdtempSync(join(tmpdir(),'courses-'));
 t.after(()=>rmSync(root,{recursive:true,force:true}));
 const row={date:new Date().toISOString(),correct:true,id:'same'};
 const data={attempts:[row],corrections:[],topics:[]};
 const first=history(root,'A',{action:'save',revision:'',data});
 const result=history(root,'A',{action:'recover',revision:first.revision,data:{...data,attempts:[{...row,course:'en-de'},{...row,course:'la-de'}]}});
 assert.equal(result.data?.attempts.length,2);
});
