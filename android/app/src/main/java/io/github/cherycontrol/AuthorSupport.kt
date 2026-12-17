package io.github.cherycontrol

import android.app.Activity
import android.app.AlertDialog
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.net.Uri

object AuthorSupport {
    const val PROFILE = "https://v.douyin.com/XNEqqYpVl88/"
    const val SOURCE = "https://github.com/q10283245/door-companion#-请我喝杯咖啡"
    const val QQ_GROUP = "1083468881"
    const val QQ_GROUP_URL = "mqqapi://card/show_pslcard?src_type=internal&version=1&uin=$QQ_GROUP&card_type=group&source=qrcode"
    fun open(activity: Activity, link: String = PROFILE) {
        try { activity.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(link)).addCategory(Intent.CATEGORY_BROWSABLE)) }
        catch(_: android.content.ActivityNotFoundException) {
            AlertDialog.Builder(activity).setTitle("暂时无法打开链接")
                .setMessage("可以复制链接，在抖音或浏览器中打开。")
                .setPositiveButton("复制链接") { _,_ ->
                    (activity.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager).setPrimaryClip(ClipData.newPlainText("作者链接",link))
                }.setNegativeButton("取消",null).show()
        }
    }
    fun openQQGroup(activity: Activity) {
        try {
            activity.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(QQ_GROUP_URL)))
        } catch(_: Exception) {
            (activity.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager)
                .setPrimaryClip(ClipData.newPlainText("QQ群号", QQ_GROUP))
            AlertDialog.Builder(activity)
                .setTitle("加入交流群")
                .setMessage("未检测到手机 QQ，已自动复制群号 $QQ_GROUP，请在 QQ 中搜索加入。")
                .setPositiveButton("知道了", null)
                .show()
        }
    }
}
