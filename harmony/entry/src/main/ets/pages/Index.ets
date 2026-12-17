import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { preferences } from '@kit.ArkData';
import { Config, CheryError } from '@q10283245/chery-vehicle-sdk';
import { AuthorSupport } from '../core/AuthorSupport';
import { VehicleService } from '../core/VehicleService';
import { Vehicle, Snapshot, Action, ACTIONS, errorMessage } from '../core/Models';

const BG: string = '#0E1213';
const CARD: string = '#1C2323';
const MINT: string = '#9EF0B5';

@Entry
@Component
struct Index {
  @State private ready: boolean = false;
  @State private loggedIn: boolean = false;
  @State private busy: boolean = false;
  @State private phone: string = '';
  @State private secret: string = '';
  @State private sms: boolean = true;
  @State private cars: Vehicle[] = [];
  @State private selected: number = -1;
  @State private snapshot: Snapshot = new Snapshot();
  @State private banner: string = '';
  @State private pending: boolean = false;
  @State private temperature: number = 24;
  @State private minutes: number = 10;
  @State private cooldown: number = 0;
  @State private settings: boolean = false;
  @State private sponsor: boolean = false;
  @State private alipay: boolean = false;
  @State private freeNotice: boolean = false;
  @State private confirmAllActions: boolean = false;
  @StorageLink('foregroundTick') @Watch('onForeground') private foregroundTick: number = 0;
  private service?: VehicleService;
  private prefs?: preferences.Preferences;
  private cooldownUntil: number = 0;
  private timer: number = -1;
  private refreshQueued: boolean = false;
  private lastRefresh: number = 0;
  private climates: Map<string, number[]> = new Map();

  aboutToAppear(): void { this.initialize(); }
  aboutToDisappear(): void { if (this.timer !== -1) { clearInterval(this.timer); } }
  private context(): common.UIAbilityContext { return this.getUIContext().getHostContext() as common.UIAbilityContext; }
  private async initialize(): Promise<void> {
    if (this.busy) { return; }
    if (this.timer !== -1) { clearInterval(this.timer); this.timer = -1; }
    this.busy = true;
    try {
      this.prefs = await preferences.getPreferences(this.context(), { name: 'chery_settings' });
      this.freeNotice = !Boolean(await this.prefs.get('freeNoticeAcknowledged.v1', false));
      this.confirmAllActions = Boolean(await this.prefs.get('confirmAllActions', false));
      this.cooldownUntil = Number(await this.prefs.get('smsUntil', 0));
      this.tick(); this.timer = setInterval(() => this.tick(), 1000);
      let bytes = await this.context().resourceManager.getRawFileContent('chery_protocol_defaults.json');
      this.service = new VehicleService(Config.fromJson(new util.TextDecoder().decodeWithStream(bytes)));
      this.loggedIn = this.service.restore(); this.ready = true; this.syncTicket();
      if (this.loggedIn) { await this.loadVehicles(); }
    } catch (e) { this.banner = errorMessage(e as Error); }
    finally { this.busy = false; }
  }
  private tick(): void { this.cooldown = Math.max(0, Math.min(60, Math.ceil((this.cooldownUntil - Date.now()) / 1000))); }
  private syncTicket(): void {
    this.pending = this.service?.pending !== undefined;
    if (this.pending) { this.banner = '有未确认指令 · VIN 尾号 ' + this.service?.pending?.vin.slice(-4) + '，请查询原回执'; }
  }
  private async run(work: () => Promise<void>): Promise<void> {
    if (this.busy || !this.ready) { return; } this.busy = true;
    try { await work(); } catch (e) { this.banner = errorMessage(e as Error); }
    finally {
      this.syncTicket(); this.busy = false;
      if (this.refreshQueued) { this.refreshQueued = false; this.refresh(); }
    }
  }
  private onForeground(): void {
    if (!this.loggedIn) { return; }
    if (this.busy) { this.refreshQueued = true; } else { this.refresh(); }
  }
  private async loadVehicles(): Promise<void> {
    if (!this.service) { return; }
    let vin = this.selected >= 0 ? this.cars[this.selected].vin : '';
    this.cars = await this.service.vehicles(); this.selected = this.cars.findIndex((v: Vehicle) => v.vin === vin);
    if (this.selected < 0 && this.cars.length === 1) { this.selected = 0; }
    this.snapshot = new Snapshot();
    if (!this.cars.length) { this.banner = '当前账号下暂无绑定车辆'; }
    await this.loadState();
  }
  private async loadState(): Promise<void> {
    if (this.selected < 0 || !this.service) { return; }
    let car = this.cars[this.selected];
    if (car.platform !== '0') { this.banner = '当前车辆平台暂不支持远程控制'; return; }
    this.snapshot = await this.service.state(car.vin); this.lastRefresh = Date.now();
  }
  private refresh(): void {
    if (!this.loggedIn) { return; }
    if (Date.now() - this.lastRefresh < 500) { return; }
    this.run(async (): Promise<void> => { await this.loadVehicles(); });
  }
  private choose(index: number): void {
    this.run(async (): Promise<void> => {
      this.selected = index; this.snapshot = new Snapshot();
      let climate = this.climates.get(this.cars[index].vin);
      this.temperature = climate ? climate[0] : 24; this.minutes = climate ? climate[1] : 10;
      await this.loadState();
    });
  }
  private sendSMS(): void {
    if (this.cooldown > 0 || !/^[0-9]{11}$/.test(this.phone)) { return; }
    this.run(async (): Promise<void> => {
      // Persist before transport; an interrupted response may hide an accepted SMS.
      this.cooldownUntil = Date.now() + 60000;
      if (!this.prefs) { throw new Error('preferences unavailable'); }
      await this.prefs.put('smsUntil', this.cooldownUntil); await this.prefs.flush(); this.tick();
      try { await this.service?.sendSMS(this.phone); this.banner = '验证码请求已受理，请查收短信'; }
      catch (e) {
        let c = e as CheryError;
        if (c.kind === 'business' && c.code !== '429' || c.kind === 'invalidInput' || c.kind === 'http' && Number(c.code) < 500 && c.code !== '429') {
          this.cooldownUntil = 0; await this.prefs.put('smsUntil', 0); await this.prefs.flush(); this.tick(); throw e as Error;
        }
        this.banner = '发送结果未确认，短信可能已发出，请等待倒计时结束。短信不会自动重发。';
      }
    });
  }
  private login(): void {
    if (!/^[0-9]{11}$/.test(this.phone) || !this.secret.trim() || (this.sms && this.secret.length < 4)) { this.banner = '请输入 11 位手机号和有效凭证'; return; }
    this.run(async (): Promise<void> => {
      await this.service?.login(this.phone, this.secret, this.sms);
      this.secret = ''; this.loggedIn = true; this.cars = []; this.selected = -1; this.banner = ''; await this.loadVehicles();
    });
  }
  private async acknowledgeFreeNotice(): Promise<void> {
    if (!this.prefs || this.busy) { return; }
    try {
      await this.prefs.put('freeNoticeAcknowledged.v1', true); await this.prefs.flush(); this.freeNotice = false;
    } catch (_) { this.banner = '暂时无法保存确认状态，请重试'; }
  }
  private async setConfirmation(value: boolean): Promise<void> {
    if (!this.prefs || this.busy) { return; }
    try {
      await this.prefs.put('confirmAllActions', value); await this.prefs.flush(); this.confirmAllActions = value;
    } catch (_) { this.banner = '暂时无法保存设置，请重试'; }
  }
  private async openAuthor(): Promise<void> {
    try { await AuthorSupport.open(this.context()); }
    catch (_) {
      this.getUIContext().showAlertDialog({ title: '暂时无法打开主页', message: '可以复制链接，在抖音或浏览器中打开。',
        primaryButton: { value: '取消', action: () => {} }, secondaryButton: { value: '复制链接', action: () => {
          AuthorSupport.copyLink().catch(() => { this.banner = '复制失败，请重试'; });
        } } });
    }
  }
  private confirm(action: Action): void {
    if (this.busy || this.pending || this.selected < 0) { return; }
    let car = this.cars[this.selected]; let temp = this.temperature; let duration = this.minutes;
    if (!this.confirmAllActions) { this.execute(action, car, temp, duration); return; }
    let hint = '将向 ' + car.name + '（' + car.vin.slice(-4) + '）发送「' + action.title + '」指令。';
    if (action.id === 'engineStart') { hint += '\n启动 15 分钟，请确认车辆停在室外通风且安全的位置。'; }
    if (action.id === 'tailgateOpen') { hint += '\n请确认车后方有足够空间。'; }
    if (action.id === 'airOn') { hint += '\n温度 ' + temp + '℃，运行 ' + duration + ' 分钟。'; }
    this.getUIContext().showAlertDialog({ title: action.title, message: hint,
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: { value: '确认发送', action: () => {
        if (this.selected < 0 || this.cars[this.selected].vin !== car.vin) { return; }
        this.execute(action, car, temp, duration);
      } }
    });
  }
  private execute(action: Action, car: Vehicle, temp: number, duration: number): void {
    if (this.busy || this.pending || this.selected < 0 || this.cars[this.selected].vin !== car.vin) { return; }
    this.run(async (): Promise<void> => {
      this.banner = '正在发送「' + action.title + '」…';
      await this.service?.submit(action, car.vin, temp, duration); this.pending = true;
      this.banner = '已受理，等待车辆最终回执…';
      let result = await this.service?.receipt(true);
      if (result?.status === 'success') {
        this.banner = action.title + '成功 · ' + car.vin.slice(-4);
        if (action.id === 'airOn') { this.climates.set(car.vin, [temp, duration]); }
        await this.loadState();
      } else { this.banner = action.title + '执行失败 · ' + car.vin.slice(-4); }
    });
  }
  private queryReceipt(): void {
    this.run(async (): Promise<void> => {
      let result = await this.service?.receipt(false);
      this.banner = result?.status === 'success' ? '原指令执行成功' : result?.status === 'failed' ? '原指令执行失败' : '车辆仍在处理中，可稍后查询';
      if (result?.status === 'success') { await this.loadState(); }
    });
  }
  private locate(): void {
    this.run(async (): Promise<void> => {
      if (this.selected < 0) { return; }
      let coordinate = await this.service?.location(this.cars[this.selected].vin);
      if (coordinate) {
        this.getUIContext().showAlertDialog({ title: '车辆位置', message: '纬度：' + coordinate.latitude + '\n经度：' + coordinate.longitude + '\n坐标来源：车端返回，未转换坐标系。', confirm: { value: '知道了', action: () => {} } });
      }
    });
  }
  @Builder
  private statusItem(title: string, value: string) {
    Column({ space: 8 }) { Text(value).fontSize(21).fontWeight(FontWeight.Bold).fontColor(MINT); Text(title).fontSize(12).fontColor('#A6B1AC'); }.layoutWeight(1)
  }
  @Builder
  private loginPage() {
    Column({ space: 24 }) {
      Image($r('app.media.app_icon')).width(64).height(64).borderRadius(16)
      Text('简单一点，\n随时掌控爱车。').fontSize(36).fontWeight(FontWeight.Bold).fontColor('#FFFFFF').width('100%')
      Text('使用奇瑞账号登录 · 支持 NTSP 平台车辆').fontSize(14).fontColor('#A6B1AC').width('100%')
      Row({ space: 12 }) {
        Button('验证码登录').backgroundColor(this.sms ? MINT : CARD).fontColor(this.sms ? BG : '#FFFFFF').onClick(() => { this.sms = true; this.secret = ''; this.banner = ''; })
        Button('密码登录').backgroundColor(!this.sms ? MINT : CARD).fontColor(!this.sms ? BG : '#FFFFFF').onClick(() => { this.sms = false; this.secret = ''; this.banner = ''; })
      }.enabled(!this.busy)
      TextInput({ placeholder: '11 位手机号', text: this.phone }).type(InputType.PhoneNumber).maxLength(11).onChange((v: string) => { this.phone = v.trim(); this.secret = ''; }).enabled(!this.busy)
      TextInput({ placeholder: this.sms ? '短信验证码（至少 4 位）' : '账号密码', text: this.secret }).type(this.sms ? InputType.Normal : InputType.Password).onChange((v: string) => this.secret = v).enabled(!this.busy)
      if (this.sms) {
        Button(this.cooldown > 0 ? this.cooldown + 's 后重发' : '获取验证码').backgroundColor(CARD).fontColor(MINT).enabled(!this.busy && this.ready && this.cooldown === 0 && /^[0-9]{11}$/.test(this.phone)).onClick(() => this.sendSMS())
      }
      Button(this.busy ? '正在处理…' : '登录').width('100%').height(52).backgroundColor(MINT).fontColor(BG).enabled(this.ready && !this.busy && /^[0-9]{11}$/.test(this.phone) && (this.sms ? this.secret.length >= 4 && !!this.secret.trim() : !!this.secret)).onClick(() => this.login())
      Text('凭证由本机安全存储保护\n智联车控 0.4.3 · HarmonyOS').fontSize(12).fontColor('#A6B1AC').textAlign(TextAlign.Center)
    }.alignItems(HorizontalAlign.Start).padding({ top: 40, bottom: 24 })
  }
  @Builder
  private garagePage() {
    Column({ space: 20 }) {
      Row() {
        Text(this.settings ? '账号与版本' : '我的车库').fontSize(28).fontWeight(FontWeight.Bold).fontColor('#FFFFFF').layoutWeight(1)
        Button(this.settings ? '返回' : '设置').backgroundColor(CARD).fontColor(MINT).enabled(!this.busy).onClick(() => { this.settings = !this.settings; if (!this.settings) { this.refresh(); } })
      }
      if (this.settings) {
        Text('智联车控\n0.4.3（9）· HarmonyOS\n支持 HarmonyOS 6.1.0 及以上').fontColor('#FFFFFF').fontSize(18).lineHeight(30)
        Text('当前版本提供云端车控。解锁、尾门、寻车和空调需具体车型支持。').fontColor('#A6B1AC')
        Row({ space: 12 }) {
          Text('车控前弹窗确认').fontColor('#FFFFFF').layoutWeight(1)
          Toggle({ type: ToggleType.Switch, isOn: this.confirmAllActions }).selectedColor(MINT).enabled(!this.busy).onChange((value: boolean) => { this.setConfirmation(value); })
        }.width('100%')
        Text('关闭后，所有远程车控均可一键直接发送；开启后，每次操作前都会弹窗二次确认。').fontSize(13).fontColor('#A6B1AC')
        Text('支持作者').fontSize(20).fontColor('#FFFFFF').width('100%')
        Button('赞助我').backgroundColor(CARD).fontColor(MINT).onClick(() => this.sponsor = true)
        Button('赏个关注').backgroundColor(CARD).fontColor(MINT).onClick(() => { this.openAuthor(); })
        Button('退出登录').backgroundColor(CARD).fontColor('#FFADAD').enabled(!this.busy).onClick(() => {
          this.run(async (): Promise<void> => { this.service?.logout(); this.loggedIn = false; this.settings = false; this.phone = ''; this.secret = ''; this.cars = []; this.selected = -1; this.snapshot = new Snapshot(); this.banner = ''; });
        })
      } else {
        ForEach(this.cars, (car: Vehicle, index: number) => {
          Button(car.name + ' · ' + car.vin.slice(-4) + (index === this.selected ? '  ✓' : '')).width('100%').backgroundColor(index === this.selected ? MINT : CARD).fontColor(index === this.selected ? BG : '#FFFFFF').enabled(!this.busy).onClick(() => this.choose(index))
        }, (car: Vehicle) => car.vin)
        if (this.selected < 0) { Text(this.cars.length ? '请选择要控制的车辆' : '暂无车辆，请刷新重试').fontColor('#A6B1AC'); }
        if (this.selected >= 0) {
          Row() { this.statusItem('剩余油量 %', this.snapshot.fuel); this.statusItem('续航 km', this.snapshot.range); this.statusItem('里程 km', this.snapshot.odometer); }.padding(24).backgroundColor(CARD).borderRadius(20)
          Column({ space: 12 }) {
            Text('车门 ' + this.snapshot.lock + '   发动机 ' + this.snapshot.engine).fontColor('#FFFFFF')
            Text('空调 ' + this.snapshot.air + '   车窗 ' + this.snapshot.windows).fontColor('#FFFFFF')
            Text('车端更新时间：' + this.snapshot.time).fontSize(12).fontColor('#A6B1AC')
          }.width('100%').padding(20).backgroundColor(CARD).borderRadius(20)
          Row({ space: 12 }) {
            Button('刷新车况').onClick(() => this.refresh()); Button('车辆位置').enabled(this.cars[this.selected].platform === '0').onClick(() => this.locate());
          }.enabled(!this.busy)
          Column({ space: 8 }) {
            Text('舒适座舱').fontSize(20).fontColor('#FFFFFF').width('100%')
            Text('温度 ' + this.temperature + ' ℃ · 时长 ' + this.minutes + ' 分钟').fontColor(MINT)
            Slider({ value: this.temperature, min: 16, max: 30, step: 1 }).selectedColor(MINT).onChange((v: number) => this.temperature = Math.round(v))
            Slider({ value: this.minutes, min: 5, max: 30, step: 1 }).selectedColor(MINT).onChange((v: number) => this.minutes = Math.round(v))
          }.padding(20).backgroundColor(CARD).borderRadius(20).enabled(!this.busy)
          Text('远程控制').fontSize(20).fontColor('#FFFFFF').width('100%')
          Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
            ForEach(ACTIONS, (action: Action) => {
              Button(action.title).width('48%').height(52).margin({ bottom: 12 }).backgroundColor(CARD).fontColor(MINT).enabled(!this.busy && !this.pending && this.cars[this.selected].platform === '0').onClick(() => this.confirm(action))
            }, (action: Action) => action.id)
          }
        }
        if (this.cars.length === 0) { Button('刷新车辆').enabled(!this.busy).onClick(() => this.refresh()); }
      }
    }.width('100%').padding({ top: 20, bottom: 24 })
  }
  @Builder
  private freeNoticePage() {
    Column({ space: 24 }) {
      Image($r('app.media.app_icon')).width(72).height(72).borderRadius(18)
      Text('本 App 完全免费').fontSize(28).fontWeight(FontWeight.Bold).fontColor(MINT)
      Text('如果你付费购买了本 App，请联系商家退款。\n\n如需协助，请联系作者。').fontSize(18).fontColor('#FFFFFF').lineHeight(28).textAlign(TextAlign.Center)
      Button('联系作者（抖音）').backgroundColor(CARD).fontColor(MINT).onClick(() => { this.openAuthor(); })
      Button('我知道了').width('100%').backgroundColor(MINT).fontColor(BG).enabled(!this.busy).onClick(() => { this.acknowledgeFreeNotice(); })
    }.width('100%').padding({ top: 72, bottom: 36 })
  }
  @Builder
  private sponsorPage() {
    Column({ space: 22 }) {
      Button('返回设置').backgroundColor(CARD).fontColor(MINT).onClick(() => { this.sponsor = false; this.refresh(); })
      Text('请我喝杯咖啡').fontSize(28).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
      Text('支持作者继续开发和维护').fontColor('#A6B1AC')
      Row({ space: 12 }) {
        Button('微信').backgroundColor(!this.alipay ? MINT : CARD).fontColor(!this.alipay ? BG : '#FFFFFF').onClick(() => this.alipay = false)
        Button('支付宝').backgroundColor(this.alipay ? MINT : CARD).fontColor(this.alipay ? BG : '#FFFFFF').onClick(() => this.alipay = true)
      }
      if (this.alipay) {
        Image($rawfile('sponsor_alipay.jpg')).width('100%').constraintSize({ maxWidth: 360 }).objectFit(ImageFit.Contain).accessibilityText('支付宝赞助收款码，收款人晚风')
      } else {
        Image($rawfile('sponsor_wechat.jpg')).width('100%').constraintSize({ maxWidth: 360 }).objectFit(ImageFit.Contain).accessibilityText('微信赞助收款码，收款人晚风')
      }
      Text('收款人：晚风（*威）').fontColor('#FFFFFF')
      Button('保存或分享收款码').backgroundColor(MINT).fontColor(BG).onClick(() => {
        AuthorSupport.shareSponsor(this.context(), this.alipay).catch(() => { this.banner = '未完成分享，请重试'; });
      })
      Text('完全自愿，金额随心，不影响任何功能使用。').fontSize(13).fontColor('#A6B1AC').textAlign(TextAlign.Center)
      Button('查看 GitHub 赞助说明').backgroundColor(CARD).fontColor(MINT).onClick(() => {
        AuthorSupport.open(this.context(), 'https://github.com/q10283245/door-companion#-请我喝杯咖啡').catch(() => { this.banner = '暂时无法打开说明链接'; });
      })
    }.padding({ top: 24, bottom: 24 }).width('100%')
  }
  build() {
    Scroll() {
      Column({ space: 18 }) {
        if (this.freeNotice) { this.freeNoticePage(); } else if (this.sponsor && this.loggedIn) { this.sponsorPage(); } else if (this.loggedIn) { this.garagePage(); } else { this.loginPage(); }
        if (this.banner) { Text(this.banner).fontColor(MINT).fontSize(14).width('100%').padding(16).backgroundColor(CARD).borderRadius(12); }
        if (this.pending && this.loggedIn) { Button('查询原指令回执').width('100%').backgroundColor(MINT).fontColor(BG).enabled(!this.busy).onClick(() => this.queryReceipt()); }
        if (!this.ready && !this.busy) { Button('重新初始化').onClick(() => this.initialize()); }
        if (this.busy) { LoadingProgress().width(30).height(30).color(MINT); }
      }.padding(24).width('100%')
    }.backgroundColor(BG).width('100%').height('100%')
  }
}
