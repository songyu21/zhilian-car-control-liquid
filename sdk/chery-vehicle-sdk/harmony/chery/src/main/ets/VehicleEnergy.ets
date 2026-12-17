import { JsonObject } from './Protocol';

export class VehicleEnergy {
  batteryPercent: number | null;
  electricRange: number | null;
  constructor(batteryPercent: number | null, electricRange: number | null) { this.batteryPercent = batteryPercent; this.electricRange = electricRange; }
  static number(value: Object | null | undefined, percent: boolean): number | null {
    let n: number;
    if (typeof value === 'string') {
      let s = value.trim();
      if (!/^[+-]?(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)$/.test(s)) { return null; }
      n = Number(s);
    } else if (typeof value === 'number') { n = value; }
    else { return null; }
    if (!Number.isFinite(n) || n < 0 || (percent && n > 100)) { return null; }
    return n;
  }
  static fromState(state: JsonObject): VehicleEnergy { return new VehicleEnergy(VehicleEnergy.number(state['electricitySurplus'], true), VehicleEnergy.number(state['electricitymileage'], false)); }
  toJson(): JsonObject { return { 'battery_percent': this.batteryPercent, 'electric_range': this.electricRange }; }
}
