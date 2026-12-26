import test from 'node:test';
import assert from 'node:assert/strict';
import {mkdtemp,readFile,rm,stat} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {acquireSingleInstance,releaseSingleInstance} from '../launcher.mjs';

test('one live verified instance is reused without replacing its lock',async()=>{
  const dir=await mkdtemp(join(tmpdir(),'language-coach-lock-'));
  try{
    const path=join(dir,'instance.lock');
    const owner=await acquireSingleInstance(path,dir);
    const first=JSON.parse(await readFile(path,'utf8'));
    const second=await acquireSingleInstance(path,dir,{checkHealth:async()=>true,isAlive:()=>true,waitMs:30});
    assert.equal(second.kind,'existing');
    assert.deepEqual(JSON.parse(await readFile(path,'utf8')),first);
    await releaseSingleInstance(owner);
    await assert.rejects(stat(path),{code:'ENOENT'});
  }finally{await rm(dir,{recursive:true,force:true});}
});

test('dead process lock is removed and a new owner acquires it',async()=>{
  const dir=await mkdtemp(join(tmpdir(),'language-coach-stale-'));
  try{
    const path=join(dir,'instance.lock');
    const stale=await acquireSingleInstance(path,dir);
    const text=JSON.parse(await readFile(path,'utf8'));
    text.pid=999999999;
    await (await import('node:fs/promises')).writeFile(path,JSON.stringify(text));
    await releaseSingleInstance(stale);
    const owner=await acquireSingleInstance(path,dir,{isAlive:()=>false});
    assert.equal(owner.kind,'owner');
    await releaseSingleInstance(owner);
  }finally{await rm(dir,{recursive:true,force:true});}
});

test('an unverified live lock is preserved and blocks a second launch',async()=>{
  const dir=await mkdtemp(join(tmpdir(),'language-coach-unknown-'));
  try{
    const path=join(dir,'instance.lock');
    const text=JSON.stringify({pid:42,nonce:'kept'});
    await (await import('node:fs/promises')).writeFile(path,text,{mode:0o600});
    await assert.rejects(
      acquireSingleInstance(path,dir,{checkHealth:async()=>false,isAlive:()=>true,waitMs:1}),
      error=>error.category==='instance-unverified',
    );
    assert.equal(await readFile(path,'utf8'),text);
  }finally{await rm(dir,{recursive:true,force:true});}
});
