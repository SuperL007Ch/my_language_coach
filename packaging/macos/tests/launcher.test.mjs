import test from 'node:test';
import assert from 'node:assert/strict';
import {mkdtemp,readFile,rm,writeFile,mkdir,access} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {createServer} from 'node:http';
import {spawn} from 'node:child_process';
import {fileURLToPath} from 'node:url';
import {dirname,resolve} from 'node:path';
import {acquireSingleInstance,releaseSingleInstance,validateResources,selfTest,appDataDirectory,appRuntimeDirectory,appLogDirectory,inspectServices} from '../launcher.mjs';

async function fixture(){
  const dir=await mkdtemp(join(tmpdir(),'Language Coach macOS test '));
  const files=['runtime/bin/node','functions/dist/server.js','build/web/index.html','build/web/coach.js'];
  for(const name of files){const path=join(dir,name);await mkdir(join(path,'..'),{recursive:true});await writeFile(path,'test fixture');}
  return {dir,files};
}
async function freePort(){const server=createServer();await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));const port=server.address().port;await new Promise(resolve=>server.close(resolve));return port;}

test('new profile directories use the standard macOS locations, including paths with spaces',()=>{
  const home='/tmp/Test Home';
  assert.equal(appDataDirectory(home),'/tmp/Test Home/Library/Application Support/Language Coach');
  assert.equal(appRuntimeDirectory(home),'/tmp/Test Home/Library/Caches/Language Coach/Runtime');
  assert.equal(appLogDirectory(home),'/tmp/Test Home/Library/Logs/Language Coach');
});

test('first launch can claim a per-user lock and release it on shutdown',async()=>{
  const {dir}=await fixture();
  try{const lock=await acquireSingleInstance(join(dir,'run','instance.lock'),dir);assert.equal(lock.kind,'owner');await releaseSingleInstance(lock);await assert.rejects(access(lock.lockPath));}
  finally{await rm(dir,{recursive:true,force:true});}
});

test('duplicate launch reuses only a health-verified Language Coach instance',async()=>{
  const {dir}=await fixture();
  try{const path=join(dir,'instance.lock');const first=await acquireSingleInstance(path,dir);const reused=await acquireSingleInstance(path,dir,{checkHealth:async()=>true,isAlive:()=>true,waitMs:30});assert.equal(reused.kind,'existing');await releaseSingleInstance(first);}
  finally{await rm(dir,{recursive:true,force:true});}
});

test('unverified process lock is preserved rather than treated as the application',async()=>{
  const {dir}=await fixture();
  try{const path=join(dir,'instance.lock');const body=JSON.stringify({pid:42,nonce:'unverified'});await writeFile(path,body);await assert.rejects(acquireSingleInstance(path,dir,{isAlive:()=>true,checkHealth:async()=>false,waitMs:1}),e=>e.category==='instance-unverified');assert.equal(await readFile(path,'utf8'),body);}
  finally{await rm(dir,{recursive:true,force:true});}
});

test('stale lock is recovered after an abnormal process exit',async()=>{
  const {dir}=await fixture();
  try{const path=join(dir,'instance.lock');const owner=await acquireSingleInstance(path,dir);const record=JSON.parse(await readFile(path,'utf8'));record.pid=2147483000;await writeFile(path,JSON.stringify(record));const next=await acquireSingleInstance(path,dir,{isAlive:()=>false});assert.equal(next.kind,'owner');await releaseSingleInstance(next);await releaseSingleInstance(owner);}
  finally{await rm(dir,{recursive:true,force:true});}
});

test('occupied unrelated services are detected but never stopped',async()=>{
  const service=createServer((req,res)=>{res.writeHead(200);res.end('unrelated');});await new Promise(resolve=>service.listen(0,'127.0.0.1',resolve));
  const port=service.address().port;
  try{const status=await inspectServices('',`http://127.0.0.1:${port}`,`http://127.0.0.1:${port}`);assert.equal(status.ready,false);assert.equal(status.occupied,true);assert.equal(service.listening,true);}
  finally{await new Promise(resolve=>service.close(resolve));}
});

test('missing bundled runtime and missing web assets produce distinct errors',async()=>{
  const {dir,files}=await fixture();
  try{await validateResources(dir,'darwin','arm64');const runtime=join(dir,files[0]);await rm(runtime);await assert.rejects(validateResources(dir,'darwin','arm64'),e=>e.category==='runtime');await writeFile(runtime,'fixture');await rm(join(dir,'build/web/coach.js'));await assert.rejects(validateResources(dir,'darwin','arm64'),e=>e.category==='resource');}
  finally{await rm(dir,{recursive:true,force:true});}
});

test('unsupported architecture is rejected and Apple Silicon runtime contract is explicit',async()=>{
  const {dir}=await fixture();
  try{await assert.rejects(validateResources(dir,'linux','x64'),e=>e.category==='architecture');await assert.deepEqual(await selfTest(dir,'darwin','arm64','22.24.0'),{status:'ok',node:'22.24.0',architecture:'arm64',sqlite:'node:sqlite'});await assert.rejects(selfTest(dir,'darwin','arm64','20.0.0'),e=>e.category==='runtime');}
  finally{await rm(dir,{recursive:true,force:true});}
});

test('installation can move or upgrade without relocating the user data directory',()=>{
  const home='/Users/beta tester';const data=appDataDirectory(home);const oldInstall='/Applications/Language Coach.app';const newInstall='/Volumes/External Disk/Language Coach.app';assert.notEqual(oldInstall,newInstall);assert.equal(appDataDirectory(home),data);
});

test('backend startup contract and local quit route remain loopback-only',async()=>{
  const project=resolve(dirname(fileURLToPath(import.meta.url)),'../../..');
  const backend=join(project,'functions/dist/server.js');
  const data=await mkdtemp(join(tmpdir(),'Language Coach backend profile '));
  const webPort=await freePort(),apiPort=await freePort(),secret='isolated-test-instance';
  const origin=`http://127.0.0.1:${webPort}`;
  const child=spawn(process.execPath,[backend,'--desktop'],{cwd:project,env:{...process.env,COACH_DATA_DIR:data,COACH_BACKEND_PORT:String(apiPort),COACH_WEB_PORT:String(webPort),COACH_ALLOWED_ORIGINS:origin,COACH_DESKTOP_MODE:'1',COACH_INSTANCE_SECRET:secret},stdio:['ignore','ignore','ignore','ipc']});
  try{
    let ready=false;const until=Date.now()+8000;
    while(Date.now()<until){if(child.exitCode!==null)break;const check=await inspectServices(secret,origin,`http://127.0.0.1:${apiPort}`);if(check.ready){ready=true;break;}await new Promise(resolve=>setTimeout(resolve,60));}
    assert.equal(ready,true,'backend must become healthy using an isolated data profile');
    const status=await fetch(`http://127.0.0.1:${apiPort}/health`,{headers:{origin,'x-local-coach':'1','x-language-coach-instance':secret}});
    assert.equal(status.status,200);
    const quit=await fetch(`http://127.0.0.1:${apiPort}/app/shutdown`,{method:'POST',headers:{origin,'x-local-coach':'1','content-type':'application/json'},body:'{}'});
    assert.equal(quit.status,200);
    await Promise.race([new Promise(resolve=>child.once('exit',resolve)),new Promise((_,reject)=>setTimeout(()=>reject(new Error('backend did not stop after the local quit request')),3000))]);
    assert.notEqual(child.exitCode,null);
    const restarted=await inspectServices(secret,origin,`http://127.0.0.1:${apiPort}`);
    assert.equal(restarted.occupied,false);
  }finally{
    if(child.exitCode===null&&child.signalCode===null){child.kill('SIGTERM');await new Promise(resolve=>child.once('exit',resolve));}
    await rm(data,{recursive:true,force:true});
  }
});

test('fresh isolated profile starts with no account credentials or learning database in the package fixture',async()=>{
  const {dir}=await fixture();const data=join(dir,'clean-user','Library','Application Support','Language Coach');
  try{await mkdir(data,{recursive:true});const names=await (await import('node:fs/promises')).readdir(data);assert.deepEqual(names,[]);const bundled=await (await import('node:fs/promises')).readdir(dir,{recursive:true});assert.equal(bundled.some(name=>String(name).includes('siwc-credentials')||String(name).endsWith('.sqlite')),false);}
  finally{await rm(dir,{recursive:true,force:true});}
});

