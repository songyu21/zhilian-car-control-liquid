import { JsonObject, CheryError } from '@q10283245/chery-vehicle-sdk';
export function text(value: Object | null | undefined): string { return value === undefined || value === null ? '' : String(value); }
export class Vehicle {
  vin: string = ''; name: string = ''; platform: string = '';
  constructor(json: JsonObject) {
    this.vin = text(json['vin']); this.platform = text(json['platform']);
    if (!/^[A-HJ-NPR-Z0-9]{17}$/.test(this.vin)) { throw new CheryError('protocol'); }
    this.name = ['vehicleName', 'carName', 'seriesName', 'modelName'].map((k: string) => text(json[k])).find((v: string) => v.length > 0) || '我的奇瑞';
  }
}
export class Snapshot {
  lock: string = '未知'; engine: string = '未知'; air: string = '未知'; windows: string = '未知';
  fuel: string = '—'; range: string = '—'; odometer: string = '—'; time: string = '等待刷新';
  constructor(json: JsonObject = {}) {
    this.lock = text(json['doorLock']) === '0' ? '已锁车' : text(json['doorLock']) === '1' ? '已解锁' : '未知';
    this.engine = text(json['engineState']) === '1' ? '运行中' : text(json['engineState']) === '0' ? '已关闭' : '未知';
    this.air = text(json['airState']) === '0' ? '已开启' : text(json['airState']) === '1' ? '已关闭' : '未知';
    let w = text(json['windowStatus']); this.windows = w === '0' ? '已关闭' : w === '1' ? '已打开' : w === '2' ? '通风中' : '未知';
    this.fuel = clean(json['oilSurplus']); this.range = clean(json['mileageSurplus']); this.odometer = clean(json['odometer']);
    this.time = text(json['time']) || '等待刷新';
  }
}
function clean(v: Object | null | undefined): string {
  let s = text(v); let n = Number(s);
  return s.trim().length > 0 && Number.isFinite(n) && n >= 0 && n < 9e15 ? s : '—';
}
export class Action {
  id: string; title: string;
  constructor(id: string, title: string) { this.id = id; this.title = title; }
}
export const ACTIONS: Action[] = [new Action('lock', '锁车'), new Action('unlock', '解锁'), new Action('findCar', '鸣笛闪灯'),
  new Action('engineStart', '启动发动机'), new Action('engineStop', '熄火'), new Action('windowClose', '关窗'),
  new Action('windowVent', '通风'), new Action('windowOpen', '开窗'), new Action('tailgateOpen', '打开尾门'),
  new Action('tailgateClose', '关闭尾门'), new Action('airOn', '开启空调'), new Action('airOff', '关闭空调')];
export function errorMessage(e: Error): string {
  let c = e as CheryError;
  switch (c.kind) {
    case 'authentication': return '登录状态已失效，请退出后重新登录';
    case 'invalidInput': return '输入参数或车辆信息格式有误';
    case 'unsupported': return '当前车辆或平台暂不支持该操作';
    case 'business': return '服务端拒绝请求，状态码：' + c.code;
    case 'http': return '服务器返回 HTTP ' + c.code;
    case 'busy': return '上一项操作正在进行中';
    case 'protocol': return '服务端返回格式异常';
    case 'timeout': case 'uncertain': return '指令结果未确认，请查询原回执，切勿重复发送';
    default: return '网络或安全存储操作失败，请稍后重试';
  }
}
export class Coordinate {
  latitude: number; longitude: number;
  constructor(json: JsonObject, vin: string) {
    let inner = json['location'];
    let value = inner !== null && typeof inner === 'object' && !Array.isArray(inner) ? inner as JsonObject : json;
    if ((text(json['vin']) && text(json['vin']) !== vin) || (text(value['vin']) && text(value['vin']) !== vin)) { throw new CheryError('protocol'); }
    let lat = text(value['latitude']) || text(value['lat']); let lon = text(value['longitude']) || text(value['lon']);
    this.latitude = Number(lat); this.longitude = Number(lon);
    if (!lat.trim() || !lon.trim() || !Number.isFinite(this.latitude) || !Number.isFinite(this.longitude) || Math.abs(this.latitude) > 90 || Math.abs(this.longitude) > 180 || (this.latitude === 0 && this.longitude === 0)) { throw new CheryError('protocol'); }
  }
}
