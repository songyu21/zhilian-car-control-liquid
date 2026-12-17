import { CheryClient, Config, Session, CheryError, CommandTicket, CommandResult, HTTPTransport } from '@q10283245/chery-vehicle-sdk';
import { SecureStore } from './SecureStore';
import { Action, Vehicle, Snapshot, Coordinate, text } from './Models';
import { JsonObject } from '@q10283245/chery-vehicle-sdk';

export class VehicleService {
  private client: CheryClient;
  private store: SecureStore;
  pending?: CommandTicket;
  private active: boolean = false;
  constructor(config: Config, store: SecureStore = new SecureStore(), transport?: HTTPTransport) {
    this.store = store;
    let saved = store.load('ticket');
    if (saved) {
      let t = JSON.parse(saved) as CommandTicket;
      if (!/^[A-HJ-NPR-Z0-9]{17}$/.test(t.vin) || !t.seq || !t.action) { throw new CheryError('protocol'); }
      this.pending = new CommandTicket(t.vin, t.seq, t.action, t.accepted);
    }
    this.client = new CheryClient(config, transport, 20000, (ticket: CommandTicket): void => {
      this.store.save('ticket', JSON.stringify(ticket)); this.pending = ticket;
    });
  }
  restore(): boolean {
    let saved = this.store.load('session'); if (!saved) { return false; }
    let session = Session.fromJson(saved); this.client.importSession(session); return !!text(session.app['accessToken']);
  }
  private async operation<T>(work: () => Promise<T>): Promise<T> {
    if (this.active) { throw new CheryError('busy'); }
    this.active = true;
    try { let v = await work(); this.store.save('session', this.client.exportSession().toJson()); return v; }
    catch (e) { try { this.store.save('session', this.client.exportSession().toJson()); } catch (_) {} throw e as Error; }
    finally { this.active = false; }
  }
  async login(phone: string, value: string, sms: boolean): Promise<void> {
    await this.operation<void>(async (): Promise<void> => {
      if (sms) { await this.client.loginSms(phone, value); } else { await this.client.login(phone, value); }
    });
  }
  async sendSMS(phone: string): Promise<void> {
    if (this.active) { throw new CheryError('busy'); } this.active = true;
    try { await this.client.sendSmsCode(phone); } finally { this.active = false; }
  }
  async vehicles(): Promise<Vehicle[]> { return await this.operation<Vehicle[]>(async (): Promise<Vehicle[]> => (await this.client.vehicles()).map((j: JsonObject) => new Vehicle(j))); }
  async state(vin: string): Promise<Snapshot> { return await this.operation<Snapshot>(async (): Promise<Snapshot> => new Snapshot(await this.client.state(vin))); }
  async location(vin: string): Promise<Coordinate> {
    return await this.operation<Coordinate>(async (): Promise<Coordinate> => new Coordinate(await this.client.query('/asd/v1/vehicle/location', {}, vin) as JsonObject, vin));
  }
  async submit(action: Action, vin: string, temperature: number, minutes: number): Promise<void> {
    if (this.pending) { throw new CheryError('busy'); }
    if (!Number.isInteger(temperature) || temperature < 16 || temperature > 30 || !Number.isInteger(minutes) || minutes < 5 || minutes > 30) { throw new CheryError('invalidInput'); }
    try {
      await this.operation<CommandTicket>(async (): Promise<CommandTicket> => {
        switch (action.id) {
          case 'lock': return await this.client.lock(vin);
          case 'unlock': return await this.client.unlock(vin, true);
          case 'engineStart': return await this.client.startEngine(15, vin);
          case 'engineStop': return await this.client.stopEngine(vin, true);
          case 'windowClose': return await this.client.controlWindows('close', vin);
          case 'windowOpen': return await this.client.controlWindows('open', vin);
          case 'windowVent': return await this.client.controlWindows('vent', vin);
          case 'tailgateOpen': return await this.client.controlTailgate('open', vin, true);
          case 'tailgateClose': return await this.client.controlTailgate('close', vin, true);
          case 'findCar': return await this.client.submitUnverified('find_car', {}, vin, true);
          case 'airOn': return await this.client.submitUnverified('air', { 'airControlType': '1', 'temperature': String(temperature), 'times': String(minutes) }, vin, true);
          case 'airOff': return await this.client.submitUnverified('air', { 'airControlType': '0' }, vin, true);
          default: throw new CheryError('invalidInput');
        }
      });
    } catch (e) {
      let c = e as CheryError;
      if (c.kind === 'business' || c.kind === 'authentication' || (c.kind === 'http' && Number(c.code) < 500)) { this.clearTicket(); }
      // Other errors leave the pre-send journal intact, including storage failures after acceptance.
      throw e as Error;
    }
  }
  private clearTicket(): void { this.store.clear('ticket'); this.pending = undefined; }
  async receipt(wait: boolean): Promise<CommandResult> {
    let ticket = this.pending; if (!ticket) { throw new CheryError('invalidInput'); }
    let r = await this.operation<CommandResult>(async (): Promise<CommandResult> => wait ? await this.client.waitForCommand(ticket) : await this.client.commandResult(ticket));
    if (r.status === 'success' || r.status === 'failed') { this.clearTicket(); } return r;
  }
  logout(): void {
    if (this.active) { throw new CheryError('busy'); }
    this.store.clear('session'); this.client.clearSession(); // Keep unresolved tickets across accounts and restarts.
  }
}
