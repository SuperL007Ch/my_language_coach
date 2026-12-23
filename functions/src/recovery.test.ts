import test from 'node:test';
import assert from 'node:assert/strict';
import {mkdtempSync,rmSync,readFileSync,readdirSync} from 'node:fs';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {history} from './history.js';
import {previewer, type Preview} from './preview.js';

const sample=(id:string)=>({
  corrections:[{id,words:3,mistakes:1,date:'2026-12-01',topics:[{category:'case'}]}],
  attempts:[{id,date:'2026-12-01',correct:true}],topics:[{category:'case',examples:[{}],count:1}]
});
test('migration and merge preserve distinct records, regrades and account boundaries',t=>{
  const root=mkdtempSync(join(tmpdir(),'coach-'));
  t.after(()=>rmSync(root,{recursive:true,force:true}));
  const run=(action:string,revision:unknown='',data?:unknown)=>history(root,'A',{action,revision,data});
  const first=run('recover','',sample('recent'));
  const other=history(root,'B',{action:'load'});
  assert.equal(other.data,null);
  const merged=run('recover',first.revision,sample('older'));
  const again=run('recover',merged.revision,sample('older'));
  assert.equal(again.data?.corrections.length,2);
  assert.equal(again.data?.topics[0].count,2);
  assert.equal(again.data?.attempts.length,2);
  assert.throws(()=>run('save',merged.revision,sample('older')),/another tab/);
  assert.throws(()=>run('save',again.revision,sample('older')));
  assert.throws(()=>run('recover',again.revision,{}));
  assert.equal(run('load').data?.corrections.length,2);
});
test('on-disk snapshots recover missing SQLite and deliberate deletion remains deleted',t=>{
  const root=mkdtempSync(join(tmpdir(),'coach-'));
  t.after(()=>rmSync(root,{recursive:true,force:true}));
  const run=(action:string,revision:unknown='',data?:unknown)=>history(root,'A',{action,revision,data});
  const first=run('recover','',sample('first'));
  run('save',first.revision,first.data);
  const dir=join(root,'learning',readdirSync(join(root,'learning'))[0]);
  assert.equal(JSON.parse(readFileSync(join(dir,'backup.json.previous'),'utf8')).account,'A');
  rmSync(join(dir,'history.sqlite'));
  const restored=run('load');
  assert.deepEqual(restored.data,first.data);
  run('delete',restored.revision);
  assert.equal(run('load').data,null);
  assert.deepEqual(readdirSync(dir),['history.sqlite']);
});
test('both previews before metadata, arbitrary chunk boundaries and escaped punctuation',()=>{
  const results:Preview[]=[];
  const feed=previewer('original',v=>results.push(v));
  const first='Grüezi, "Team"!\nBis morgen.';
  const second='Grüezi miteinander!';
  for(const char of '{"correctedText":'+JSON.stringify(first)+',') feed(char);
  assert.deepEqual(results,[{correctedText:first}]);
  feed('"improvedText":'+JSON.stringify(second)+',"mistakes":[');
  assert.deepEqual(results[1],{correctedText:first,improvedText:second});
  feed(']}');
  assert.equal(results.length,2);
});
test('no partial field display, null means reuse and wrong order waits for full validation',()=>{
  const results:Preview[]=[];
  const feed=previewer('Grüezi.',v=>results.push(v));
  feed('{"correctedText":nu');
  assert.equal(results.length,0);
  feed('ll,"improvedText":null,');
  assert.equal(results[1].improvedText,'Grüezi.');
  previewer('text',()=>assert.fail())('{"mistakes":[],"correctedText":"x"}');
});
