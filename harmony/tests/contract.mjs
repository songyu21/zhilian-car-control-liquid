// Runs production ArkTS service/model/storage code against the real SDK and mocked OS APIs.
import { readFileSync, writeFileSync, unlinkSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
const original = new URL('../../sdk/chery-vehicle-sdk/harmony/tests/contract.mjs', import.meta.url);
let suite = readFileSync(original, 'utf8').replaceAll('import.meta.url', JSON.stringify(original.href));
suite = suite.replace("const ts=require(process.env.CHERY_TYPESCRIPT_PATH || 'typescript');", "const ts=require(" + JSON.stringify(fileURLToPath(new URL('./node_modules/typescript', import.meta.url))) + ");");
suite = suite.replace('TextEncoder: class', 'TextDecoder: class { decodeWithStream(b){return new TextDecoder().decode(b)} }, TextEncoder: class');
const core = new URL('../entry/src/main/ets/core/', import.meta.url);
const setup = `
  writeFileSync(join(dir,'SDK.mjs'), "export * from './Protocol.mjs'; export * from './Client.mjs';");
  writeFileSync(join(dir,'asset.mjs'), ${JSON.stringify(`
    export const records = new Map();
    export let failWrite = false;
    let failKey = '';
    export const setFailKey = v => failKey=v;
    export const setFail = v => failWrite=v;
    const key = q=>new TextDecoder().decode(q.get(1));
    export const asset={Tag:{ALIAS:1,SECRET:2,RETURN_TYPE:3,ACCESSIBILITY:4},ReturnType:{ALL:1},Accessibility:{DEVICE_FIRST_UNLOCKED:1},
      querySync(q){let v=records.get(key(q));if(!v)throw {code:24000002};return [new Map(v)]},
      addSync(q){if(failWrite)throw Error('disk');if(q.get(2).length>1024)throw Error('too long');records.set(key(q),new Map(q))},
      updateSync(q,a){if(failWrite || key(q)===failKey)throw Error('disk');records.get(key(q)).set(2,a.get(2))},
      removeSync(q){records.delete(key(q))}};
  `)});
  for (const name of ['Models','SecureStore','VehicleService']) {
    let source=readFileSync(new URL(name+'.ets',${JSON.stringify(core.href)}),'utf8')
      .replace(/from '@q10283245\\/chery-vehicle-sdk'/g,"from './SDK.mjs'")
      .replace(/from '@kit.AssetStoreKit'/g,"from './asset.mjs'")
      .replace(/import \\{ BusinessError \\} from '@kit.BasicServicesKit';/g,'')
      .replace(/from '@kit.ArkTS'/g,"from './adapter.mjs'")
      .replace(/from '\\.\\/(Models|SecureStore)'/g,"from './$1.mjs'");
    const result=ts.transpileModule(source,{compilerOptions:{target:ts.ScriptTarget.ES2022,module:ts.ModuleKind.ES2022}, reportDiagnostics:true});
    assert.equal((result.diagnostics||[]).length,0, name+' TS syntax');
    writeFileSync(join(dir,name+'.mjs'),result.outputText);
  }
`;
suite = suite.replace("  const {Config,Session,ProtocolCrypto", setup + "  const {Config,Session,ProtocolCrypto");
const checks = `
  const {SecureStore}=await import('file://'+join(dir,'SecureStore.mjs'));
  const {VehicleService}=await import('file://'+join(dir,'VehicleService.mjs'));
  const {ACTIONS,Snapshot,Coordinate}=await import('file://'+join(dir,'Models.mjs'));
  const assets=await import('file://'+join(dir,'asset.mjs'));
  const store=new SecureStore();
  const long='中文🔒'.repeat(600);store.save('large',long);assert.equal(store.load('large'),long);
  store.save('large','replacement');assert.equal(store.load('large'),'replacement');
  assets.setFailKey('chery.large');assert.throws(()=>store.save('large','incomplete new generation'));assets.setFailKey('');assert.equal(store.load('large'),'replacement');
  assets.setFail(true);assert.throws(()=>store.save('large','failed'));assets.setFail(false);assert.equal(store.load('large'),'replacement');store.clear('large');assert.equal(store.load('large'),undefined);
  const boot=(replies)=>{assets.records.clear();store.save('session',session().toJson());const transport=fake(replies);const service=new VehicleService(config,store,transport);assert(service.restore());return {service,transport}};
  const routes=['lockControl','lockControl','findCar','engineControl','engineControl','windowControl','windowControl','windowControl','tailgateControl','tailgateControl','airControl','airControl'];
  for(let i=0;i<ACTIONS.length;i++){
    const {service,transport}=boot([cars,{status:200,body:'{"code":"A00079"}'}]);
    await service.submit(ACTIONS[i],vin,24,10);assert(service.pending);assert.equal(JSON.parse(store.load('ticket')).seq,service.pending.seq);
    assert(transport.calls[1].url.endsWith(routes[i]), transport.calls[1].url);
    if(ACTIONS[i].id==='airOn')assert.deepEqual(JSON.parse(transport.calls[1].body),{airControlType:'1',temperature:'24',times:'10',vin,seq:service.pending.seq,clientType:1});
    await assert.rejects(service.submit(ACTIONS[0],vin,24,10),e=>e.kind==='busy');assert.equal(transport.calls.length,2);
  }
  let app=boot([cars]);await assert.rejects(app.service.submit(ACTIONS[0],vin,24,10),e=>e.kind==='uncertain');const originalTicket=app.service.pending;
  let restored=new VehicleService(config,store,fake([]));assert.equal(restored.pending.seq,originalTicket.seq);restored.restore();await assert.rejects(restored.receipt(false));assert.equal(restored.pending.seq,originalTicket.seq);restored.logout();assert(store.load('ticket'));assert.equal(store.load('session'),undefined);
  app=boot([cars,{status:200,body:'{"code":"DENIED"}'}]);await assert.rejects(app.service.submit(ACTIONS[0],vin,24,10));assert.equal(app.service.pending,undefined);
  app=boot([cars,{status:200,body:'{"code":"A00079"}'}]);assets.setFail(true);await assert.rejects(app.service.submit(ACTIONS[0],vin,24,10));assets.setFail(false);assert.equal(app.transport.calls.length,1);assert.equal(app.service.pending,undefined);
  app=boot([cars,{status:200,body:'{"code":"A00079"}'}]);await app.service.submit(ACTIONS[0],vin,24,10);const ticket=app.service.pending;
  app.transport.request=async()=>({status:200,body:JSON.stringify({code:'000000',body:{content:{vin,data:{seq:ticket.seq,result:'5'}}}})});
  app.transport.request=async()=>({status:200,body:JSON.stringify({code:'000000',body:{content:{vin,data:{seq:'wrong-seq',result:'5'}}}})});
  assert.equal((await app.service.receipt(false)).status,'pending');assert.equal(app.service.pending.seq,ticket.seq);
  app.transport.request=async()=>({status:200,body:JSON.stringify({code:'000000',body:{content:{vin,data:{seq:ticket.seq,result:'5'}}}})});
  assert.equal((await app.service.receipt(false)).status,'success');assert.equal(app.service.pending,undefined);assert.equal(store.load('ticket'),undefined);
  app=boot([cars,{status:200,body:'{"code":"A00079"}'}]);assets.setFailKey('chery.session');await assert.rejects(app.service.submit(ACTIONS[0],vin,24,10));assets.setFailKey('');assert.equal(app.transport.calls.length,2);assert(app.service.pending);assert(store.load('ticket'));await assert.rejects(app.service.submit(ACTIONS[0],vin,24,10),e=>e.kind==='busy');
  assert.equal(new Snapshot({doorLock:'0',airState:'0',oilSurplus:-1}).lock,'已锁车');assert.equal(new Snapshot({airState:'0'}).air,'已开启');assert.equal(new Snapshot({oilSurplus:-1}).fuel,'—');assert.equal(new Snapshot({}).engine,'未知');
  assert.throws(()=>new Coordinate({latitude:'',longitude:'121'},vin));assert.throws(()=>new Coordinate({latitude:0,longitude:0},vin));assert.throws(()=>new Coordinate({vin:'other',latitude:31,longitude:121},vin));assert.equal(new Coordinate({location:{lat:31,lon:121}},vin).latitude,31);
  console.log('PASS: Harmony app: 12 actions, pre-send journal, uncertain/restart/logout, storage atomicity/chunking, receipt, state/location validation');
`;
suite = suite.replace("  console.log('PASS: ArkTS", checks + "  console.log('PASS: ArkTS");
const generated = new URL('./.generated-contract.mjs', import.meta.url);
try { writeFileSync(generated, suite); await import(generated.href); } finally { unlinkSync(generated); }
