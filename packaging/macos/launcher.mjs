import {spawn,spawnSync} from 'node:child_process';
import {constants} from 'node:fs';
import {access,mkdir,open,readFile,stat,lstat,link,unlink,rename,appendFile,chmod} from 'node:fs/promises';
import {homedir} from 'node:os';
import {join,dirname,resolve} from 'node:path';
import {pathToFileURL} from 'node:url';
import {randomBytes} from 'node:crypto';

export const VERSION='0.1.0-beta.1';
export const FRONTEND='http://127.0.0.1:5173';
export const BACKEND='http://127.0.0.1:1455';
const READY_TIMEOUT=20_000;
const POLL_INTERVAL=120;

export class LaunchError extends Error {
  constructor(category,message){super(message);this.name='LaunchError';this.category=category;}
}
function delay(ms){return new Promise(resolve=>setTimeout(resolve,ms));}
function alive(pid){try{process.kill(pid,0);return true;}catch(error){return error?.code==='EPERM';}}

async function probe(url,headers={}){
  try{
    const response=await fetch(url,{headers,signal:AbortSignal.timeout(700),cache:'no-store'});
    let text='';try{text=await response.text();}catch{}
    let body;try{body=JSON.parse(text);}catch{return {reachable:true,coach:false,status:response.status};}
    return {reachable:true,coach:response.status===200&&body?.application==='language-coach'&&body?.status==='ready',status:response.status};
  }catch{return {reachable:false,coach:false};}
}
export async function inspectServices(instanceSecret='',frontendUrl=FRONTEND,backendUrl=BACKEND){
  const [frontend,backend]=await Promise.all([
    probe(`${frontendUrl}/__language_coach_health`,instanceSecret?{'x-language-coach-instance':instanceSecret}:{}),
    probe(`${backendUrl}/health`,{origin:frontendUrl,'x-local-coach':'1',...(instanceSecret?{'x-language-coach-instance':instanceSecret}:{})}),
  ]);
  return {frontend,backend,ready:frontend.coach&&backend.coach,occupied:frontend.reachable||backend.reachable};
}
async function waitForHealth(check,timeoutMs,pid){
  const until=Date.now()+timeoutMs;
  do{if(await check())return true;if(pid&&!alive(pid))return false;if(Date.now()>=until)break;await delay(POLL_INTERVAL);}while(true);
  return false;
}
async function safelyRemoveStaleLock(lockPath,oldStat){
  try{const current=await lstat(lockPath);if(current.dev===oldStat.dev&&current.ino===oldStat.ino)await unlink(lockPath);}
  catch(error){if(error?.code!=='ENOENT')throw error;}
}
export async function acquireSingleInstance(lockPath,appRoot,{checkHealth=async()=>false,isAlive=alive,waitMs=READY_TIMEOUT}={}){
  await mkdir(dirname(lockPath),{recursive:true,mode:0o700});await chmod(dirname(lockPath),0o700);
  const nonce=randomBytes(16).toString('hex');
  const temp=`${lockPath}.${process.pid}.${nonce}.tmp`;
  const handle=await open(temp,'wx',0o600);
  try{await handle.writeFile(JSON.stringify({pid:process.pid,nonce,version:VERSION,root:resolve(appRoot)}));await handle.sync();}finally{await handle.close();}
  for(let turn=0;turn<3;turn++){
    try{await link(temp,lockPath);await unlink(temp);return {kind:'owner',lockPath,nonce};}
    catch(error){if(error?.code!=='EEXIST'){await unlink(temp).catch(()=>{});throw new LaunchError('lock','Could not create the private application lock. Check macOS account permissions.');}}
    let oldStat,owner;
    try{oldStat=await lstat(lockPath);owner=JSON.parse(await readFile(lockPath,'utf8'));}catch(error){if(error?.code==='ENOENT')continue;}
    if(owner&&Number.isSafeInteger(owner.pid)&&await isAlive(owner.pid)){
      const verified=await waitForHealth(()=>checkHealth(owner.nonce),waitMs,owner.pid);await unlink(temp).catch(()=>{});
      if(verified)return {kind:'existing'};
      throw new LaunchError('instance-unverified','Language Coach is already starting, but its local services could not be verified. Wait briefly, then try again.');
    }
    if(!oldStat){await unlink(temp).catch(()=>{});throw new LaunchError('lock','The Language Coach lock could not be read safely. Check the local log and try again.');}
    await safelyRemoveStaleLock(lockPath,oldStat);
  }
  await unlink(temp).catch(()=>{});throw new LaunchError('lock','Could not acquire the Language Coach application lock. Try launching again.');
}
export async function releaseSingleInstance(lock){
  if(!lock||lock.kind!=='owner')return;
  try{const current=JSON.parse(await readFile(lock.lockPath,'utf8'));if(current.nonce===lock.nonce&&current.pid===process.pid)await unlink(lock.lockPath);}
  catch(error){if(error?.code!=='ENOENT')throw error;}
}

export function appDataDirectory(home=homedir()) {return join(home,'Library','Application Support','Language Coach');}
export function appRuntimeDirectory(home=homedir()) {return join(home,'Library','Caches','Language Coach','Runtime');}
export function appLogDirectory(home=homedir()) {return join(home,'Library','Logs','Language Coach');}
async function ensureWritableDirectory(path,category){
  try{await mkdir(path,{recursive:true,mode:0o700});await chmod(path,0o700);const probe=join(path,`.write-check-${process.pid}-${randomBytes(5).toString('hex')}`);const handle=await open(probe,'wx',0o600);await handle.close();await unlink(probe);}
  catch{throw new LaunchError(category,'Language Coach cannot write to its private data folder. Check free disk space and your macOS account permissions.');}
}
async function rotateLog(path){
  try{if((await stat(path)).size<512*1024)return;await unlink(`${path}.3`).catch(()=>{});await rename(`${path}.2`,`${path}.3`).catch(()=>{});await rename(`${path}.1`,`${path}.2`).catch(()=>{});await rename(path,`${path}.1`).catch(()=>{});}
  catch(error){if(error?.code!=='ENOENT')throw error;}
}
async function logEvent(path,message){await appendFile(path,`${new Date().toISOString()} ${message}\n`,{mode:0o600});}
function openApplication(url){return new Promise((resolve,reject)=>{
  let child;try{child=spawn('/usr/bin/open',[url],{detached:true,stdio:'ignore'});}catch(error){reject(error);return;}
  child.once('error',reject);child.once('spawn',()=>{child.unref();resolve();});child.once('exit',code=>{if(code!==0)reject(new Error('Browser launch failed'));});
});}
function showError(message){
  const script=`display alert "Language Coach" message ${JSON.stringify(message)} as critical`;
  const result=spawnSync('/usr/bin/osascript',['-e',script],{stdio:'ignore',timeout:8000});
  if(result.error||result.status!==0)process.stderr.write(`Language Coach: ${message}\n`);
}
export async function validateResources(root,platform=process.platform,arch=process.arch){
  if(platform!=='darwin'||arch!=='arm64')throw new LaunchError('architecture','This beta is for Apple Silicon Macs (M1 or later).');
  const required=[join(root,'runtime','bin','node'),join(root,'functions','dist','server.js'),join(root,'build','web','index.html'),join(root,'build','web','coach.js')];
  for(const file of required){try{await access(file,constants.R_OK);}catch{throw new LaunchError(file.includes('node')?'runtime':'resource','A required Language Coach application file is missing. Reinstall from a fresh download.');}}
  return required;
}
async function waitUntilReady(child,secret,urls){
  const until=Date.now()+READY_TIMEOUT;
  while(Date.now()<until){const status=await inspectServices(secret,urls.frontend,urls.backend);if(status.ready)return;
    if(child.exitCode!==null||child.signalCode!==null){if(status.occupied)throw new LaunchError('port','A required local port is being used by another application. Language Coach left it running. Close that app or restart your Mac, then retry.');throw new LaunchError('startup','Language Coach stopped before startup finished. Check its local application log and retry.');}
    await delay(POLL_INTERVAL);
  }
  const status=await inspectServices(secret,urls.frontend,urls.backend);
  if(status.occupied)throw new LaunchError('port','A required local port is being used by another application. Language Coach left it running. Close that app or restart your Mac, then retry.');
  throw new LaunchError('timeout','Language Coach did not become ready in time. Check the local application log and retry.');
}
export async function selfTest(root,platform=process.platform,arch=process.arch,nodeVersion=process.versions.node){
  await validateResources(root,platform,arch);
  if(!nodeVersion.startsWith('22.'))throw new LaunchError('runtime','The bundled Node.js 22 runtime is missing or incompatible.');
  return {status:'ok',node:nodeVersion,architecture:arch,sqlite:'node:sqlite'};
}
async function main(root){
  root=resolve(root||'');await validateResources(root);
  const node=join(root,'runtime','bin','node'),server=join(root,'functions','dist','server.js');
  const dataDir=appDataDirectory(),runtimeDir=appRuntimeDirectory(),logDir=appLogDirectory();
  await ensureWritableDirectory(dataDir,'configuration');await ensureWritableDirectory(runtimeDir,'configuration');await ensureWritableDirectory(logDir,'configuration');
  const logPath=join(logDir,'language-coach.log');await rotateLog(logPath);
  const lockPath=join(runtimeDir,'instance.lock');let lock,child;
  const urls={frontend:FRONTEND,backend:BACKEND};
  try{
    lock=await acquireSingleInstance(lockPath,root,{checkHealth:async secret=>(await inspectServices(secret)).ready});
    if(lock.kind==='existing'){await openApplication(FRONTEND);return 0;}
    const before=await inspectServices(lock.nonce);
    if(before.ready){await releaseSingleInstance(lock);lock=undefined;await openApplication(FRONTEND);return 0;}
    if(before.occupied)throw new LaunchError('port','Port 1455 or 5173 is occupied by a service that is not Language Coach. It was left running. Close that application or restart your Mac, then retry.');
    const env={...process.env,HOME:homedir(),COACH_DATA_DIR:dataDir,COACH_BACKEND_PORT:'1455',COACH_WEB_PORT:'5173',COACH_ALLOWED_ORIGINS:FRONTEND,COACH_DESKTOP_MODE:'1',COACH_INSTANCE_SECRET:lock.nonce};
    child=spawn(node,[server,'--desktop'],{cwd:root,env,stdio:['ignore','ignore','ignore','ipc']});child.on('error',()=>{});
    try{await waitUntilReady(child,lock.nonce,urls);}catch(error){if(child.exitCode===null&&child.signalCode===null)child.kill('SIGTERM');throw error;}
    await logEvent(logPath,`started version=${VERSION}`);
    try{await openApplication(FRONTEND);}catch{await logEvent(logPath,'browser_launch_failed');showError(`Language Coach is running. Open ${FRONTEND} in your browser.`);}
    await new Promise(resolve=>{
      const stop=()=>{if(child&&child.exitCode===null&&child.signalCode===null)child.kill('SIGTERM');};
      process.once('SIGINT',stop);process.once('SIGTERM',stop);
      child.once('exit',()=>{process.removeListener('SIGINT',stop);process.removeListener('SIGTERM',stop);resolve();});
    });
    await logEvent(logPath,'stopped');return child.exitCode||0;
  }finally{
    if(child&&child.exitCode===null&&child.signalCode===null){child.kill('SIGTERM');await new Promise(resolve=>child.once('exit',resolve));}
    await releaseSingleInstance(lock).catch(()=>{});
  }
}
if(process.argv[1]&&import.meta.url===pathToFileURL(resolve(process.argv[1])).href){
  const root=process.argv[2];
  const action=process.argv.includes('--self-test')?selfTest(root).then(result=>{process.stdout.write(`${JSON.stringify(result)}\n`);return 0;}):main(root);
  action.then(code=>{process.exitCode=code;}).catch(error=>{showError(error instanceof LaunchError?error.message:'A required local Language Coach component failed. Check the installation and try again.');process.exitCode=1;});
}
