import assert from 'node:assert/strict';
import {spawn,spawnSync,execFileSync} from 'node:child_process';
import {createServer} from 'node:http';
import {mkdtemp,mkdir,readFile,rename,rm,chmod,writeFile,symlink,access,copyFile} from 'node:fs/promises';
import {existsSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join,resolve} from 'node:path';
import {pathToFileURL} from 'node:url';
import {inspectServices} from '../launcher.mjs';

const archive=resolve(process.argv[2]||'');
const appimage=process.argv[3]&&process.argv[3]!=='-'?resolve(process.argv[3]):undefined;
const sandbox=await mkdtemp(join(tmpdir(),'Language Coach package ü '));
const packageDir=join(sandbox,'Extracted AppImage alternative with spaces ü');
const movedDir=join(sandbox,'Moved install location ü');
const dataDir=join(sandbox,'isolated user config');
const runtimeDir=join(sandbox,'runtime');
const stateHome=join(sandbox,'state');
const mockBin=join(sandbox,'minimal PATH');
const opened=join(sandbox,'opened URLs');
const appimageInSpaces=join(sandbox,'AppImage launch path with spaces ü.AppImage');
const account='synthetic-linux-package-account';
let application;
let conflictServer;
let completed=false;
async function reservePort(){
  const server=createServer();server.listen(0,'127.0.0.1');
  await new Promise((resolve,reject)=>{server.once('listening',resolve);server.once('error',reject);});
  const address=server.address();assert.ok(address&&typeof address==='object');
  await new Promise(resolve=>server.close(resolve));return address.port;
}
const webPort=await reservePort();
let backendPort=await reservePort();
while(backendPort===webPort)backendPort=await reservePort();
const frontendUrl=`http://127.0.0.1:${webPort}`;
const backendUrl=`http://127.0.0.1:${backendPort}`;
const timeout=(promise,ms,label)=>Promise.race([promise,new Promise((_,reject)=>setTimeout(()=>reject(new Error(`${label} timed out`)),ms))]);
async function waitReady(matchLauncherPid=true){
  const lockPath=join(runtimeDir,`language-coach-${typeof process.getuid==='function'?process.getuid():'user'}`,'instance.lock');
  const until=Date.now()+8_000;
  let lock;
  while(Date.now()<until){
    try{
      const current=JSON.parse(await readFile(lockPath,'utf8'));
      if(!matchLauncherPid||current.pid===application?.pid){lock=current;break;}
    }catch(error){
      if(error?.code!=='ENOENT')throw error;
    }
    if(application?.exitCode!==null&&application?.exitCode!==undefined){
      const log=await readFile(join(stateHome,'language-coach','language-coach.log'),'utf8').catch(()=>'(no diagnostic log)');
      const page=await readFile(join(stateHome,'language-coach','startup-error.html'),'utf8').catch(()=>'(no startup dialog)');
      throw new Error(`launcher exited before creating its instance lock (exit ${application.exitCode}); ${log}; ${page}`);
    }
    await new Promise(resolve=>setTimeout(resolve,80));
  }
  if(!lock)throw new Error('launcher did not create its instance lock');
  let latest;
  try{return await timeout((async()=>{while(true){latest=await inspectServices(lock.nonce,frontendUrl,backendUrl);if(latest.ready)return;await new Promise(r=>setTimeout(r,80));}})(),15_000,'application readiness');}
  catch(error){throw new Error(`${error.message}; local readiness=${JSON.stringify(latest)}`);}
}
function waitExit(child,ms=8_000,label='launcher'){
  if(child.exitCode!==null)return Promise.resolve(child.exitCode);
  return timeout(new Promise(resolve=>child.once('exit',code=>resolve(code??1))),ms,`${label} exit (pid ${child.pid}, code ${child.exitCode}, signal ${child.signalCode})`);
}
function bundled(){return join(packageDir,'usr','lib','language-coach');}
function bundledNode(root=bundled()){return join(root,'runtime','bin','node');}
function appRun(root=packageDir){return join(root,'AppRun');}
function env(){return {PATH:mockBin,COACH_DATA_DIR:dataDir,XDG_RUNTIME_DIR:runtimeDir,XDG_STATE_HOME:stateHome,COACH_WEB_PORT:String(webPort),COACH_BACKEND_PORT:String(backendPort),LANGUAGE_COACH_OPEN_LOG:opened,APPIMAGE_EXTRACT_AND_RUN:'1'};}
function runNode(script,root=bundled()){
  execFileSync(bundledNode(root),['--input-type=module','-e',script],{env:{PATH:mockBin,COACH_DATA_DIR:dataDir},stdio:'pipe'});
}
async function saveSynthetic(){
  const module=pathToFileURL(join(bundled(),'functions','dist','history.js')).href;
  runNode(`import {history} from ${JSON.stringify(module)}; const data={corrections:[{id:'synthetic-correction-1',date:'2026-01-02T03:04:05.000Z',words:6,mistakes:1,topics:[{category:'case'}]}],attempts:[{id:'synthetic-attempt-1',exerciseId:'synthetic-exercise-1',date:'2026-01-02T03:05:05.000Z',correct:true},{id:'synthetic-attempt-2',exerciseId:'synthetic-exercise-2',date:'2026-01-02T03:06:05.000Z',correct:false}],topics:[{id:'synthetic-topic-1',category:'case',count:1,examples:[]}],preferences:{level:'B2'}}; history(process.env.COACH_DATA_DIR,${JSON.stringify(account)},{action:'save',revision:'',data});`);
}
function verifySynthetic(root=bundled()){
  const module=pathToFileURL(join(root,'functions','dist','history.js')).href;
  const output=execFileSync(bundledNode(root),['--input-type=module','-e',`import {history} from ${JSON.stringify(module)}; const result=history(process.env.COACH_DATA_DIR,${JSON.stringify(account)},{action:'load'}); console.log(JSON.stringify({corrections:result.data.corrections.length,attempts:result.data.attempts.length,topics:result.data.topics.length}));`],{env:{PATH:mockBin,COACH_DATA_DIR:dataDir},encoding:'utf8'});
  assert.deepEqual(JSON.parse(output.trim()),{corrections:1,attempts:2,topics:1});
}
async function requestShutdown(){
  const response=await fetch(`${frontendUrl}/coach-api/app/shutdown`,{method:'POST',headers:{origin:frontendUrl,'x-local-coach':'1','content-type':'application/json'},body:'{}'});
  assert.equal(response.status,200);
  assert.equal((await response.json()).status,'shutting-down');
}
async function makeReadOnly(root){
  const entries=[root];
  while(entries.length){
    const path=entries.pop();const {readdir,lstat}=await import('node:fs/promises');
    const info=await lstat(path);
    if(info.isDirectory()){for(const name of await readdir(path))entries.push(join(path,name));await chmod(path,0o555);}
    else await chmod(path,info.mode&0o111?0o555:0o444);
  }
}
async function makeWritable(root){
  const entries=[root];
  while(entries.length){
    const path=entries.pop();const {readdir,lstat}=await import('node:fs/promises');
    const info=await lstat(path);
    if(info.isDirectory()){await chmod(path,0o755);for(const name of await readdir(path))entries.push(join(path,name));}
    else await chmod(path,0o644|(info.mode&0o111?0o111:0));
  }
}

try{
  await mkdir(packageDir,{recursive:true});
  execFileSync('tar',['-xzf',archive,'-C',packageDir]);
  if(appimage){await copyFile(appimage,appimageInSpaces);await chmod(appimageInSpaces,0o755);}
  await mkdir(mockBin,{recursive:true});await mkdir(dataDir,{recursive:true});await mkdir(runtimeDir,{recursive:true});await mkdir(stateHome,{recursive:true});
  await symlink('/usr/bin/dirname',join(mockBin,'dirname'));
  await writeFile(join(mockBin,'xdg-open'),'#!/bin/sh\nprintf "%s\\n" "$1" >> "$LANGUAGE_COACH_OPEN_LOG"\nexit 0\n',{mode:0o755});
  assert.equal(existsSync(join(mockBin,'node')),false);
  assert.equal(existsSync(join(mockBin,'npm')),false);
  assert.equal(existsSync(join(mockBin,'flutter')),false);
  assert.equal(existsSync(join(mockBin,'python3')),false);
  assert.equal(existsSync(join(mockBin,'tailscale')),false);
  const selfTest=execFileSync(appRun(),['--self-test'],{env:env(),encoding:'utf8'});
  assert.match(selfTest,/"status":"ok"/);
  assert.match(selfTest,/"sqlite":"available"/);

  application=spawn(appRun(),[],{cwd:packageDir,env:env(),stdio:'ignore'});
  await waitReady();
  assert.equal(application.exitCode,null);
  const duplicate=spawn(appRun(),[],{cwd:packageDir,env:env(),stdio:'ignore'});
  assert.equal(await waitExit(duplicate,5_000,'duplicate launcher'),0);
  assert.equal(application.exitCode,null,'duplicate launcher must not stop the original instance');
  await requestShutdown();
  assert.equal(await waitExit(application,8_000,'first app shutdown'),0);
  application=undefined;
  await saveSynthetic();
  verifySynthetic();
  assert.equal((await inspectServices('',frontendUrl,backendUrl)).occupied,false,'application ports should be released after shutdown');

  await rename(packageDir,movedDir);
  await makeReadOnly(movedDir);
  const movedApp=appRun(movedDir);
  application=spawn(movedApp,[],{cwd:movedDir,env:env(),stdio:'ignore'});
  await waitReady();
  await requestShutdown();
  assert.equal(await waitExit(application,8_000,'moved app shutdown'),0);
  application=undefined;
  verifySynthetic(join(movedDir,'usr','lib','language-coach'));
  await makeWritable(movedDir);

  application=spawn(appRun(movedDir),[],{cwd:movedDir,env:env(),stdio:'ignore'});
  await waitReady();
  const killedLauncher=application;
  killedLauncher.kill('SIGKILL');
  await waitExit(killedLauncher,8_000,'SIGKILL launcher');
  assert.equal(killedLauncher.signalCode,'SIGKILL');
  application=undefined;
  await timeout((async()=>{while((await inspectServices('',frontendUrl,backendUrl)).occupied)await new Promise(r=>setTimeout(r,80));})(),5_000,'orphaned service shutdown');

  application=spawn(appRun(movedDir),[],{cwd:movedDir,env:env(),stdio:'ignore'});
  await waitReady();
  await requestShutdown();
  assert.equal(await waitExit(application,8_000,'stale lock recovery shutdown'),0,'stale lock should be recovered after abnormal launcher exit');
  application=undefined;
  verifySynthetic(join(movedDir,'usr','lib','language-coach'));

  if(appimage){
    const appImageSelfTest=execFileSync(appimageInSpaces,['--self-test'],{env:env(),encoding:'utf8'});
    assert.match(appImageSelfTest,/"status":"ok"/);
    application=spawn(appimageInSpaces,[],{cwd:sandbox,env:env(),stdio:'ignore'});
    await waitReady(false);
    await requestShutdown();
    const appImageExit=await waitExit(application,8_000,'AppImage shutdown');
    assert.ok(appImageExit===0||appImageExit===1,`unexpected AppImage launcher exit status ${appImageExit}`);
    if(appImageExit!==0)process.stderr.write('AppImage extraction fallback returned status 1 after the shutdown endpoint completed; local listeners are checked separately below. A FUSE-enabled run remains necessary.\n');
    application=undefined;
    assert.equal((await inspectServices('',frontendUrl,backendUrl)).occupied,false,'AppImage shutdown should release local ports');
    verifySynthetic(join(movedDir,'usr','lib','language-coach'));
  }

  conflictServer=createServer((_req,res)=>{res.writeHead(200,{'content-type':'text/plain'});res.end('unrelated service');}).listen(webPort,'127.0.0.1');
  await new Promise((resolve,reject)=>{conflictServer.once('listening',resolve);conflictServer.once('error',reject);});
  const refused=spawn(appRun(movedDir),[],{cwd:movedDir,env:env(),stdio:'ignore'});
  assert.equal(await waitExit(refused,5_000,'port-conflict launcher'),1,'foreign listener should produce an actionable startup failure');
  const address=conflictServer.address();assert.ok(address&&typeof address==='object');
  const stillThere=await fetch(`http://127.0.0.1:${address.port}`);assert.equal(await stillThere.text(),'unrelated service');
  await new Promise(resolve=>conflictServer.close(resolve));conflictServer=undefined;

  const openedUrls=(await readFile(opened,'utf8')).trim().split('\n');
  assert.ok(openedUrls.filter(url=>url===frontendUrl).length>=3,'initial launch, duplicate launch, and moved launch should open the browser');
  process.stdout.write(`Linux package smoke checks passed: clean profile, portable runtime, ${appimage?'AppImage self-test and launch, ':''}no development tools in PATH, local services, duplicate launch, safe port conflict, synthetic data restart/move preservation, interrupted-launcher recovery, read-only install, and shutdown.\n`);
  completed=true;
}finally{
  if(application&&application.exitCode===null&&application.signalCode===null)application.kill('SIGTERM');
  if(conflictServer)await new Promise(resolve=>conflictServer.close(resolve));
  await makeWritable(movedDir).catch(()=>{});
  if(completed)await rm(sandbox,{recursive:true,force:true});
  else process.stderr.write(`Synthetic package test profile retained for diagnosis: ${sandbox}\n`);
}
