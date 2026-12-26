import {spawn,spawnSync} from 'node:child_process';
import {constants} from 'node:fs';
import {access,mkdir,open,readFile,stat,lstat,link,unlink,rename,appendFile,chmod} from 'node:fs/promises';
import {homedir} from 'node:os';
import {join,dirname,resolve} from 'node:path';
import {pathToFileURL} from 'node:url';
import {randomBytes} from 'node:crypto';

const VERSION='0.1.0-beta.1';
const FRONTEND='http://127.0.0.1:5173';
const BACKEND='http://127.0.0.1:1455';
const READY_TIMEOUT=20_000;
const POLL_INTERVAL=120;
function serviceUrls(env){
  const web=Number(env.COACH_WEB_PORT??5173);
  const backend=Number(env.COACH_BACKEND_PORT??1455);
  if(!Number.isInteger(web)||web<1024||web>65535||!Number.isInteger(backend)||backend<1024||backend>65535){
    throw new LaunchError('configuration','A local service port is invalid. Use a port between 1024 and 65535.');
  }
  return {frontend:`http://127.0.0.1:${web}`,backend:`http://127.0.0.1:${backend}`};
}

export class LaunchError extends Error {
  constructor(category,message){super(message);this.name='LaunchError';this.category=category;}
}

function delay(ms){return new Promise(resolve=>setTimeout(resolve,ms));}
function alive(pid){try{process.kill(pid,0);return true;}catch(error){return error?.code==='EPERM';}}

async function probe(url,headers={}){
  try{
    const response=await fetch(url,{headers,signal:AbortSignal.timeout(700),cache:'no-store'});
    let text='';try{text=await response.text();}catch{}
    let body;try{body=JSON.parse(text);}catch{return {reachable:true,coach:false,status:response.status,body:text.slice(0,120)};}
    return {reachable:true,coach:response.status===200&&body?.application==='language-coach'&&body?.status==='ready',status:response.status,body:response.status===200?undefined:text.slice(0,120)};
  }catch{return {reachable:false,coach:false};}
}

export async function inspectServices(instanceSecret='',frontendUrl=FRONTEND,backendUrl=BACKEND){
  const frontendHeaders=instanceSecret?{'x-language-coach-instance':instanceSecret}:{};
  const backendHeaders={origin:frontendUrl,'x-local-coach':'1',...(instanceSecret?{'x-language-coach-instance':instanceSecret}:{})};
  const [frontend,backend]=await Promise.all([
    probe(`${frontendUrl}/__language_coach_health`,frontendHeaders),
    probe(`${backendUrl}/health`,backendHeaders),
  ]);
  return {frontend,backend,ready:frontend.coach&&backend.coach,occupied:frontend.reachable||backend.reachable};
}

async function waitForHealth(check,timeoutMs,pid){
  const until=Date.now()+timeoutMs;
  do{
    if(await check())return true;
    if(pid&&!alive(pid))return false;
    if(Date.now()>=until)break;
    await delay(POLL_INTERVAL);
  }while(true);
  return false;
}

async function safelyRemoveStaleLock(lockPath,oldStat){
  try{
    const current=await lstat(lockPath);
    if(current.dev===oldStat.dev&&current.ino===oldStat.ino)await unlink(lockPath);
  }catch(error){if(error?.code!=='ENOENT')throw error;}
}

export async function acquireSingleInstance(lockPath,appRoot,{checkHealth=async()=>false,isAlive=alive,waitMs=READY_TIMEOUT}={}){
  await mkdir(dirname(lockPath),{recursive:true,mode:0o700});
  await chmod(dirname(lockPath),0o700);
  const nonce=randomBytes(16).toString('hex');
  const record=JSON.stringify({pid:process.pid,nonce,version:VERSION,root:resolve(appRoot)});
  const temp=`${lockPath}.${process.pid}.${nonce}.tmp`;
  const handle=await open(temp,'wx',0o600);
  try{await handle.writeFile(record);await handle.sync();}finally{await handle.close();}
  for(let turn=0;turn<3;turn++){
    try{
      await link(temp,lockPath);
      await unlink(temp);
      return {kind:'owner',lockPath,nonce};
    }catch(error){
      if(error?.code!=='EEXIST'){
        await unlink(temp).catch(()=>{});
        throw new LaunchError('lock','Could not create the private single-instance lock. Check the runtime directory permissions.');
      }
    }
    let oldStat,owner;
    try{oldStat=await lstat(lockPath);owner=JSON.parse(await readFile(lockPath,'utf8'));}catch(error){
      if(error?.code==='ENOENT')continue;
    }
    if(owner&&Number.isSafeInteger(owner.pid)&&await isAlive(owner.pid)){
      const verified=await waitForHealth(()=>checkHealth(owner.nonce),waitMs,owner.pid);
      await unlink(temp).catch(()=>{});
      if(verified)return {kind:'existing'};
      throw new LaunchError('instance-unverified','A Language Coach process is already starting, but its local services could not be verified. Wait briefly, then retry.');
    }
    if(!oldStat){await unlink(temp).catch(()=>{});throw new LaunchError('lock','The Language Coach instance lock could not be read safely. Check the local log and retry.');}
    await safelyRemoveStaleLock(lockPath,oldStat);
  }
  await unlink(temp).catch(()=>{});
  throw new LaunchError('lock','Could not acquire the Language Coach instance lock. Close any running instance and retry.');
}

export async function releaseSingleInstance(lock){
  if(!lock||lock.kind!=='owner')return;
  try{
    const current=JSON.parse(await readFile(lock.lockPath,'utf8'));
    if(current.nonce===lock.nonce&&current.pid===process.pid)await unlink(lock.lockPath);
  }catch(error){if(error?.code!=='ENOENT')throw error;}
}

function dataDirectory(env){
  return env.COACH_DATA_DIR||join(homedir(),'.config','my-language-coach');
}
function runtimeDirectory(env){
  const uid=typeof process.getuid==='function'?process.getuid():'user';
  if(env.XDG_RUNTIME_DIR)return join(env.XDG_RUNTIME_DIR,`language-coach-${uid}`);
  return join(homedir(),'.cache','language-coach','run');
}
function stateDirectory(env){
  return join(env.XDG_STATE_HOME||join(homedir(),'.local','state'),'language-coach');
}

async function ensureWritableDirectory(path,category){
  try{
    await mkdir(path,{recursive:true,mode:0o700});
    const probe=join(path,`.write-check-${process.pid}-${randomBytes(5).toString('hex')}`);
    const handle=await open(probe,'wx',0o600);await handle.close();await unlink(probe);
  }catch{
    throw new LaunchError(category,'Language Coach cannot write to its private configuration directory. Check your account permissions and available disk space.');
  }
}

async function rotateLog(path){
  try{
    const info=await stat(path);
    if(info.size<512*1024)return;
    await unlink(`${path}.3`).catch(()=>{});
    await rename(`${path}.2`,`${path}.3`).catch(()=>{});
    await rename(`${path}.1`,`${path}.2`).catch(()=>{});
    await rename(path,`${path}.1`).catch(()=>{});
  }catch(error){if(error?.code!=='ENOENT')throw error;}
}
async function logEvent(path,message){
  await appendFile(path,`${new Date().toISOString()} ${message}\n`,{mode:0o600});
}

function spawnDetached(command,args){
  return new Promise((resolve,reject)=>{
    let child;
    try{child=spawn(command,args,{detached:true,stdio:'ignore'});}catch(error){reject(error);return;}
    let timer;
    child.once('error',reject);
    child.once('exit',code=>{
      clearTimeout(timer);
      if(code===0)resolve();else reject(new Error(`${command} exited unsuccessfully`));
    });
    child.once('spawn',()=>{timer=setTimeout(()=>{child.unref();resolve();},1500);});
  });
}

async function displayError(message,stateDir){
  for(const [command,args] of [
    ['zenity',['--error','--title=Language Coach','--text',message]],
    ['kdialog',['--error',message,'Language Coach']],
  ]){
    const result=spawnSync(command,args,{stdio:'ignore',timeout:5000});
    if(!result.error&&result.status===0)return;
  }
  try{
    await mkdir(stateDir,{recursive:true,mode:0o700});
    const safe=message.replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;');
    const page=join(stateDir,'startup-error.html');
    const handle=await open(page,'w',0o600);
    try{await handle.writeFile(`<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>Language Coach</title><style>body{font:18px/1.5 system-ui;max-width:42rem;margin:10vh auto;padding:1.5rem;color:#153b36}h1{color:#0b6d64}</style><h1>Language Coach could not start</h1><p>${safe}</p><p>After fixing the issue, launch Language Coach again.</p>`);}finally{await handle.close();}
    await spawnDetached('xdg-open',[new URL(`file://${page}`).href]);
  }catch{process.stderr.write(`Language Coach: ${message}\n`);}
}

async function waitUntilReady(child,timeoutMs,instanceSecret,frontendUrl,backendUrl){
  const childExited=new Promise(resolve=>child.once('exit',code=>resolve(code??1)));
  const until=Date.now()+timeoutMs;
  while(Date.now()<until){
    const status=await inspectServices(instanceSecret,frontendUrl,backendUrl);
    if(status.ready)return true;
    if(child.exitCode!==null||child.signalCode!==null){
      if(status.occupied)throw new LaunchError('port',`A required local port is answering as another application. Language Coach left it running. Close that application or free ports ${new URL(backendUrl).port} and ${new URL(frontendUrl).port}, then retry.`);
      throw new LaunchError('startup','Language Coach stopped before its local services became ready. Check the local application log and retry.');
    }
    await Promise.race([delay(POLL_INTERVAL),childExited]);
  }
  const status=await inspectServices(instanceSecret,frontendUrl,backendUrl);
  if(status.occupied)throw new LaunchError('port',`A required local port is answering as another application. Language Coach left it running. Close that application or free ports ${new URL(backendUrl).port} and ${new URL(frontendUrl).port}, then retry.`);
  throw new LaunchError('timeout','Language Coach did not become ready in time. Check the local application log and retry.');
}

async function main(resources){
  const root=resolve(resources||'');
  const node=join(root,'runtime','bin','node');
  const server=join(root,'functions','dist','server.js');
  const index=join(root,'build','web','index.html');
  const coach=join(root,'build','web','coach.js');
  if(process.platform!=='linux'||process.arch!=='x64')throw new LaunchError('architecture','This Language Coach package is for 64-bit x86 Linux.');
  const urls=serviceUrls(process.env);
  for(const file of [node,server,index,coach]){
    try{await access(file,constants.R_OK);}catch{throw new LaunchError('resource','A required Language Coach file is missing. Re-download or re-extract the package.');}
  }
  if(root.includes('\0'))throw new LaunchError('resource','The application resource path is invalid.');
  const dataDir=dataDirectory(process.env);
  await ensureWritableDirectory(dataDir,'configuration');
  const stateDir=stateDirectory(process.env);await mkdir(stateDir,{recursive:true,mode:0o700});
  const logPath=join(stateDir,'language-coach.log');await rotateLog(logPath);
  const lockPath=join(runtimeDirectory(process.env),'instance.lock');
  let lock,child;
  try{
    lock=await acquireSingleInstance(lockPath,root,{checkHealth:async secret=> (await inspectServices(secret,urls.frontend,urls.backend)).ready});
    if(lock.kind==='existing'){
      await spawnDetached('xdg-open',[urls.frontend]);
      return 0;
    }
    const before=await inspectServices(lock.nonce,urls.frontend,urls.backend);
    if(before.ready){await releaseSingleInstance(lock);lock=undefined;await spawnDetached('xdg-open',[urls.frontend]);return 0;}
    if(before.occupied)throw new LaunchError('port',`A required local port is already in use by another application. Language Coach did not stop it. Close that application or free ports ${new URL(urls.backend).port} and ${new URL(urls.frontend).port}, then retry.`);
    const env={...process.env,COACH_BACKEND_PORT:String(Number(process.env.COACH_BACKEND_PORT??1455)),COACH_WEB_PORT:String(Number(process.env.COACH_WEB_PORT??5173)),COACH_ALLOWED_ORIGINS:urls.frontend,COACH_DESKTOP_MODE:'1',COACH_INSTANCE_SECRET:lock.nonce};
    child=spawn(node,[server,'--desktop'],{cwd:root,env,stdio:['ignore','ignore','ignore','ipc']});
    child.on('error',()=>{});
    try{await waitUntilReady(child,READY_TIMEOUT,lock.nonce,urls.frontend,urls.backend);}catch(error){if(child.exitCode===null&&child.signalCode===null)child.kill('SIGTERM');throw error;}
    await logEvent(logPath,`started version=${VERSION}`);
    try{await spawnDetached('xdg-open',[urls.frontend]);}
    catch{
      await logEvent(logPath,'browser_launch_failed');
      await displayError(`Language Coach is running, but the default browser could not be opened. Open ${urls.frontend} in your browser.`,stateDir);
    }
    await new Promise(resolve=>{
      const stop=()=>{if(child&&child.exitCode===null&&child.signalCode===null)child.kill('SIGTERM');};
      process.once('SIGINT',stop);process.once('SIGTERM',stop);
      child.once('exit',()=>{process.removeListener('SIGINT',stop);process.removeListener('SIGTERM',stop);resolve();});
    });
    await logEvent(logPath,'stopped');
    return child.exitCode||0;
  }finally{
    if(child&&child.exitCode===null&&child.signalCode===null){child.kill('SIGTERM');await new Promise(resolve=>child.once('exit',resolve));}
    await releaseSingleInstance(lock).catch(()=>{});
  }
}

export async function selfTest(resources){
  const root=resolve(resources||'');
  if(process.platform!=='linux'||process.arch!=='x64')throw new LaunchError('architecture','Package is not Linux x86_64.');
  if(!process.versions.node.startsWith('22.'))throw new LaunchError('runtime','Bundled Node.js 22 runtime is missing or incompatible.');
  for(const file of [join(root,'runtime','bin','node'),join(root,'functions','dist','server.js'),join(root,'build','web','index.html'),join(root,'build','web','coach.js')]){
    await access(file,constants.R_OK);
  }
  await import('node:sqlite');
  return {status:'ok',node:process.versions.node,architecture:process.arch,sqlite:'available'};
}

if(process.argv[1]&&import.meta.url===pathToFileURL(resolve(process.argv[1])).href){
  const resources=process.argv[2];
  const stateDir=stateDirectory(process.env);
  const action=process.argv.includes('--self-test')
    ? selfTest(resources).then(result=>{process.stdout.write(`${JSON.stringify(result)}\n`);return 0;})
    : main(resources);
  action.then(code=>{process.exitCode=code;}).catch(async error=>{
    const message=error instanceof LaunchError?error.message:'A required Language Coach resource or local service failed. Check the installation and retry.';
    try{await logEvent(join(stateDir,'language-coach.log'),`startup_error category=${error?.category||'internal'}`);}catch{}
    await displayError(message,stateDir);
    process.exitCode=1;
  });
}
