import {createHash,randomBytes,randomInt,randomUUID} from 'node:crypto';
import type {IncomingMessage,ServerResponse} from 'node:http';
import {readFile,realpath} from 'node:fs/promises';
import {extname,resolve,sep} from 'node:path';

type Session={id:string;name:string;expires:number;account:string};
const digest=(token:string)=>createHash('sha256').update(token).digest('hex');
const cookieName='__Host-coach';
const life=12*3600;
const cookie=(token:string)=>cookieName+'='+token+'; Path=/; Secure; HttpOnly; SameSite=Strict; Max-Age='+(token?life:0);
export class Sessions {
  private challenge?:{account:string;code:string;until:number;attempts:number};
  private devices=new Map<string,Session>();
  reset(){this.challenge=undefined;this.devices.clear();}
  issue(account:string){
    const code=randomInt(100_000_000).toString().padStart(8,'0');
    this.challenge={account,code,until:Date.now()+120000,attempts:5};
    return {code};
  }
  pair(account:string,code:string,name:string){
    const c=this.challenge;
    if(!c || c.account!==account || Date.now()>=c.until || c.attempts<=0) return;
    c.attempts--;
    if(c.code!==code) return;
    this.challenge=undefined;
    const token=randomBytes(32).toString('hex');
    this.devices.set(digest(token),{account,id:randomUUID(),name:name.trim().slice(0,40)||'Browser',expires:Date.now()+life*1000});
    return token;
  }
  lookup(account:string,header=''){
    const token=header.split(';').map(v=>v.trim()).find(v=>v.startsWith(cookieName+'='))?.slice(cookieName.length+1);
    const device=token && this.devices.get(digest(token));
    return device && device.account===account && device.expires>Date.now()?device:undefined;
  }
  list(account:string){
    const devices=[];
    for(const [key,d] of this.devices){
      if(d.expires<=Date.now()) this.devices.delete(key);
      else if(account===d.account) devices.push({id:d.id,name:d.name,expires:d.expires});
    }
    return {devices};
  }
  revoke(account:string,id:string){
    for(const [key,d] of this.devices) if(account===d.account && id===d.id) this.devices.delete(key);
  }
}
export const sessions=new Sessions();
export const localWebPort=Number(process.env.COACH_WEB_PORT??5173);
export const localOrigin=`http://127.0.0.1:${localWebPort}`;
const allowed=new Set(['GET /auth/status','POST /correction/stream','POST /history',
  'POST /api/practice/generate','POST /api/practice/evaluate','POST /api/practice/similar']);
const types:Record<string,string>={'.html':'text/html','.js':'text/javascript','.wasm':'application/wasm','.css':'text/css','.json':'application/json','.png':'image/png','.svg':'image/svg+xml','.ico':'image/x-icon','.ttf':'font/ttf','.otf':'font/otf','.woff2':'font/woff2'};
const rootPage=`<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Connect to German Learning Coach</title>
<style>body{background:#f2faf8;color:#16322e;font:17px/1.5 system-ui;margin:10vh auto;max-width:23em;padding:22px}h1{font-size:27px}input,button{box-sizing:border-box;font:inherit;width:100%;padding:12px;border:1px solid #87aaa4;border-radius:12px;margin:6px 0 18px}button{background:#006b61;color:white}small{display:block;color:#42605a}</style>
<h1>Connect to my Learning Coach</h1>
<p>On your PC open Language Coach at http://127.0.0.1:5173, then Settings → Connected devices → Create code.</p>
<p><a href="/connection">Check an existing connection</a></p>
<form action="/pair" method="post" autocomplete="off">
<label>Device name<input name="name" required maxlength="40" placeholder="My iPhone"></label>
<label>Eight-digit code<input name="code" inputmode="numeric" pattern="[0-9]{8}" required maxlength="8" autocomplete="one-time-code"></label>
<button>Connect this device</button></form>
<small>Only pair your own device. It can access your learning history and use your connected ChatGPT plan for up to 12 hours.</small></html>`;

// A plain HTML check works even when the phone cannot start Flutter.
// It never returns a credential, device identifier, account or learning data.
function connectionPage(signedIn:boolean,paired:boolean,afterCode:boolean){
  const title=!signedIn?'Sign in on the PC':paired?'Phone connected':'Session not confirmed';
  const message=!signedIn?'Open Language Coach on the PC at http://127.0.0.1:5173 and sign in. Then check again here.':
    paired?'This browser is connected. You can open Language Coach without another code.':
    'The PC did not receive a valid session from this browser. Check again in this tab first. If the PC restarted or the session expired, pair again in this same tab.';
  return `<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Language Coach</title>
${paired&&afterCode?'<meta http-equiv="refresh" content="1;url=/">':''}
<style>body{background:#f2faf8;color:#16322e;font:18px/1.5 system-ui;margin:10vh auto;max-width:26em;padding:22px}h1{font-size:28px}a{display:block;color:#006b61;padding:12px 0}a:first-of-type{background:#006b61;color:white;border-radius:12px;text-align:center;text-decoration:none}</style>
<main><strong>Language Coach</strong><h1>${title}</h1><p>${message}</p>
${paired?'<a href="/">Open Language Coach</a>':'<a href="/connection">Check again</a><a href="/">Return to pairing</a>'}
</main></html>`;
}

type Config={root:string; origin:string;login:string; account:()=>Promise<string|undefined>;
  api:(req:IncomingMessage,res:ServerResponse,remote:boolean)=>Promise<void>;desktop?:boolean;instanceSecret?:string};
export function webHandler(config:Config,remote:boolean){
  return async(req:IncomingMessage,res:ServerResponse)=>{
    const stop=(status:number,text='Access denied')=>{res.writeHead(status,{'content-type':'text/plain; charset=utf-8'});res.end(text);};
    res.setHeader('Cache-Control','private, no-store');
    res.setHeader('X-Content-Type-Options','nosniff');
    res.setHeader('X-Frame-Options','DENY');
    res.setHeader('Referrer-Policy','same-origin');
    try{
      const path=(req.url??'').split('?')[0];
      if(!path.startsWith('/') || path.startsWith('//')) return stop(400);
      if(remote){
        if(!config.login || !config.origin || req.headers['tailscale-user-login']!==config.login) return stop(403);
      }else if(req.headers.host!==`127.0.0.1:${localWebPort}`) return stop(403);
      if(!remote && path==='/__language_coach_health' && req.method==='GET'){
        if(config.desktop && (!config.instanceSecret || req.headers['x-language-coach-instance']!==config.instanceSecret))return stop(403);
        res.writeHead(200,{'content-type':'application/json; charset=utf-8'});
        res.end('{"application":"language-coach","status":"ready"}');return;
      }
      const origin=remote?config.origin:localOrigin;
      if((req.method!=='GET'||req.headers.origin) && req.headers.origin!==origin) return stop(403);
      const account=remote?await config.account():undefined;
      const session=account?sessions.lookup(account,req.headers.cookie):undefined;
      if(remote && path==='/pair' && req.method==='POST'){
        if(!account) return stop(409,'Sign in to ChatGPT on the PC first. Then go back and try again.');
        if(req.headers['content-type']?.split(';')[0]!=='application/x-www-form-urlencoded')return stop(415);
        let text='';
        for await(const part of req){text+=part;if(text.length>1024)return stop(413);}
        const form=new URLSearchParams(text);
        const token=sessions.pair(account,form.get('code')??'',form.get('name')??'');
        if(!token) return stop(403,'Invalid or expired code. Go back and request a new code on the PC.');
        res.writeHead(303,{'set-cookie':cookie(token),location:'/connection?paired'});res.end();return;
      }
      if(remote && path==='/connection' && req.method==='GET'){
        res.writeHead(200,{'content-type':'text/html; charset=utf-8','content-security-policy':"default-src 'none'; style-src 'unsafe-inline'; frame-ancestors 'none'"});
        res.end(connectionPage(!!account,!!session,req.url==='/connection?paired'));return;
      }
      if(remote && (!account || !session)){
        if(path==='/' && req.method==='GET'){
          res.writeHead(200,{'content-type':'text/html; charset=utf-8','content-security-policy':"default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; frame-ancestors 'none'"});
          res.end(rootPage);return;
        }
        return stop(401,'Device session expired. Reload to reconnect.');
      }
      if(path.startsWith('/coach-api/')){
        const route=path.slice('/coach-api'.length);
        if(req.headers['x-local-coach']!=='1'|| !/^\/[a-zA-Z0-9/-]+$/.test(route) || route.startsWith('//'))return stop(403);
        if(remote && account && session){
          if(route==='/auth/logout' && req.method==='POST'){
            sessions.revoke(account,session.id);
            res.writeHead(200,{'set-cookie':cookie(''),'content-type':'application/json'});
            res.end('{"remoteRevocationConfirmed":true}');return;
          }
          if(!allowed.has(req.method+' '+route)) return stop(403);
          if(route==='/auth/status'){
            res.writeHead(200,{'content-type':'application/json'});
            res.end(JSON.stringify({accountId:account,connected:true,planUsageEnabled:true}));return;
          }
        }
        req.url=route;
        // Internal dispatch after the separate listener's checks. No forwarding
        // of a client-supplied absolute URL, identity or arbitrary proxy headers.
        req.headers.origin=localOrigin;
        await config.api(req,res,remote);return;
      }
      if(req.method!=='GET')return stop(405);
      const file=path==='/'?'index.html':decodeURIComponent(path.slice(1));
      if(!/^(index\.html|main\.dart\.js|flutter(?:_bootstrap|_service_worker)?\.js|coach\.js|version\.json|manifest\.json|favicon\.png|(?:assets|canvaskit|icons)\/.+)$/.test(file)
          && !(!remote && file==='rescue.html'))return stop(404,'Not found');
      const root=await realpath(config.root);
      const target=await realpath(resolve(root,file));
      if(!target.startsWith(root+sep))return stop(404);
      const body=await readFile(target);
      res.setHeader('Content-Type',types[extname(target)]??'application/octet-stream');
      res.end(file==='coach.js'?`window.coachProduction=true;window.coachDesktop=${config.desktop===true};\n`+body.toString():body);
    }catch{
      if(!res.headersSent)stop(404,'Unavailable. Check your PC and reload.');
      else res.end();
    }
  };
}
