import assert from 'node:assert/strict';
import test from 'node:test';
import {generate,evaluate,similar,validateFeedback,validatePractice} from './practice.js';
const exercise={
 category:'Business German',type:'Translation',learningObjective:'Time expression',
 question:'I spoke to the supplier yesterday.',instructions:'Translate to German.',
 referenceAnswer:'Ich habe gestern mit dem Lieferanten gesprochen.',evaluationCriteria:['Keep meaning'],
 hint:'Use mit',explanation:'Mit requires the dative.'
};
const batch={exercises:['Monday','Tuesday','Wednesday','Thursday','Friday'].map((day,i)=>({
 ...exercise,question:'I will call on '+day+'.',
 referenceAnswer:'Ich rufe am '+['Montag','Dienstag','Mittwoch','Donnerstag','Freitag'][i]+' an.'
}))};
test('rejects a correct German sentence disguised as an exercise and leaked answers',()=>{
 const german='Der neue Prozess verbessert die Effizienz, aber die Änderung ist noch nicht beschlossen.';
 const check=(patch:Partial<typeof exercise>)=>validatePractice({exercises:[{...exercise,...patch},...batch.exercises.slice(1)]});
 assert.throws(()=>check({question:'The project manager says: “'+german+'” Replace any spelling.',referenceAnswer:german}),/visible/);
 assert.throws(()=>check({question:german}),/English/);
 assert.throws(()=>check({type:'Rewrite'}),/translation/);
 assert.throws(()=>check({hint:exercise.referenceAnswer}),/visible/);
 assert.throws(()=>check({referenceAnswer:'Die Straße ist gesperrt.'}),/Swiss/);
 assert.equal(check({question:'The new process improves efficiency, but the change has yet to be approved.',referenceAnswer:german})[0].referenceAnswer,german);
});
test('similar also requires a fresh English sentence',async()=>{
 await assert.rejects(similar({exercise},async()=>({...batch.exercises[0],type:'Rewrite'})));
 const next=await similar({exercise},async()=>batch.exercises[0]);
 assert.equal(next.type,'Translation');
 assert.match(next.instructions,/Swiss Standard German/);
});
for(const n of [0,1,4])test('passes '+n+' arbitrary categories to generation',async()=>{
 const topics=Array.from({length:n},(_,i)=>'unseen category '+i);
 const result=await generate({topics},async(_,data)=>{assert.deepEqual(data.topics,topics);return batch;});
 assert.equal(new Set(result.exercises.map(x=>x.id)).size,5);
});
test('rejects short batches, empty criteria, repeated questions, unknown verdicts',()=>{
 assert.throws(()=>validatePractice({exercises:[]}));
 assert.throws(()=>validatePractice({exercises:batch.exercises.map(x=>({...x,evaluationCriteria:[]}))}));
 assert.throws(()=>validatePractice({exercises:batch.exercises.map(x=>({...x,question:'same'}))}));
 assert.throws(()=>validateFeedback({verdict:'maybe',explanation:'a',suggestion:'b'}));
});
test('alternative is forwarded unchanged to evaluator and recheck includes challenge', async()=>{
 const answer='Gestern habe ich mit dem Lieferanten gesprochen.';
 const result=await evaluate({exercise,answer,mode:'challenge',reason:'Time first'},async(_,data)=>{
 assert.equal(data.reason,'Time first');assert.equal(data.answer,answer);
 return {verdict:'correct',explanation:'Alternative',suggestion:answer};
 });
 assert.equal(result.verdict,'correct');
});
test('similar rejects duplicate question',async()=>{
 await assert.rejects(similar({exercise},async()=>exercise));
});

test('compact exercises preserve the browser fields and validation',async()=>{
  const rows=batch.exercises.map(x=>[x.category,x.learningObjective,x.question,x.referenceAnswer,x.hint,x.explanation,x.evaluationCriteria[0]]);
  const result=await generate({},async()=>({exercises:rows}));
  assert.equal(result.exercises.length,5);
  assert.equal(result.exercises[0].type,'Translation');
  assert.deepEqual(result.exercises[0].evaluationCriteria,exercise.evaluationCriteria);
  const next=await similar({exercise},async()=>({item:rows[1]}));
  assert.equal(next.question,batch.exercises[1].question);
  assert.throws(()=>validatePractice({exercises:rows.map(x=>x.slice(1))}));
  assert.throws(()=>validatePractice({exercises:rows.map(x=>[...x.slice(0,4),x[3],...x.slice(5)])}));
});

test('accepted inflections count once across answers within one account', async()=>{
  async function ids(answer:string,lemmas:unknown[],verdict='correct',account='A') {
    const row=await evaluate({exercise,answer,account},async(_,data)=>{
      assert.ok(Array.isArray(data.answerTokens));
      const tokens=data.answerTokens as string[];
      return {verdict,explanation:'Feedback',suggestion:'Different words',
        wordCredit:lemmas.map((lemma,i)=>[tokens[i],lemma])};
    });
    return 'lemmaIds' in row ? row.lemmaIds as string[] : [];
  }
  const first=await ids('Häuser Haus ging gehe gegangen.', ['Haus','haus','gehen','gehen','gehen']);
  assert.equal(first.length,2);
  assert.deepEqual(first,await ids('Haus gehen',['Haus','gehen'],'style'));
  assert.notDeepEqual(first,await ids('Haus gehen',['Haus','gehen'],'correct','B'));
  assert.deepEqual(await ids('Häuser',['Haus'],'incorrect'),await ids('Haus',['Haus']));
  assert.deepEqual(await ids('ging gehe',['gehen']),await ids('gehen',['gehen']));
  assert.deepEqual(await ids('ging gehe',['gehen','sein','spielen']),[]);
  assert.deepEqual(await ids('Anna kam',[null,'two words']),[]);
  assert.equal((await ids('entwickle entwickelt Entwicklung',['entwickeln','entwickeln','Entwicklung'])).length,2);
});

test('vocabulary-only request never regrades or sends the account',async()=>{
 const row=await evaluate({exercise,account:'A',mode:'vocabulary',answer:'Häuser Haus'},async(_,data)=>{
   assert.deepEqual(data,{source:exercise.question,answer:'Häuser Haus',answerTokens:['Häuser','Haus']});
   return {wordCredit:[['Häuser','Haus']],verdict:'incorrect'};
 });
 assert.equal(row.verdict,undefined);
 assert.ok('lemmaIds' in row && row.lemmaIds?.length===1);
});

test('score words independently and reject words supplied only by the correction',async()=>{
 const run=(verdict:string,wordCredit:unknown)=>evaluate({exercise,answer:'Ich habe ein App entwickelt.',account:'A'},
   async()=>({verdict,explanation:'Article',suggestion:'eine App',wordCredit}));
 for(const verdict of ['correct','style','partial','incorrect','objective']){
   const row=await run(verdict,[['Ich','ich'],['habe','haben'],['eine','ein'],['App','App'],['entwickelt','entwickeln']]);
   assert.equal(row.verdict,verdict);
   assert.ok('lemmaIds' in row && Array.isArray(row.lemmaIds) && row.lemmaIds.length===4);
 }
 for(const verdict of ['uncertain','defective']){
   assert.equal('lemmaIds' in await run(verdict,[['App','App']]),false);
 }
 assert.equal('lemmaIds' in await run('incorrect',undefined),false);
 const empty=await run('incorrect',[]);
 assert.ok('lemmaIds' in empty && empty.lemmaIds?.length===0);
});
