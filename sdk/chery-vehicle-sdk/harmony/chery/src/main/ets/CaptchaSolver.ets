import { JsonObject, CheryError, HTTPTransport, NativeHTTPTransport } from './Protocol';
import { util } from '@kit.ArkTS';
import { systemDateTime } from '@kit.BasicServicesKit';
import { SliderSession } from './SliderSession';
export class CaptchaSolver {
 private endpoint:string;private token:string;private transport:HTTPTransport;
 constructor(baseURL:string,token:string,transport:HTTPTransport=new NativeHTTPTransport()) {
  if(!/^https:\/\/[a-zA-Z0-9.-]+(?::[1-9][0-9]{0,4})?(?:\/[^\s?#@]*)?$/.test(baseURL)||!/^[\x21-\x7e]+$/.test(token)){throw new CheryError('invalidInput');}
  const authority=baseURL.slice(8).split('/')[0];const parts=authority.split(':');if(parts.length>1&&Number(parts[1])>65535){throw new CheryError('invalidInput');}
  this.endpoint=baseURL.replace(/\/+$/,'')+'/v1/captcha/solve';this.token=token;this.transport=transport;
 }
 toString():string{return 'CaptchaSolver([redacted])';}
 toJSON():JsonObject{const out:JsonObject={'mode':'private-helper'};return out;}
 async solve(phone:string):Promise<CaptchaTicket> {
  if(!/^[0-9]{11}$/.test(phone)||phone.length!==11){throw new CheryError('invalidInput');}
  const start=systemDateTime.getUptime(systemDateTime.TimeType.STARTUP)/1000;
  const headers:Record<string,string>={'Authorization':'Bearer '+this.token,'Content-Type':'application/json'};
  const r=await this.transport.request('POST',this.endpoint,headers,'{}',30000);
  if(r.status!==200||new util.TextEncoder().encodeInto(r.body).length>65536){throw new CheryError('protocol');}
  const value=JSON.parse(r.body) as JsonObject;if(value['status']!==200){throw new CheryError('protocol');}
  return new CaptchaTicket(phone,value['data'] as JsonObject,start);
 }
}
export class CaptchaTicket {
 private phone:string;private proof:JsonObject|null;private deadline:number;
 constructor(phone:string,value:JsonObject,started:number){
  if(!value||Array.isArray(value)||value['platform']!==4){throw new CheryError('invalidInput');}
  const p=JSON.parse(JSON.stringify(value)) as JsonObject;
  ['ticket','randstr'].forEach((k:string)=>{const v=p[k];if(typeof v!=='string'||!v.length||new util.TextEncoder().encodeInto(v).length>(k==='ticket'?16384:1024)||/[\x00-\x20\x7f]/.test(v)){throw new CheryError('invalidInput');}});
  if((p['ticket'] as string).startsWith('terror_')||(p['ticket'] as string).startsWith('trerror_')){throw new CheryError('invalidInput');}
  ['ret','errorCode'].forEach((k:string)=>{if(p[k]!==undefined&&p[k]!==0){throw new CheryError('invalidInput');}});
  const context:JsonObject={'appkey':SliderSession.APPKEY,'scene':SliderSession.SCENE};Object.keys(context).forEach((k:string)=>{if(p[k]!==undefined&&p[k]!==context[k]){throw new CheryError('invalidInput');}p[k]=context[k];});
  if(new util.TextEncoder().encodeInto(JSON.stringify(p)).length>32768){throw new CheryError('invalidInput');}
  this.phone=phone;this.proof=p;this.deadline=started+120;
 }
 toString():string{return 'CaptchaTicket([redacted])';}
 toJSON():JsonObject{const out:JsonObject={'proof':'redacted'};return out;}
 consume(phone:string):JsonObject {if(phone!==this.phone||!this.proof||systemDateTime.getUptime(systemDateTime.TimeType.STARTUP)/1000>=this.deadline){throw new CheryError('invalidState');}const p=this.proof;this.proof=null;return p;}
}
