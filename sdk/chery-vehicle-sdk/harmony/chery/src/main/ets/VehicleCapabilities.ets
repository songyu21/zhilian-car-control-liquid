import { CheryFeatures } from './CheryFeatures';
import { JsonObject } from './Protocol';
import { ZhiyunError } from './Zhiyun';

/** Nullable permission evidence does not assert physical equipment. Pure adapters. */
export class VehicleCapabilities {
  static cheryFeatures(vehicle:JsonObject,permissions:Object|null=null):JsonObject {return CheryFeatures.profile(vehicle,permissions);}
  static stspControls(permissions: Object | null = null): JsonObject {
    const mapping: JsonObject={"rapid_cool":null,"rapid_heat":null,"air_clean":null,"high_temperature_sterilize":null,"green_cabin":null,"pet_mode":null,"sentinel_mode":null,"defense_mode":null,"camping_mode":null,"vehicle_power":null,"phev_power":null,"air_purifier":null,"charging_flap":null,"charging_port_lock":"00764","nap_mode":null,"battery_preheat":null,"charge_limit":"00784","charge_schedule":"00720","travel_schedule":"00810","welcome_light":null,"low_beam":null,"vehicle_inspection":null,"cab_overheat":null,"remote_start":"00779","power_doors":null,"scene_control":null,"front_defrosting":"00657","lock": "00623", "engine": "00779", "air": "1010", "window": "00715", "tailgate": "00717", "find_car": "00625", "sunroof": "00714", "charge_start_stop_control": "00749", "steering_wheel_control": "00718", "seat": "00719"};
    const body=VehicleCapabilities.record(permissions);const rows=body ? body['funs'] : null;
    let valid=Array.isArray(rows)&&rows.length>0;const ids:string[]=[];
    if(Array.isArray(rows)){(rows as Object[]).forEach((item:Object)=>{const row=VehicleCapabilities.record(item);const code=row ? row['cmdCode'] : null;if(typeof code!=='string'||code.trim()!==code||!/^[A-Za-z0-9]+$/.test(code)||ids.includes(code)){valid=false;}else{ids.push(code);}});}
    const controls:JsonObject={};Object.keys(mapping).forEach((action:string)=>{const code=mapping[action];const view:JsonObject={'sdk_supported':true,'service_listed':valid&&typeof code==='string'?ids.includes(code):null,'account_authorized':null,'hardware':null,'executable':null,'permission_code':code};controls[action]=view;});
    return {'schema_version':1,'platform':'2','controls':controls};
  }
  static code(value: Object | null | undefined): string | null {
    if (typeof value === 'string') { let s = value.trim(); return /^[0-9]+$/.test(s) ? s : null; }
    if (typeof value === 'number' && Number.isFinite(value) && Number.isInteger(value) && value >= 0 && value <= 9007199254740991) { return value.toFixed(0); }
    return null;
  }
  private static record(value: Object | null | undefined): JsonObject | null {
    return value !== null && value !== undefined && typeof value === 'object' && !Array.isArray(value) ? value as JsonObject : null;
  }
  static zhiyunPermission(body: JsonObject | null, path: string[]): boolean | null {
    if (!path.length || path.length > 8 || path.some((s: string) => typeof s !== 'string' || !s.trim())) { throw new ZhiyunError('invalid_input'); }
    let root = body ? VehicleCapabilities.record(body['authoriy']) : null;
    let children = root ? root['children'] : null;
    for (let i = 0; i < path.length; i++) {
      if (!Array.isArray(children)) { return null; }
      let matches: JsonObject[] = [];
      (children as Object[]).forEach((item: Object) => { let n = VehicleCapabilities.record(item); if (n && VehicleCapabilities.code(n['id']) === path[i].trim()) { matches.push(n); } });
      if (matches.length !== 1) { return null; }
      let node = matches[0]; let state = VehicleCapabilities.code(node['state']);
      if (state === '0') { return false; } if (state !== '1') { return null; }
      if (i === path.length - 1) { return true; }
      children = node['children'];
    }
    return null;
  }
  static cheryPermissionListed(body: Object | null, id: string): boolean | null {
    if (VehicleCapabilities.code(id) === null) { throw new ZhiyunError('invalid_input'); }
    if (!Array.isArray(body) || body.length === 0) { return null; }
    let matches = 0; let valid = true;
    (body as Object[]).forEach((item: Object) => { let row = VehicleCapabilities.record(item); let code = row ? VehicleCapabilities.code(row['id']) : null; if (code === null) { valid = false; } else if (code === VehicleCapabilities.code(id)) { matches++; } });
    if (matches === 1) { return true; } if (matches > 1) { return null; } return valid ? false : null;
  }
  private static cheryAction(body: Object | null, id: string, legacy: boolean): boolean | null {
    let permission = VehicleCapabilities.cheryPermissionListed(body, id);
    return permission === true ? true : permission === false && legacy ? false : null;
  }
  static profile(vehicle: JsonObject, protocol: string, permissions: Object | null = null): JsonObject {
    if (protocol !== 'chery' && protocol !== 'zhiyun0300') { throw new ZhiyunError('invalid_input'); }
    let z = protocol === 'zhiyun0300';const stsp=!z && VehicleCapabilities.code(vehicle['platform']) === '2'; let field = z ? 'engineType' : 'powerType'; let code = VehicleCapabilities.code(vehicle[field]);
    let kinds: Record<string, string> = z ? { '1': 'electric', '2': 'hybrid', '3': 'fuel' } : { '2': 'hybrid', '3': 'fuel' };
    let body = VehicleCapabilities.record(permissions);
    let listed: boolean | null;
    if (z) { listed = VehicleCapabilities.zhiyunPermission(body, ['2', '207']); }
    else if (VehicleCapabilities.code(vehicle['platform']) === '2') { const controls=VehicleCapabilities.stspControls(permissions)['controls'] as JsonObject;const tailgate=controls['tailgate'] as JsonObject;listed=tailgate['service_listed'] as boolean | null; }
    else { let a = VehicleCapabilities.cheryPermissionListed(permissions, '207'); let b = VehicleCapabilities.cheryPermissionListed(permissions, '00717'); listed = a === true || b === true ? true : a === false && b === false ? false : null; }
    let legacy = VehicleCapabilities.code(vehicle['platform']) === '0' || VehicleCapabilities.cheryPermissionListed(permissions, '207') === true;
    return { 'schema_version': 1, 'protocol': protocol, 'powertrain': code !== null ? kinds[code] || 'unknown' : 'unknown', 'powertrain_field': field, 'powertrain_code': code,
      'supports_remote_control': typeof vehicle['supportControl'] === 'boolean' ? vehicle['supportControl'] : null,
      'trunk_unlock_authorized': z ? VehicleCapabilities.zhiyunPermission(body, ['2', '205', '20502']) : stsp ? null : VehicleCapabilities.cheryAction(permissions, '20502', legacy),
      'electric_tailgate_control_listed': listed,
      'electric_tailgate_open_authorized': z ? VehicleCapabilities.zhiyunPermission(body, ['2', '207', '20701']) : stsp ? null : VehicleCapabilities.cheryAction(permissions, '20701', legacy),
      'electric_tailgate_close_authorized': z ? VehicleCapabilities.zhiyunPermission(body, ['2', '207', '20702']) : stsp ? null : VehicleCapabilities.cheryAction(permissions, '20702', legacy),
      'electric_tailgate_hardware': null,
      'trip_view_authorized': z ? null : stsp ? null : VehicleCapabilities.cheryAction(permissions, '105', legacy),
      'trip_management_authorized': z ? null : stsp ? null : VehicleCapabilities.cheryAction(permissions, '40301', legacy),
      'trip_settings_authorized': z ? null : stsp ? null : VehicleCapabilities.cheryAction(permissions, '40704', legacy) };
  }
}
