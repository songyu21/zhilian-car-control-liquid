import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { util } from '@kit.ArkTS';
import { CheryError, JsonObject, ProtocolCrypto } from './Protocol';

export class QQLoginError extends Error {
  code: string; serverMessage: string;
  constructor(code: string, serverMessage: string) { super('QQ login business error'); this.code = code; this.serverMessage = serverMessage; }
}
export class QQLoginProtocol {
  static BASE: string = 'https://qq-app.mychery.com';
  static IMAGE_PATH: string = '/iapp/user/generateValidateCode';
  static SMS_PATH: string = '/iapp/user/sms/send/withImage';
  static LOGIN_PATH: string = '/iapp/user/loginWithBody2';
  static hasControl(value: string): boolean { return /[\u0000-\u001f\u007f]/.test(value); }
  static async encrypt(value: string): Promise<string> {
    if (!value) { return value; }
    return ProtocolCrypto.base64(await ProtocolCrypto.aes(value, ProtocolCrypto.decode('nikj4liDc4IWcEpxphgq6A=='), ProtocolCrypto.decode('vnSIJRf1/meurpKBZZcddA==')));
  }
  private static phone(value: string): void { if (value.length !== 11 || /[^0-9]/.test(value)) { throw new CheryError('invalidInput'); } }
  static async imageBody(phone: string): Promise<JsonObject> { QQLoginProtocol.phone(phone); return { 'phone': await QQLoginProtocol.encrypt(phone), 'smsType': 3 }; }
  static async smsBody(phone: string, imageCode: string): Promise<JsonObject> {
    QQLoginProtocol.phone(phone);
    if (!imageCode.trim() || imageCode.length > 32 || QQLoginProtocol.hasControl(imageCode)) { throw new CheryError('invalidInput'); }
    return { 'phone': await QQLoginProtocol.encrypt(phone), 'type': 3, 'imageCode': imageCode };
  }
  static async loginBody(phone: string, code: string): Promise<JsonObject> {
    QQLoginProtocol.phone(phone); if (code.length < 4 || code.length > 8 || /[^0-9]/.test(code)) { throw new CheryError('invalidInput'); }
    return { 'account': await QQLoginProtocol.encrypt(phone), 'code': await QQLoginProtocol.encrypt(code), 'loginType': '1' };
  }
  static async headers(path: string, body: JsonObject, deviceId: string, timestamp: string = Date.now().toString(), nonce: string = util.generateRandomUUID(true).replace(/-/g, '').slice(0, 10)): Promise<Record<string, string>> {
    if (!deviceId || QQLoginProtocol.hasControl(deviceId)) { throw new CheryError('invalidInput'); }
    let values: Record<string, string> = {};
    Object.keys(body).forEach((key: string) => {
      let value = body[key];
      if (typeof value !== 'string' && typeof value !== 'number' && typeof value !== 'boolean') { throw new CheryError('invalidInput'); }
      values[key] = String(value);
    });
    values['device-id'] = deviceId; values['timestamp'] = timestamp; values['nonce'] = nonce;
    let canonical = Object.keys(values).sort().map((key: string) => key + '=' + values[key]).join('&') + '&key=2ae4aaf29c920987e3b8a82a635e3cf96b4bf9115fd510fc8439735d66a5ed40';
    let digest = cryptoFramework.createMd('MD5'); await digest.update({ data: ProtocolCrypto.bytes(canonical) });
    let sign = Array.from((await digest.digest()).data).map((n: number) => n.toString(16).padStart(2, '0')).join('').toUpperCase();
    return { 'device-id': deviceId, 'timestamp': timestamp, 'nonce': nonce, 'sign': sign, 'url': path,
      'app-brand': 'QQ', 'TENANT-ID': '100001', 'platform': '7', 'app-v': '1.0.11', 'firstRegisterPlatform': 'APP',
      'Accept-Language': 'zh_CN', 'channel': '', 'dev-model': 'CheryVehicleSDK', 'brand': 'generic', 'manufacturer': 'generic',
      'Time-Zone': 'Asia/Shanghai', 'tlogTraceId': util.generateRandomUUID(true).replace(/-/g, ''), 'Content-Type': 'application/json' };
  }
}
