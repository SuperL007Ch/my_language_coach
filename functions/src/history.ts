import {DatabaseSync} from 'node:sqlite';
import {createHash,randomUUID} from 'node:crypto';
import {mkdirSync,chmodSync,existsSync,readFileSync,renameSync,writeFileSync,rmSync} from 'node:fs';
import {join} from 'node:path';

type Row = Record<string,any>;
const check = (condition:unknown) => {
  if (!condition) throw new Error('Invalid learning history. Original data was left untouched.');
};
const validObject=(v:unknown)=>v && typeof v==='object' && !Array.isArray(v);
function validate(data:Row) {
  check(validObject(data));
  for (const key of ['corrections','attempts','topics']) {
    check(Array.isArray(data[key]));
    for (const r of data[key]) {
      check(validObject(r));
      if(key!=='topics') check(typeof r.date==='string' && Number.isFinite(Date.parse(r.date)));
      if(key==='corrections') check(Number.isSafeInteger(r.words) && Number.isSafeInteger(r.mistakes) && Array.isArray(r.topics));
      if(key==='attempts') check(typeof r.correct==='boolean');
      if(key==='topics') check(typeof r.category==='string' && Number.isSafeInteger(r.count) && Array.isArray(r.examples));
    }
  }
  check(!data.preferences || validObject(data.preferences));
  return data;
}
const digest=(s:string)=>createHash('sha256').update(s).digest('hex');
function merge(current:Row,old:Row) {
  const result=structuredClone(current);
  for(const key of ['corrections','attempts']) {
    const identity=(r:Row)=>JSON.stringify([r.course??'en-de',r.id ?? r.exerciseId ?? digest(JSON.stringify(r))]);
    const seen=new Set(result[key].map(identity));
    for(const row of old[key]) {
      if(seen.has(identity(row))) continue;
      seen.add(identity(row));
      result[key].push(row);
    }
    result[key].sort((a:Row,b:Row)=>Date.parse(a.date)-Date.parse(b.date));
  }
  const topics=new Map<string,Row>();
  for(const topic of [...current.topics,...old.topics]) {
    const prior=topics.get(topic.category);
    if(!prior || topic.count>prior.count) topics.set(topic.category,structuredClone(topic));
  }
  const examples=new Map<string,Row[]>();
  for(const row of result.corrections) if((row.course??'en-de')==='en-de') for(const t of row.topics) {
    const category=t.category || 'Other';
    const list=examples.get(category) ?? [];
    list.push(t);
    examples.set(category,list);
  }
  for(const [category,list] of examples) {
    const prev=topics.get(category);
    if(!prev || prev.count<list.length) topics.set(category,{id:prev?.id??category,category,count:list.length,examples:list});
  }
  result.topics=[...topics.values()];
  return result;
}

// Synchronous transactions are short and serialised on the local server.
export function history(root:string,account:string,body:Row) {
  const dir=join(root,'learning',digest(account));
  mkdirSync(dir,{recursive:true,mode:0o700});
  chmodSync(dir,0o700);
  const file=join(dir,'history.sqlite');
  const backup=join(dir,'backup.json');
  const db=new DatabaseSync(file);
  try {
    chmodSync(file,0o600);
    db.exec('PRAGMA secure_delete=ON; CREATE TABLE IF NOT EXISTS state (id INTEGER PRIMARY KEY, rev TEXT, payload TEXT); BEGIN IMMEDIATE');
    const row=db.prepare('SELECT * FROM state WHERE id=1').get();
    let revision=row?.rev ?? '';
    let data=row?.payload ? validate(JSON.parse(String(row.payload))) : null;
    const save=(value:Row|null)=>{
      const payload=value?JSON.stringify(validate(value)):null;
      check(!payload || Buffer.byteLength(payload)<12_000_000);
      const next=randomUUID();
      db.prepare('INSERT OR REPLACE INTO state VALUES(1,?,?)').run(next,payload);
      if(payload) {
        const tmp=backup+'.'+next+'.tmp';
        writeFileSync(tmp,JSON.stringify({account,data:value}),{mode:0o600,flag:'wx'});
        if(existsSync(backup)) renameSync(backup,backup+'.previous');
        renameSync(tmp,backup);
      } else {
        for(const path of [backup,backup+'.previous']) rmSync(path,{force:true});
      }
      revision=next;
      data=value;
    };
    if(body.action==='load') {
      if(!row) {
        const path=[backup,backup+'.previous'].find(p=>existsSync(p));
        if(path) {
          const snapshot=JSON.parse(readFileSync(path,'utf8'));
          check(snapshot.account===account);
          save(validate(snapshot.data));
        } else if(body.legacy) save(validate(body.legacy));
      }
    } else {
      if(body.revision!==revision) throw Object.assign(new Error('History changed in another tab. Reload before saving.'),{status:409});
      if(body.action==='save') {
        const incoming=validate(body.data);
        if(data) {
          const ids=new Set(incoming.corrections.map((r:Row)=>r.id??r.date));
          check(data.corrections.every((r:Row)=>ids.has(r.id??r.date)));
        }
        save(incoming);
      } else if(body.action==='recover') {
        const source=validate(body.data);
        save(data?merge(data,source):source);
      } else if(body.action==='delete') save(null);
      else throw new Error('Unknown history action.');
    }
    db.exec('COMMIT');
    return {revision,data:body.action==='save'?undefined:data};
  } finally { db.close(); }
}
