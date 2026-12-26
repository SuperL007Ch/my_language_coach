import test from 'node:test';
import assert from 'node:assert/strict';
import {generate,evaluate,similar} from './practice.js';
const samples={
  de:['der Hund','die Katze','das Kind','Der Hund schläft.','Die Katze und das Kind spielen.','Der Hund spielt.'],
  en:['the dog','the cat','the child','The dog sleeps.','The cat and the child play.','The dog plays.'],
  fr:['le chien','le chat',"l’enfant",'Le chien dort.',"Le chat et l’enfant jouent.",'Le chien joue.'],
  la:['canis','felis','puer','Canis dormit.','Felis et puer ludunt.','Canis ludit.']
};
for(const course of ['de-en','de-fr','de-la','la-de']){
 test(course+' cards, word evaluation, two related sentences and extra practice',async()=>{
   const [a,b]=course.split('-') as (keyof typeof samples)[];
   const rows=samples[a].map((x,i)=>[x,samples[b][i],'Tipp','Erklärung']);
   const body={level:'A1',course,subjects:['Daily life']};
   const {exercises}=await generate(body,async()=>({words:rows.slice(0,3),sentences:rows.slice(3,5)}));
   assert.deepEqual(exercises.map(x=>Reflect.get(x,'stage')),['word','word','word','sentence','sentence']);
   const exercise=exercises[0];
   await evaluate({course,exercise,answer:samples[b][0]},async prompt=>{
     assert.match(prompt,/article is optional/);
     return {verdict:'correct',suggestion:'OK',explanation:'OK'};
   });
   const extra=await similar({...body,exercise},async()=>({item:rows[5]}));
   assert.equal(extra.question,rows[5][0]);
   await assert.rejects(generate(body,async()=>({words:rows.slice(0,3),sentences:[rows[3],rows[5]]})),/reuse/);
   await assert.rejects(generate(body,async()=>({words:rows.slice(0,3),sentences:[rows[3],['Das Kind spielt heute mit dem Hund im Garten.','The child plays.','Tipp','Erklärung']]})),/short/);
 });
}
