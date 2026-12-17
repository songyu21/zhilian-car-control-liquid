import { webview } from '@kit.ArkWeb';
import { JsonObject } from './Protocol';
import { SliderSession } from './SliderSession';

class SliderBridge {
  callback:(message:string)=>void;
  constructor(callback:(message:string)=>void){this.callback=callback;}
  postMessage(message:string):void {this.callback(message);}
}

/** Manual official slider UI. Host removes it after onResult; no SMS is sent here. API 12+. */
@Component
export struct SliderCaptchaView {
  @Require @Prop session:SliderSession;
  useOfficialPage:boolean=false;
  private localSource:string='resource://rawfile/chery_slider.html';
  private page:JsonObject={};
  private bootstrap:string='';
  onResult:(session:SliderSession|null,error:string)=>void=()=>{};
  private controller:webview.WebviewController=new webview.WebviewController();
  private bridge:SliderBridge=new SliderBridge((message:string)=>this.receive(message));
  private finished:boolean=false;
  private timer:number=-1;
  private permission:string='{"javascriptProxyPermission":{"urlPermissionList":[{"scheme":"https","host":"hybrid-sapp.chery.cn","port":"","path":"/pages/switch/indexTX"}]}}';
  aboutToAppear():void {if(!this.useOfficialPage){try{this.page=this.session.prepareLightweight(this.localSource);this.bootstrap=this.page['bootstrap_script'] as string;this.permission='{"javascriptProxyPermission":{"urlPermissionList":[{"scheme":"resource","host":"rawfile","port":"","path":""}]}}';}catch{this.finish(false,'验证页面初始化失败');return;}}this.timer=setTimeout(()=>this.finish(false,'验证超时'),300000);}
  aboutToDisappear():void {if(!this.finished){this.finish(false,'已取消验证');}this.cleanup();}
  private cleanup():void {if(this.timer!==-1){clearTimeout(this.timer);this.timer=-1;}try{this.controller.stop();this.controller.deleteJavaScriptRegister('spBridge');}catch{}}
  private finish(ok:boolean,error:string):void {if(this.finished){return;}this.finished=true;if(!ok){this.session.cancel();}this.cleanup();this.onResult(ok?this.session:null,error);}
  private receive(message:string):void {
    if(this.finished){return;}
    try {
      // Read caller frame synchronously inside the proxy callback, not from page lifecycle events.
      const source=this.controller.getLastJavascriptProxyCallingFrameUrl();
      const result=this.session.acceptMessage(message,source);
      if(result==='verified'){this.finish(true,'');}else if(result==='cancelled'){this.finish(false,'已取消验证');}
    }catch {this.finish(false,'验证结果无效，请重新验证');}
  }
  build(){
    Column(){
      Row(){
        Column({space:4}){
          Text('安全验证').fontSize(18).fontWeight(FontWeight.Medium).fontColor($r('sys.color.ohos_id_color_text_primary'))
          Text('完成验证后继续').fontSize(12).fontColor($r('sys.color.ohos_id_color_text_secondary'))
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        Button('×').width(44).height(44).fontSize(24).fontColor($r('sys.color.ohos_id_color_text_secondary'))
          .backgroundColor($r('sys.color.ohos_id_color_component_normal')).borderRadius(22)
          .accessibilityText('取消验证').onClick(()=>this.finish(false,'已取消验证'))
      }.width('100%').padding({left:24,right:16,top:12,bottom:12})
      Web({src:this.useOfficialPage ? this.session.descriptor()['url'] as string : $rawfile('chery_slider.html'),controller:this.controller})
        .javaScriptOnDocumentStart([{script:this.bootstrap,scriptRules:['*']}])
        .javaScriptAccess(true).domStorageAccess(true).fileAccess(false)
        .mixedMode(MixedMode.None).multiWindowAccess(false)
        .javaScriptProxy({object:this.bridge,name:'spBridge',methodList:['postMessage'],controller:this.controller,permission:this.permission})
        .onLoadIntercept((event:OnLoadInterceptEvent)=>{const u=event.data.getRequestUrl();if(event.data.isMainFrame()){if(!this.useOfficialPage){return u!==this.localSource;}return !/^https:\/\/hybrid-sapp\.chery\.cn(?::443)?\/pages\/switch\/indexTX(?:[?#].*)?$/.test(u);}return !/^https:\/\//.test(u);})
        .onErrorReceive((event:OnErrorReceiveEvent)=>{if(event.request.isMainFrame()){this.finish(false,'验证页面加载失败');}})
        .layoutWeight(1).width('100%')
    }.width('100%').height('100%').backgroundColor($r('sys.color.ohos_id_color_background')).borderRadius(28).clip(true)
  }
}
