import { JsonObject } from './Protocol';
import { VehicleEnergy } from './VehicleEnergy';

export class ZhiyunResponses {
  private static flag(v: Object | null | undefined): string { if (typeof v === 'string') { return v.trim(); } if (typeof v === 'number' && (v === 0 || v === 1)) { return String(v); } return '';  }
  static state(raw: JsonObject): JsonObject {
    let lock: Record<string, string> = { '0': 'locked', '1': 'unlocked' };
    let power: Record<string, string> = { '0': 'off', '1': 'on' };
    let online: boolean | null = ZhiyunResponses.flag(raw['online']) === '0' ? false : ZhiyunResponses.flag(raw['online']) === '1' ? true : null;
    let time: Object | null = typeof raw['time'] === 'string' && String(raw['time']).trim() ? raw['time'] : null;
    let energy = VehicleEnergy.fromState(raw);
    return { 'schema_version': 1, 'protocol': 'zhiyun0300', 'data_time': time, 'online': online,
      'door_lock': lock[ZhiyunResponses.flag(raw['doorLock'])] || 'unknown',
      'engine': power[ZhiyunResponses.flag(raw['engineState'])] || 'unknown',
      'air': power[ZhiyunResponses.flag(raw['airState'])] || 'unknown',
      'odometer': VehicleEnergy.number(raw['odometer'], false), 'fuel_percent': VehicleEnergy.number(raw['oilSurplus'], true),
      'remaining_range': VehicleEnergy.number(raw['mileageSurplus'], false), 'battery_percent': energy.batteryPercent, 'electric_range': energy.electricRange };
  }
  static receipt(status: string, result: string, message: string, state: JsonObject): JsonObject {
    let statuses: Record<string, string> = { 'succeeded': 'success', 'failed': 'failed', 'pending': 'pending', 'requires_vehicle_confirmation': 'requires_vehicle_confirmation' };
    let canonical = statuses[status] || 'pending'; let vehicle = ZhiyunResponses.state(state);
    return { 'schema_version': 1, 'protocol': 'zhiyun0300', 'status': canonical, 'result_code': result, 'message': message, 'data_time': vehicle['data_time'], 'succeeded': canonical === 'success', 'requires_vehicle_confirmation': canonical === 'requires_vehicle_confirmation', 'vehicle_state': vehicle };
  }
  static error(kind: string, code: string, message: string): JsonObject { return { 'schema_version': 1, 'protocol': 'zhiyun0300', 'status': 'error', 'error_kind': kind, 'code': code, 'message': message, 'automatic_retry': false }; }
}
