import test from 'node:test';
import assert from 'node:assert/strict';

const serverPath = new URL(import.meta.url).pathname.includes('/dist/')
  ? './server.js'
  : './server.ts';
const { consumeResponseStream, listAuthorizedModels, pkceChallenge, validateCorrection } =
  await import(new URL(serverPath, import.meta.url).href);

test('PKCE challenge is an unpadded SHA-256 base64url digest', () => {
  assert.equal(pkceChallenge('abc'), 'ungWv48Bz-pBQUDeXa4iI7ADYaOWF3qctBD_YfIAFa0');
});

test('correction data is validated before it reaches Flutter', () => {
  const result = validateCorrection({
    correctedText: 'Heute habe ich eine App entwickelt.',
    polishedText: 'Heute habe ich eine App entwickelt.',
    improvedText: 'Heute habe ich eine App zum Deutschlernen entwickelt.',
    mistakes: [{ original: 'ein App', correction: 'eine App', category: 'Gender', explanation: 'App is feminine.', grammarRule: 'Use feminine accusative eine.' }],
    styleSuggestions: [],
  });
  assert.equal(result.mistakes[0].correction, 'eine App');
  assert.throws(() => validateCorrection({ correctedText: 'x', improvedText: 'x', mistakes: [{}], styleSuggestions: [] }));
});

test('authorized model discovery keeps listed models in server order', async () => {
  const previousFetch = globalThis.fetch;
  globalThis.fetch = async () => new Response(JSON.stringify({ models: [
    { slug: 'first', display_name: 'First', visibility: 'list' },
    { slug: 'hidden', display_name: 'Hidden', visibility: 'private' },
    { slug: 'second', display_name: 'Second', visibility: 'list' },
  ] }), { status: 200 });
  try {
    assert.deepEqual(await listAuthorizedModels('test-token'), [
      { slug: 'first', displayName: 'First' },
      { slug: 'second', displayName: 'Second' },
    ]);
  } finally {
    globalThis.fetch = previousFetch;
  }
});

test('stream processor only returns after response.completed', async () => {
  const sse = [
    'event: response.output_text.delta\ndata: {"type":"response.output_text.delta","delta":"{\\"correctedText\\":"}',
    'event: response.output_text.delta\ndata: {"type":"response.output_text.delta","delta":"\\"Hallo.\\"}"}',
    'event: response.completed\ndata: {"type":"response.completed"}',
    '',
  ].join('\n\n');
  assert.equal(await consumeResponseStream(new Response(sse)), '{"correctedText":"Hallo."}');
  await assert.rejects(() => consumeResponseStream(new Response('data: {"type":"response.output_text.delta","delta":"partial"}\n\n')),
    /before response.completed/);
});

test('stream processor preserves subscription usage-limit errors', async () => {
  const sse = 'data: {"type":"response.failed","response":{"error":{"code":"subscription_sharing_usage_limit_exceeded"}}}\n\n';
  await assert.rejects(
    () => consumeResponseStream(new Response(sse)),
    (error: unknown) => (error as { code?: string }).code === 'subscription_sharing_usage_limit_exceeded',
  );
});

test('unchanged versions are restored locally and incomplete responses rejected',async()=>{
  const {expandCorrection}=await import('./server.js');
  const row={correctedText:null,improvedText:null,polishedText:null,mistakes:[],styleSuggestions:[]};
  const source='Vielen Dank für Ihre Rückmeldung.';
  assert.equal(expandCorrection(row,source).improvedText,source);
  assert.equal(expandCorrection({...row,correctedText:'Guten Tag.'},source).improvedText,'Guten Tag.');
  assert.throws(()=>expandCorrection({...row,correctedText:undefined},source));
  assert.throws(()=>expandCorrection({...row,improvedText:''},source));
});

test('completed stream does not wait for transport close',{timeout:1500},async()=>{
  const body=new ReadableStream({start(controller){
    controller.enqueue(new TextEncoder().encode('data: {"type":"response.output_text.delta","delta":"ok"}\n\ndata: {"type":"response.completed"}\n\n'));
  }});
  assert.equal(await consumeResponseStream(new Response(body)),'ok');
});

test('Write supports only the four writing languages and distinguishes the three versions',async()=>{
  const {writingInstructions,expandCorrection}=await import(new URL(serverPath,import.meta.url).href);
  for(const [code,name] of [['de','Swiss Standard German'],['en','English'],['fr','standard French'],['la','Classical Latin']]){
    assert.ok(writingInstructions(code).includes(name));
  }
  assert.equal(writingInstructions(),writingInstructions('de'));
  assert.throws(()=>writingInstructions('translate this'));
  const raw={correctedText:null,improvedText:'Professional',polishedText:'Polished',mistakes:[],styleSuggestions:[]};
  const out=expandCorrection(raw,'Original');
  assert.deepEqual([out.correctedText,out.improvedText,out.polishedText],['Original','Professional','Polished']);
  assert.equal(expandCorrection({...raw,polishedText:null},'A').polishedText,'Professional');
  for(const polishedText of [undefined,42,'   '])assert.throws(()=>expandCorrection({...raw,polishedText},'A'));
});
