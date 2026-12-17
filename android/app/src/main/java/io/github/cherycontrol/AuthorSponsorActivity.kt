package io.github.cherycontrol

import android.app.Activity
import android.app.AlertDialog
import android.os.Bundle
import android.content.Intent
import android.content.ClipData
import android.graphics.BitmapFactory
import android.graphics.Color
import android.net.Uri
import android.widget.*
import android.view.View
import android.view.WindowInsets
import java.util.concurrent.Executors

class AuthorSponsorActivity: Activity() {
    private var method = "wechat"
    private var savingMethod: String? = null
    private lateinit var image: ImageView
    private val mint = Color.rgb(124,232,198)
    private fun dp(n: Int) = (n*resources.displayMetrics.density).toInt()
    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        method = state?.getString("method") ?: "wechat"
        savingMethod = state?.getString("savingMethod")
        val ui=UiKit(this)
        val layout=ui.column().apply {setPadding(dp(22),dp(16),dp(22),dp(28))}
        val scroll=ScrollView(this).apply {setBackgroundColor(ui.bg);addView(layout)}
        setContentView(scroll);ui.fitSystemBars(this,scroll)
        fun label(value: String,size: Float=16f) {ui.label(layout,value,size,if(size>20) ui.white else ui.secondary,size>20).apply {gravity=android.view.Gravity.CENTER};ui.space(layout,14)}
        fun button(value: String,click: ()->Unit) {layout.addView(ui.action(value,value=="保存收款码",click=click));ui.space(layout,10)}
        val header=ui.row();header.addView(ui.iconButton(R.drawable.ic_back,"返回设置") {finish()});ui.gap(header,14);header.addView(ui.text("支持作者",23f,ui.white,true));layout.addView(header);ui.space(layout,28)
        label("请我喝杯咖啡",28f);label("支持作者继续开发和维护")
        val methods=ui.row().apply {background=ui.shape(ui.card,14);setPadding(dp(4),dp(4),dp(4),dp(4))}
        val wechat=ui.text("微信",15f,ui.white,true).apply {gravity=android.view.Gravity.CENTER;minHeight=dp(44)}
        val alipay=ui.text("支付宝",15f,ui.white,true).apply {gravity=android.view.Gravity.CENTER;minHeight=dp(44)}
        fun tabs() {
            wechat.isSelected=method=="wechat";alipay.isSelected=method=="alipay"
            wechat.background=ui.shape(if(method=="wechat") 0xFF3B4242.toInt() else ui.card,11)
            alipay.background=ui.shape(if(method=="alipay") 0xFF3B4242.toInt() else ui.card,11)
        }
        wechat.setOnClickListener {method="wechat";tabs();showImage()};alipay.setOnClickListener {method="alipay";tabs();showImage()}
        ui.weighted(methods,wechat);ui.weighted(methods,alipay);tabs();layout.addView(methods);ui.space(layout,20)
        image=ImageView(this).apply {adjustViewBounds=true;scaleType=ImageView.ScaleType.FIT_CENTER;clipToOutline=true;background=ui.shape(android.graphics.Color.WHITE,20)}
        layout.addView(image,LinearLayout.LayoutParams(-1,-2));showImage();ui.space(layout,16);label("收款人：晚风（*威）")
        button("保存收款码") {
            savingMethod=method
            try { startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE); type="image/jpeg"; putExtra(Intent.EXTRA_TITLE,"赞助-${if(method=="wechat") "微信" else "支付宝"}.jpg")
            },100) } catch(_: android.content.ActivityNotFoundException) { savingMethod=null; failure("未找到文件保存应用") }
        }
        button("分享收款码") {
            val uri=Uri.parse("content://$packageName.sponsor/$method.jpg")
            try { startActivity(Intent.createChooser(Intent(Intent.ACTION_SEND).apply {
                type="image/jpeg"; putExtra(Intent.EXTRA_STREAM,uri); clipData=ClipData.newRawUri("收款码",uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            },"保存或分享收款码")) } catch(_: android.content.ActivityNotFoundException) { failure("未找到可用的分享应用") }
        }
        label("完全自愿，金额随心，不影响任何功能使用。",14f)
        button("查看赞助公示") {startActivity(Intent(this,SupporterBoardActivity::class.java))}
        button("查看 GitHub 赞助说明") { AuthorSupport.open(this,AuthorSupport.SOURCE) }
    }
    private fun showImage() {
        image.setImageBitmap(assets.open("sponsor/$method.jpg").use { BitmapFactory.decodeStream(it) })
        image.contentDescription="${if(method=="wechat") "微信" else "支付宝"}赞助收款码，收款人晚风"
    }
    override fun onSaveInstanceState(out: Bundle) { out.putString("method",method); out.putString("savingMethod",savingMethod); super.onSaveInstanceState(out) }
    @Deprecated("Legacy activity result API")
    override fun onActivityResult(requestCode: Int,resultCode: Int,data: Intent?) {
        super.onActivityResult(requestCode,resultCode,data)
        if(requestCode != 100) return
        val selected=savingMethod; savingMethod=null
        val uri=data?.data
        if(resultCode != RESULT_OK || selected == null || uri == null) return
        val executor=Executors.newSingleThreadExecutor()
        executor.execute {
            val saved=runCatching {
                val output=contentResolver.openOutputStream(uri) ?: error("Cannot open destination")
                output.use { dest -> assets.open("sponsor/$selected.jpg").use { it.copyTo(dest) } }
            }.isSuccess
            runOnUiThread { if(!isDestroyed && !isFinishing) { if(saved) Toast.makeText(this,"收款码已保存",Toast.LENGTH_SHORT).show() else failure("保存失败，请重新选择保存位置") } }
        }
        executor.shutdown()
    }
    private fun failure(message: String) { AlertDialog.Builder(this).setTitle("提示").setMessage(message).setPositiveButton("知道了",null).show() }
}
