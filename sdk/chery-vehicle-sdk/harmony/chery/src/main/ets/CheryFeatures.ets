import { JsonObject } from './Protocol';
import { util } from '@kit.ArkTS';
/** Permission evidence, never a claim of physical equipment or successful execution. */
export class CheryFeatures {
 private static readonly SPEC:string="{\"sunroof\":{\"remote\":[\"209\"],\"stsp_remote\":[\"00714\"],\"ble\":[\"1130\"],\"remote_actions\":{\"open\":\"20901\",\"vent\":\"20902\",\"close\":\"20903\"},\"ble_actions\":{\"open\":\"113001\",\"vent\":\"113002\",\"close\":\"113003\"},\"sdk_platforms\":[\"0\",\"2\"]},\"electric_tailgate\":{\"remote\":[\"207\"],\"stsp_remote\":[\"00717\"],\"ble\":[\"1127\"],\"remote_actions\":{\"open\":\"20701\",\"close\":\"20702\"},\"ble_actions\":{},\"sdk_platforms\":[\"0\",\"1\",\"2\"]},\"trunk_unlock\":{\"remote\":[\"20502\"],\"stsp_remote\":[],\"ble\":[\"100902\"],\"remote_actions\":{},\"ble_actions\":{},\"sdk_platforms\":[]}}";
 private static code(v:Object|null|undefined):string|null {if(typeof v==='string'){return v.length>0&&!/[^0-9]/.test(v)?v:null;}if(typeof v==='number'&&Number.isFinite(v)&&Number.isInteger(v)&&v>=0&&v<=9007199254740991){return v===0?'0':String(v);}return null;}
 private static record(v:Object|null|undefined):JsonObject|null {return v!==null&&typeof v==='object'&&!Array.isArray(v)?v as JsonObject:null;}
 private static presence(v:Object|null|undefined,max:number=256):boolean|null {if(typeof v!=='string'||new util.TextEncoder().encodeInto(v).length>max||/[\x00-\x1f\x7f]/.test(v)){return null;}return v.trim()!==''&&v.trim()!=='0';}
 private static either(a:boolean|null,b:boolean|null):boolean|null {return a===true||b===true?true:a===false&&b===false?false:null;}
 static profile(vehicle:JsonObject,permissions:Object|null=null):JsonObject {
  const spec=JSON.parse(CheryFeatures.SPEC) as JsonObject;let p=CheryFeatures.code(vehicle['platform']);if(!['0','1','2'].includes(p??'')){p=null;}const stsp=p==='2';const body=CheryFeatures.record(permissions);const rows: Object|null|undefined=stsp?(body?body['funs']:null):permissions;
  let valid=p!==null&&Array.isArray(rows)&&(rows as Object[]).length>0&&(rows as Object[]).length<=4096;const ids:string[]=[];
  if(valid){for(const item of rows as Object[]){const row=CheryFeatures.record(item);const raw=row?row[stsp?'cmdCode':'id']:null;const code=stsp?(typeof raw==='string'&&raw.length>0&&!/[^A-Za-z0-9]/.test(raw)?raw:null):CheryFeatures.code(raw);if(code===null||ids.includes(code)){valid=false;break;}ids.push(code);}}
  const features:JsonObject={};
  Object.keys(spec).forEach((name:string)=>{const s=spec[name] as JsonObject;const rc=s[stsp?'stsp_remote':'remote'] as string[];const bc=stsp?[] as string[]:s['ble'] as string[];const remote=CheryFeatures.listed(rc,ids,valid);const ble=CheryFeatures.listed(bc,ids,valid&&!stsp);const ra:JsonObject={};const ba:JsonObject={};const rm=s['remote_actions'] as JsonObject;const bm=s['ble_actions'] as JsonObject;
   Object.keys(rm).forEach((k:string)=>{ra[k]=CheryFeatures.listed([rm[k] as string],ids,valid&&!stsp);});Object.keys(bm).forEach((k:string)=>{ba[k]=CheryFeatures.listed([bm[k] as string],ids,valid&&!stsp);});
   const f:JsonObject={'remote_permission_codes':rc,'ble_permission_codes':bc,'remote_listed':remote,'ble_listed':ble,'any_channel_listed':CheryFeatures.either(remote,ble),'remote_actions':ra,'ble_actions':ba,'remote_sdk_supported':p===null?null:(s['sdk_platforms'] as string[]).includes(p),'ble_sdk_supported':false,'hardware':null,'executable':null};features[name]=f;
  });
  const kind=CheryFeatures.code(vehicle['sunroofType']);const dk=CheryFeatures.code(vehicle['dkType']);const address=CheryFeatures.presence(vehicle['bleMac']);const version=CheryFeatures.code(vehicle['dkVersion']);
  const bluetooth:JsonObject={'dk_type':dk,'dk_version':version,'address_present':address,'host_present':CheryFeatures.presence(vehicle['hostName']),'configuration_present':CheryFeatures.either(dk===null?null:dk!=='0',address),'hardware':null,'account_authorized':null,'device_registered':null,'key_active':null,'protocol_lookup_ready':false};
  const config:JsonObject={'sunroof_type':kind,'sunroof_kind':kind==='1'?'panoramic':kind==='0'?'electric':'unknown','bluetooth_key':bluetooth};const out:JsonObject={'schema_version':1,'platform':p,'permission_source':valid?(stsp?'stsp_funs':'id_list'):'unknown','permissions_valid':valid,'features':features,'vehicle_configuration':config};return out;
 }
 private static listed(codes:string[],ids:string[],available:boolean):boolean|null {return available&&codes.length>0?codes.some((c:string)=>ids.includes(c)):null;}
}
