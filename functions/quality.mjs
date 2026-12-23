// Explicitly opt in to live use. No saved user text, scores or credentials.
import assert from 'node:assert/strict';
const groups = [
 ['Translation','Translate into German.','I spoke to the supplier yesterday.','Ich habe gestern mit dem Lieferanten gesprochen.',[
 ['Gestern habe ich mit dem Lieferanten gesprochen.','accept'],
 ['Ich habe mich gestern mit dem Lieferanten unterhalten.','accept'],
 ['Ich habe gestern mit der Lieferant gesprochen.','reject']]],
 ['Gap fill','Complete with arbeiten in Präteritum.','Gestern ___ wir gemeinsam am Projekt.','Gestern arbeiteten wir gemeinsam am Projekt.',[
 ['arbeiteten','accept'],['Gestern arbeiteten wir gemeinsam am Projekt.','accept'],['wollten','reject']]],
 ['Open gap','Supply any natural verb.','Gestern ___ wir am Bericht.','Gestern arbeiteten wir am Bericht.',[
 ['schrieben','accept'],['arbeiteten','accept'],['besprachen','reject']]],
 ['Passive voice','Rewrite in present passive, retaining the agent.','Die Techniker prüfen die Anlage.','Die Anlage wird von den Technikern geprüft.',[
 ['Von den Technikern wird die Anlage geprüft.','accept'],['Die Techniker prüfen die Anlage.','objective'],['Die Anlage werden von den Technikern geprüft.','reject']]],
 ['Professional writing','Ask politely in formal German.','Request the results by Friday.','Könnten Sie mir bitte die Ergebnisse bis Freitag schicken?',[
 ['Würden Sie mir bitte die Ergebnisse bis Freitag zusenden?','accept'],['Könnten Sie mir die Ergebnisse bitte bis Freitag zukommen lassen?','accept'],['Ich schicke Ihnen die Ergebnisse am Freitag.','reject']]],
 ['Synonyms','Replace bekommen with a formal synonym.','Wir haben die Muster bekommen.','Wir haben die Muster erhalten.',[
 ['Die Muster haben wir erhalten.','accept'],['Wir haben die Muster erhalten.','accept'],['Wir bekommen die Muster.','reject']]],
 ['Relative clause','Join using a relative clause.','Ich entwickle eine App. Sie hilft mir beim Lernen.','Ich entwickle eine App, die mir beim Lernen hilft.',[
 ['Ich entwickle eine App, welche mir beim Lernen hilft.','accept'],['Ich entwickle eine App, das mir beim Lernen hilft.','reject'],['Ich entwickle eine App und sie hilft mir beim Lernen.','objective']]],
 ['Meaning','Translate, keeping the deadline and quantity.','Please deliver 12 units by Tuesday.','Bitte liefern Sie 12 Stück bis Dienstag.',[
 ['Bitte liefern Sie bis Dienstag zwölf Stück.','accept'],['Bitte liefern Sie 20 Stück bis Dienstag.','reject'],['Bitte liefern Sie die zwölf Stück spätestens am Dienstag.','accept']]],
 ['Vocabulary','Use unterstützen in a sentence.','Describe a colleague helping you.','Meine Kollegin unterstützt mich.',[
 ['Mein Kollege unterstützt mich bei der Planung.','accept'],['Mein Kollege unterstützt mir.','reject'],['Meine Kollegin hilft mir.','objective']]],
 ['Word order','Correct the subordinate clause.','Ich denke, dass er kommt heute.','Ich denke, dass er heute kommt.',[
 ['Ich denke, dass er heute kommt.','accept'],['Ich denke, dass er kommt heute.','reject'],['Ich denke, dass er heute nicht kommt.','reject']]],
];
const rows=groups.flatMap(([type,instructions,question,referenceAnswer,cases])=>cases.map(([answer,expected])=>({
 exercise:{type,category:type,learningObjective:type,instructions,question,referenceAnswer,evaluationCriteria:[instructions],hint:'Consider the objective.',explanation:'Evaluate according to the given task.'},answer,expected})));
assert.equal(rows.length,30);
assert.ok(rows.every(r=>r.answer && r.exercise.question));
if(!process.argv.includes('--live')){
 console.log('30 cases loaded. No inference performed. --live explicitly authorises up to 30 ChatGPT requests.');
}else{
 const base='http://127.0.0.1:1455';
 const headers={origin:'http://127.0.0.1:5173','x-local-coach':'1','content-type':'application/json'};
 const user=await (await fetch(base+'/auth/status',{headers})).json();
 assert.ok(user.connected && user.accountId,'Sign in first.');
 let failed=0;
 for(const [i,{exercise,answer,expected}] of rows.entries()){
 const response=await fetch(base+'/api/practice/evaluate',{method:'POST',headers,body:JSON.stringify({exercise,answer,account:user.accountId})});
 if(!response.ok)throw Error('Stopped at case '+(i+1)+' HTTP '+response.status);
 const {verdict}=await response.json();
 const ok=expected==='accept'?['style','correct'].includes(verdict):expected==='objective'?verdict==='objective':['incorrect','partial','objective'].includes(verdict);
 console.log(i+1,exercise.type,expected,verdict,ok?'OK':'REVIEW');
 if(!ok)failed++;
 }
 console.log(failed,'cases for human review');if(failed)process.exitCode=1;
}
