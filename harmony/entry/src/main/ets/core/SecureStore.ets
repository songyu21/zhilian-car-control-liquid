import { asset } from '@kit.AssetStoreKit';
import { util } from '@kit.ArkTS';
import { BusinessError } from '@kit.BasicServicesKit';

// Asset aliases contain only random identifiers. Credentials are always SECRET values.
export class SecureStore {
  private bytes(value: string): Uint8Array { return new util.TextEncoder().encodeInto(value); }
  private query(key: string): asset.AssetMap {
    let q: asset.AssetMap = new Map(); q.set(asset.Tag.ALIAS, this.bytes('chery.' + key)); return q;
  }
  private read(key: string): Uint8Array | undefined {
    let q = this.query(key); q.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
    try {
      let results = asset.querySync(q);
      return results.length ? results[0].get(asset.Tag.SECRET) as Uint8Array : undefined;
    } catch (e) {
      if ((e as BusinessError).code === 24000002) { return undefined; }
      throw e as Error;
    }
  }
  private write(key: string, value: Uint8Array): void {
    let attrs: asset.AssetMap = new Map(); attrs.set(asset.Tag.SECRET, value);
    if (this.read(key) !== undefined) { asset.updateSync(this.query(key), attrs); }
    else {
      attrs.set(asset.Tag.ALIAS, this.bytes('chery.' + key));
      attrs.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED);
      asset.addSync(attrs);
    }
  }
  load(key: string): string | undefined {
    let index = this.read(key); if (!index) { return undefined; }
    let manifest = JSON.parse(new util.TextDecoder().decodeWithStream(index)) as Manifest;
    let bytes: number[] = [];
    for (let i = 0; i < manifest.count; i++) {
      let part = this.read(manifest.generation + '.' + i);
      if (!part) { throw new Error('安全存储不完整，请重试'); }
      for (let j = 0; j < part.length; j++) { bytes.push(part[j]); }
    }
    return new util.TextDecoder().decodeWithStream(new Uint8Array(bytes));
  }
  save(key: string, value: string): void {
    let bytes = this.bytes(value);
    let manifest: Manifest = { generation: util.generateRandomUUID(true), count: Math.ceil(bytes.length / 1000) };
    let old = this.read(key);
    // Commit the index only after every encrypted chunk is durable (Asset SECRET <= 1024 bytes).
    for (let i = 0; i < manifest.count; i++) {
      this.write(manifest.generation + '.' + i, bytes.slice(i * 1000, (i + 1) * 1000));
    }
    this.write(key, this.bytes(JSON.stringify(manifest)));
    if (old) { this.cleanup(old); }
  }
  clear(key: string): void {
    let old = this.read(key);
    if (old) { asset.removeSync(this.query(key)); this.cleanup(old); }
  }
  private cleanup(index: Uint8Array): void {
    let m = JSON.parse(new util.TextDecoder().decodeWithStream(index)) as Manifest;
    for (let i = 0; i < m.count; i++) {
      try { asset.removeSync(this.query(m.generation + '.' + i)); } catch (_) { /* Inactive encrypted chunks are never restored. */ }
    }
  }
}
interface Manifest { generation: string; count: number; }
