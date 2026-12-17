import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { util } from '@kit.ArkTS';
import { JsonObject, ProtocolCrypto as C, CheryError, str, object } from './Protocol';

export class StspConfig {
  base_url: string = ''; app_id: string = ''; app_secret: string = ''; public_key_base64: string = ''; brand: string = '';
  static fromJson(text: string): StspConfig {
    const v = object(JSON.parse(text) as Object); const c = new StspConfig();
    c.base_url = str(v['base_url']); c.app_id = str(v['app_id']); c.app_secret = str(v['app_secret']); c.public_key_base64 = str(v['public_key_base64']); c.brand = str(v['brand']);
    if (!/^https:\/\/[^/?#]+(?:\/[^?#]*)?$/.test(c.base_url) || !c.app_id || !c.app_secret || !c.public_key_base64 || !c.brand) { throw new CheryError('invalidInput'); }
    return c;
  }
}
export class StspError extends CheryError {
  serverMessage: string; extMessage: string;
  constructor(code: string, serverMessage: string, extMessage: string) {
    super('business', code); this.serverMessage = serverMessage; this.extMessage = extMessage;
  }
}
export class StspCrypto {
  static async digest(algorithm: string, text: string): Promise<Uint8Array> { const d = cryptoFramework.createMd(algorithm); await d.update({ data: C.bytes(text) }); return (await d.digest()).data; }
  static async aesKey(secret: string): Promise<Uint8Array> { const d = await StspCrypto.digest('MD5', secret); let hex = ''; d.forEach((b: number) => { hex += b.toString(16).padStart(2, '0'); }); return C.bytes(hex.substring(8, 24)); }
  static async aes(data: Uint8Array, secret: string, decrypt: boolean): Promise<Uint8Array> {
    const key = await cryptoFramework.createSymKeyGenerator('AES128').convertKey({ data: await StspCrypto.aesKey(secret) });
    const cipher = cryptoFramework.createCipher('AES128|ECB|PKCS7');
    await cipher.init(decrypt ? cryptoFramework.CryptoMode.DECRYPT_MODE : cryptoFramework.CryptoMode.ENCRYPT_MODE, key, null);
    return (await cipher.doFinal({ data })).data;
  }
  static unpad(block: Uint8Array): Uint8Array {
    if (block.length !== 256 || block[0] !== 0 || block[1] !== 1) { throw new CheryError('protocol'); }
    let i = 2; while (i < block.length && block[i] === 255) { i++; }
    if (i < 10 || i >= block.length - 1 || block[i] !== 0) { throw new CheryError('protocol'); }
    return block.slice(i + 1);
  }
  static async rsa(data: Uint8Array, publicKey: string, recover: boolean): Promise<Uint8Array> {
    const pair = await cryptoFramework.createAsyKeyGenerator('RSA2048').convertKey({ data: C.decode(publicKey) }, null);
    const cipher = cryptoFramework.createCipher(recover ? 'RSA2048|NoPadding' : 'RSA2048|PKCS1');
    await cipher.init(cryptoFramework.CryptoMode.ENCRYPT_MODE, pair.pubKey, null);
    if (!recover) { if (data.length > 245) { throw new CheryError('invalidInput'); } return (await cipher.doFinal({ data })).data; }
    if (!data.length || data.length % 256 !== 0) { throw new CheryError('protocol'); }
    let chunks: Uint8Array[] = []; let size = 0;
    for (let i = 0; i < data.length; i += 256) {
      await cipher.init(cryptoFramework.CryptoMode.ENCRYPT_MODE, pair.pubKey, null);
      const chunk = StspCrypto.unpad((await cipher.doFinal({ data: data.slice(i, i + 256) })).data); chunks.push(chunk); size += chunk.length;
    }
    const out = new Uint8Array(size); let offset = 0; chunks.forEach((chunk: Uint8Array) => { out.set(chunk, offset); offset += chunk.length; }); return out;
  }
  static async envelope(path: string, body: JsonObject, config: StspConfig, aesKey?: string): Promise<JsonObject> {
    const now = new Date(); const p = (n: number): string => n.toString().padStart(2, '0');
    const time = now.getFullYear().toString() + p(now.getMonth() + 1) + p(now.getDate()) + p(now.getHours()) + p(now.getMinutes()) + p(now.getSeconds());
    const random = (await cryptoFramework.createRandom().generateRandom(40)).data;
    const alphabet = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz'; let nonce = ''; let suffix = '';
    for (let i = 0; i < 32; i++) { nonce += alphabet.charAt(random[i] % alphabet.length); }
    for (let i = 32; i < 40; i++) { suffix += (random[i] % 10).toString(); }
    const plain = JSON.stringify(body);
    const out: JsonObject = { 'apiCode': path, 'appId': config.app_id, 'body': plain, 'randomstr': nonce, 'transationid': config.app_id + time + suffix, 'timestamp': Date.now().toString() };
    let canonical = ''; Object.keys(out).sort().forEach((key: string) => { canonical += key + '=' + str(out[key]).trim() + '&'; });
    out['sign'] = C.base64(await StspCrypto.digest('SHA256', canonical + 'secretKey=' + config.app_secret)).toUpperCase();
    out['body'] = C.base64(aesKey === undefined ? await StspCrypto.rsa(C.bytes(plain), config.public_key_base64, false) : await StspCrypto.aes(C.bytes(plain), aesKey, false));
    return out;
  }
  static async response(value: JsonObject, config: StspConfig, aesKey?: string): Promise<JsonObject> {
    if (str(value['status']) !== 'SUCCEED' || str(value['errorCode']) !== '200') { throw new StspError(str(value['errorCode']), str(value['errorMessage']), str(value['extMessage'])); }
    if (typeof value['body'] !== 'string' || !str(value['body'])) { throw new CheryError('protocol'); }
    const encoded = str(value['body']).replace(/[\r\n\t ]/g, '');
    if (!encoded || encoded.length % 4 !== 0 || !/^(?:[A-Za-z0-9+/]{4})*(?:[A-Za-z0-9+/]{2}==|[A-Za-z0-9+/]{3}=)?$/.test(encoded)) { throw new CheryError('protocol'); }
    const encrypted = C.decode(encoded);
    const bytes = aesKey === undefined ? await StspCrypto.rsa(encrypted, config.public_key_base64, true) : await StspCrypto.aes(encrypted, aesKey, true);
    try { return object(JSON.parse(new util.TextDecoder().decodeWithStream(bytes)) as Object); } catch (_) { throw new CheryError('protocol'); }
  }
}
