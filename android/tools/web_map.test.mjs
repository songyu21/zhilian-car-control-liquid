import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import vm from 'node:vm';

function page(config={key:'a'.repeat(32),serviceHost:'https://car.wfsever.cn/_AMapService'}) {
 const html=readFileSync(new URL('../app/src/main/assets/map/index.html',import.meta.url),'utf8').replace('/*CHERY_CONFIG*/{}',JSON.stringify(config));
 const code=html.match(/<script>([\s\S]*?)<\/script>/)[1];
 const message={hidden:false,textContent:''};const scripts=[];const conversions=[];const markers=[];let complete,hide,destroyed=false;const centers=[];
 const context={console,Number,JSON,encodeURIComponent,setTimeout:()=>1,clearTimeout:()=>{},document:{getElementById:()=>message,createElement:()=>({}),head:{appendChild:s=>scripts.push(s)}}};context.window=context;context.addEventListener=(type,cb)=>{if(type==='pagehide')hide=cb;};
 vm.createContext(context);vm.runInContext(code,context);
 const start=()=>{
  context.AMap={Map:function(){this.on=(e,cb)=>{complete=cb;};this.add=m=>markers.push(m);this.setZoomAndCenter=(z,p)=>centers.push([...p]);this.addControl=()=>{};this.destroy=()=>{destroyed=true;};},Marker:function(o){this.options=o;this.setMap=()=>{this.removed=true;};},plugin:(n,cb)=>cb(),Scale:function(){},convertFrom:(p,type,cb)=>conversions.push({p:[...p],type,cb})};
  scripts[0].onload();
 };
 return {api:context.cheryMap,state:()=>JSON.parse(context.cheryMap.status()),scripts,conversions,markers,centers,message,start,complete:()=>complete(),hide:()=>hide(),destroyed:()=>destroyed};
}
const point=(system='GCJ02',token='point-one')=>({latitude:31.2,longitude:121.5,system,token});

test('point received before SDK readiness is rendered after map completion',()=>{
 const p=page();p.api.setPoint(point());p.start();assert.equal(p.state().ready,false);p.complete();assert.equal(p.state().latitude,31.2);assert.equal(p.markers.length,1);p.api.recenter();assert.equal(p.centers.length,2);
 assert.equal(new URL(p.scripts[0].src).hostname,'webapi.amap.com');assert.equal(new URL(p.scripts[0].src).searchParams.size,2);
});
test('unknown coordinate system is preserved and visibly warned, not guessed',()=>{
 const p=page();p.start();p.complete();p.api.setPoint(point('UNKNOWN'));assert.equal(p.conversions.length,0);assert.equal(p.state().longitude,121.5);assert.equal(p.message.hidden,false);assert.match(p.message.textContent,/偏移/);
});
test('explicit conversion is superseded by a newer point and stale callbacks cannot restore it',()=>{
 const p=page();p.start();p.complete();p.api.setPoint(point('WGS84'));assert.equal(p.conversions[0].type,'gps');p.api.setPoint(point('GCJ02','new-point'));
 p.conversions[0].cb('complete',{locations:[{getLng:()=>100,getLat:()=>20}]});assert.equal(p.state().token,'new-point');assert.equal(p.state().longitude,121.5);
});
test('refresh clear cancels an in-flight conversion and removes an old marker',()=>{
 const p=page();p.start();p.complete();p.api.setPoint(point());p.api.setPoint(point('BD09','baidu-point'));assert.equal(p.conversions[0].type,'baidu');p.api.clear();p.conversions[0].cb('complete',{locations:[{getLng:()=>100,getLat:()=>20}]});assert.equal(p.state().latitude,null);assert.equal(p.state().token,'');assert.equal(p.markers[0].removed,true);
});
test('bad input and invalid conversion fail closed',()=>{
 for(const bad of [{...point(),latitude:91},{...point(),latitude:'31.2'},{...point(),system:'guess'},{...point(),token:123}]) {const p=page();p.start();p.complete();p.api.setPoint(bad);assert.equal(p.state().error,'point');assert.equal(p.markers.length,0);}
 const p=page();p.start();p.complete();p.api.setPoint(point('WGS84'));p.conversions[0].cb('complete',{locations:[{getLng:()=>Infinity,getLat:()=>20}]});assert.equal(p.state().error,'conversion');assert.equal(p.state().latitude,null);
});
test('missing configuration cannot load the SDK; teardown clears location',()=>{
 const empty=page({});assert.equal(empty.scripts.length,0);assert.equal(empty.state().error,'configuration');
 const p=page();p.start();p.complete();p.api.setPoint(point());p.hide();assert.equal(p.state().latitude,null);assert.equal(p.destroyed(),true);
});
