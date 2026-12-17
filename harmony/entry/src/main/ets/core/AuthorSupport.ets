import { common } from '@kit.AbilityKit';
import { systemShare } from '@kit.ShareKit';
import { uniformTypeDescriptor } from '@kit.ArkData';
import { fileIo, fileUri } from '@kit.CoreFileKit';
import { pasteboard } from '@kit.BasicServicesKit';

export const AUTHOR_LINK: string = 'https://v.douyin.com/XNEqqYpVl88/';
export class AuthorSupport {
  static async open(context: common.UIAbilityContext, link: string = AUTHOR_LINK): Promise<void> {
    await context.openLink(link);
  }
  static async copyLink(): Promise<void> {
    await pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, AUTHOR_LINK));
  }
  static async shareSponsor(context: common.UIAbilityContext, alipay: boolean): Promise<void> {
    let name = alipay ? 'sponsor_alipay.jpg' : 'sponsor_wechat.jpg';
    let bytes = await context.resourceManager.getRawFileContent(name);
    let path = context.cacheDir + '/' + name;
    let file = fileIo.openSync(path, fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
    try { fileIo.writeSync(file.fd, bytes.buffer); } finally { fileIo.closeSync(file); }
    let shared = new systemShare.SharedData({ utd: uniformTypeDescriptor.UniformDataType.JPEG,
      uri: fileUri.getUriFromPath(path), title: alipay ? '支付宝赞助收款码' : '微信赞助收款码' });
    await new systemShare.ShareController(shared).show(context, {
      selectionMode: systemShare.SelectionMode.SINGLE, previewMode: systemShare.SharePreviewMode.DETAIL
    });
  }
}
