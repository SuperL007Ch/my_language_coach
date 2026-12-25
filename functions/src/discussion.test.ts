import test from 'node:test';
import assert from 'node:assert/strict';
import {evaluate} from './practice.js';
const exercise={
 category:'Usage',type:'Translation',learningObjective:'Choice of noun',
 question:'Local residents are concerned.',instructions:'Translate to German.',
 referenceAnswer:'Die Anwohnerinnen und Anwohner sind besorgt.',evaluationCriteria:['Meaning'],
 hint:'Think about location',explanation:'People nearby.'
};
const request={exercise,mode:'discuss',question:'Why not Bewohner?',account:'private'};
test('discussion supports revealed solutions, sends only context and never grades',async()=>{
 const first=await evaluate(request,async(_,data)=>{
   assert.equal(data.account,undefined);
   assert.equal(data.answer,'');
   return {reply:'Nearby residents.',verdict:'incorrect'};
 });
 assert.deepEqual(first,{reply:'Nearby residents.'});
 const history=[{question:request.question,...first}];
 await evaluate({...request,question:'And a building?',history,answer:'Bewohner'},async(_,data)=>{
   assert.deepEqual(data.history,history);
   assert.equal(data.answer,'Bewohner');
   return {reply:'Bewohner works for a building.'};
 });
});
test('reject invalid discussion data and empty replies',async()=>{
 for(const bad of [{question:' '},{history:[{}]},{question:'x'.repeat(601)},{history:Array(4).fill({question:'a',reply:'b'})}]){
   await assert.rejects(evaluate({...request,...bad},async()=>({reply:'unexpected'})));
 }
 await assert.rejects(evaluate(request,async()=>({reply:''})));
});
