import {test} from 'node:test';
import assert from 'node:assert/strict';
import {createServer,request} from 'node:http';
import {once} from 'node:events';
import {Sessions,sessions,webHandler} from './devices.js';

function localGet(port:number,path:string,headers:Record<string,string>){
  return new Promise<{status:number;body:string}>((resolve,reject)=>{
    const req=request({host:'127.0.0.1',port,path,headers},res=>{
      let body='';res.setEncoding('utf8');res.on('data',chunk=>body+=chunk);
      res.on('end',()=>resolve({status:res.statusCode??0,body}));
    });
    req.on('error',reject);req.end();
  });
}

test('single use, expiry, attempt limit, revocation and account isolation',t=>{
  const s=new Sessions();
  t.mock.timers.enable({apis:['Date'],now:5000});
  let code=s.issue('a').code;
  for(let i=0;i<5;i++) assert.equal(s.pair('a','bad','x'),undefined);
  assert.equal(s.pair('a',code,'x'),undefined);
  code=s.issue('a').code;
  t.mock.timers.tick(120001);
  assert.equal(s.pair('a',code,'x'),undefined);
  code=s.issue('a').code;
  assert.equal(s.pair('b',code,'x'),undefined);
  const cookie='__Host-coach='+s.pair('a',code,'phone');
  assert.equal(s.pair('a',code,'x'),undefined);
  assert.equal(s.lookup('b',cookie),undefined);
  const id=s.lookup('a',cookie)!.id;
  s.revoke('a',id);
  assert.equal(s.lookup('a',cookie),undefined);
  const other='__Host-coach='+s.pair('a',s.issue('a').code,'mac');
  t.mock.timers.tick(12*3600*1000);
  assert.equal(s.lookup('a',other),undefined);
});

test('remote listener requires identity, origin, session and approved route',async t=>{
  const origin='https://pc.example.ts.net';
  const config={root:'.',login:'owner',origin,account:async()=>'a',api:async(_req:any,res:any)=>{res.end('ok');}};
  const server=createServer(webHandler(config,true)).listen(0,'127.0.0.1');
  await once(server,'listening');
  t.after(()=>{server.close();sessions.reset();});
  const address=server.address();
  assert.ok(address && typeof address==='object');
  const url='http://127.0.0.1:'+address.port;
  const headers={'tailscale-user-login':'owner',origin,'x-local-coach':'1',cookie:''};
  const post=(path:string,h=headers)=>fetch(url+path,{method:'POST',headers:h,redirect:'manual'});
  assert.equal((await post('/coach-api/history',{...headers,'tailscale-user-login':'guest'})).status,403);
  assert.equal((await post('/coach-api/history')).status,401);
  const form=new URLSearchParams({code:sessions.issue('a').code,name:'phone'});
  const response=await fetch(url+'/pair',{method:'POST',headers,body:form,redirect:'manual'});
  assert.equal(response.status,303);
  const next=response.headers.get('location');
  assert.equal(next,'/connection?paired');
  const get=(path:string,h=headers)=>fetch(url+path,{headers:h});
  assert.equal((await get('/connection',{...headers,'tailscale-user-login':'guest'})).status,403);
  const missing=await (await get(next!)).text();
  assert.match(missing,/Session not confirmed/);
  assert.doesNotMatch(missing,/http-equiv="refresh"/);
  assert.equal((await get('/version.json')).status,401);
  const raw=response.headers.get('set-cookie')!;
  assert.match(raw,/Secure; HttpOnly; SameSite=Strict/);
  headers.cookie=raw.split(';')[0];
  const confirmed=await (await get(next!)).text();
  assert.match(confirmed,/Phone connected/);
  assert.match(confirmed,/http-equiv="refresh"/);
  assert.ok(!confirmed.includes(raw.split(';')[0]));
  assert.doesNotMatch(await (await get('/connection')).text(),/http-equiv="refresh"/);
  assert.equal((await post('/coach-api/history')).status,200);
  assert.equal((await post('/coach-api/history',{...headers,origin:'https://other.invalid'})).status,403);
  for(const path of ['/auth/start','/devices/code','/models/preferred','/auth/callback','/devices/list']){
    assert.equal((await post('/coach-api'+path)).status,403);
  }
  assert.equal((await post('/coach-api/auth/logout')).status,200);
  assert.match(await (await get('/connection')).text(),/Session not confirmed/);
  assert.equal((await post('/coach-api/history')).status,401);
});

test('local app health marker is available only on the local listener',async t=>{
  const config={root:'.',login:'',origin:'',account:async()=>undefined,api:async(_req:any,res:any)=>{res.end('ok');}};
  const local=createServer(webHandler(config,false)).listen(0,'127.0.0.1');
  await once(local,'listening');
  t.after(()=>local.close());
  const address=local.address();assert.ok(address&&typeof address==='object');
  const response=await localGet(address.port,'/__language_coach_health',{host:'127.0.0.1:5173'});
  assert.equal(response.status,200);
  assert.deepEqual(JSON.parse(response.body),{application:'language-coach',status:'ready'});
});

test('desktop health check requires the launcher instance secret',async t=>{
  const config={root:'.',login:'',origin:'',account:async()=>undefined,api:async(_req:any,res:any)=>{res.end('ok');},desktop:true,instanceSecret:'synthetic-instance-secret'};
  const local=createServer(webHandler(config,false)).listen(0,'127.0.0.1');
  await once(local,'listening');
  t.after(()=>local.close());
  const address=local.address();assert.ok(address&&typeof address==='object');
  const url=`http://127.0.0.1:${address.port}/__language_coach_health`;
  assert.equal((await localGet(address.port,'/__language_coach_health',{host:'127.0.0.1:5173'})).status,403);
  const response=await localGet(address.port,'/__language_coach_health',{host:'127.0.0.1:5173','x-language-coach-instance':'synthetic-instance-secret'});
  assert.equal(response.status,200);
  assert.deepEqual(JSON.parse(response.body),{application:'language-coach',status:'ready'});
});
