import {createHash} from 'node:crypto';
import {chmod,mkdir,readFile,rename,writeFile,unlink} from 'node:fs/promises';
import {dirname} from 'node:path';

const [url,destination,expected,mode='0644']=process.argv.slice(2);
if(!url||!destination||!/^[a-f0-9]{64}$/.test(expected||''))throw new Error('Usage: download-verified.mjs HTTPS_URL DESTINATION SHA256 [MODE]');
const parsed=new URL(url);
if(parsed.protocol!=='https:')throw new Error('Downloads must use HTTPS.');
await mkdir(dirname(destination),{recursive:true});
const temporary=`${destination}.${process.pid}.part`;
try{
  let useCached=false;
  try{
    const cached=await readFile(destination);
    const cachedHash=createHash('sha256').update(cached).digest('hex');
    if(cachedHash===expected){await chmod(destination,Number.parseInt(mode,8));process.stdout.write(`Reused verified ${destination} (${cached.length} bytes).\n`);useCached=true;}
    else await unlink(destination);
  }catch(error){if(error?.code!=='ENOENT')throw error;}
  if(!useCached){
    const response=await fetch(url,{redirect:'follow',signal:AbortSignal.timeout(180_000)});
    if(!response.ok||new URL(response.url).protocol!=='https:')throw new Error(`Download failed with HTTP ${response.status}.`);
    const bytes=Buffer.from(await response.arrayBuffer());
    const actual=createHash('sha256').update(bytes).digest('hex');
    if(actual!==expected)throw new Error('SHA-256 verification failed. The downloaded file was rejected.');
    await writeFile(temporary,bytes,{mode:Number.parseInt(mode,8),flag:'wx'});
    await rename(temporary,destination);
    await chmod(destination,Number.parseInt(mode,8));
    process.stdout.write(`Verified ${destination} (${bytes.length} bytes, SHA-256 ${actual}).\n`);
  }
}catch(error){
  await unlink(temporary).catch(()=>{});
  throw error;
}
