import { JsonObject, CheryError } from './Protocol';
import { controlCatalogData } from './ControlCatalogData';
export interface ControlField {
  type: string;
  required: boolean;
  items?: ControlField;
  fields?: Record<string, ControlField>;
  default?: Object | null;
  enum?: string[];
}
export interface ControlDefinition {
  name: string; label: string; path: string; notes: string;
  fields: Record<string, ControlField>; constants: JsonObject; branches?: Record<string, string[]>;
}
interface Manifest { controls: Record<string, ControlDefinition>; }
export class ControlCatalog {
  private static definitions: Record<string, ControlDefinition> = (JSON.parse(controlCatalogData) as Manifest).controls;
  static all(): Record<string, ControlDefinition> { return JSON.parse(JSON.stringify(ControlCatalog.definitions)) as Record<string, ControlDefinition>; }
  static paths(): Record<string, string> { let out: Record<string, string> = {}; Object.keys(ControlCatalog.definitions).forEach((k: string) => { out[k] = ControlCatalog.definitions[k].path; }); return out; }
  static prepare(action: string, params: JsonObject): JsonObject {
    let spec = ControlCatalog.definitions[action]; if (!spec) { throw new CheryError('unsupported'); }
    let out = JSON.parse(JSON.stringify(params)) as JsonObject;
    Object.keys(spec.constants).forEach((k: string) => { if (out[k] !== undefined && out[k] !== spec.constants[k]) { throw new CheryError('invalidInput'); } out[k] = spec.constants[k]; });
    let branches = spec.branches;
    if (branches) { Object.keys(branches).forEach((trigger: string) => { if (out[trigger] !== undefined && out[trigger] !== null) { let allowed = (branches as Record<string, string[]>)[trigger]; if (!Object.keys(out).every((k: string) => out[k] === null || allowed.includes(k))) { throw new CheryError('invalidInput'); } } }); }
    let normalized = ControlCatalog.normalizeObject(out, spec.fields);
    if (action === 'seat') {
      if (!Object.keys(normalized).some((k: string) => k !== 'times')) { throw new CheryError('invalidInput'); }
      Object.keys(normalized).forEach((k: string) => {
        if (k === 'times') { if (Number(normalized[k]) <= 0) { throw new CheryError('invalidInput'); } }
        else { const v = String(normalized[k]); if (v.length !== 1 || !/^[0-9]$/.test(v) || Number(v) > (k.startsWith('thr') ? 4 : 3)) { throw new CheryError('invalidInput'); } }
      });
    }
    return normalized;
  }
  private static normalizeObject(input: JsonObject, fields: Record<string, ControlField>): JsonObject {
    if (input === null || Array.isArray(input) || typeof input !== 'object') { throw new CheryError('invalidInput'); }
    if (!Object.keys(input).every((k: string) => fields[k] !== undefined)) { throw new CheryError('invalidInput'); }
    let out: JsonObject = {};
    Object.keys(fields).forEach((k: string) => {
      let f = fields[k]; let v: Object | null | undefined = input[k]; if (v === undefined || v === null) { v = f.default; }
      if (v === undefined || v === null) { if (f.required) { throw new CheryError('invalidInput'); } }
      else { out[k] = ControlCatalog.normalizeValue(v, f); }
    });
    return out;
  }
  private static normalizeValue(input: Object, f: ControlField): Object {
    if (input === null || input === undefined) { throw new CheryError('invalidInput'); }
    if (f.enum && !f.enum.includes(String(input))) { throw new CheryError('invalidInput'); }
    if (f.type === 'string' && typeof input === 'string') { return input; }
    if (f.type === 'integer' && typeof input === 'number' && Number.isInteger(input as number)) { return input; }
    if (f.type === 'object' && typeof input === 'object' && !Array.isArray(input)) { return ControlCatalog.normalizeObject(input as JsonObject, f.fields ? f.fields : {}); }
    if (f.type === 'array' && Array.isArray(input)) { let item = f.items; return item ? (input as Object[]).map((v: Object) => ControlCatalog.normalizeValue(v, item as ControlField)) : input; }
    throw new CheryError('invalidInput');
  }
}
