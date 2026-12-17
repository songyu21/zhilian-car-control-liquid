package io.github.cherycontrol

import android.app.Activity
import android.os.Bundle
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Intent
import android.net.Uri
import android.text.InputFilter
import android.text.InputType
import android.text.TextWatcher
import android.text.Editable
import android.graphics.Typeface
import android.view.Gravity
import android.view.View
import android.view.inputmethod.InputMethodManager
import android.widget.*
import java.util.concurrent.Executors

class EngineeringPasswordActivity: Activity() {
 private val ui by lazy {UiKit(this)}
 private val worker=Executors.newSingleThreadExecutor()
 private lateinit var vin: EditText
 private lateinit var random: EditText
 private lateinit var version: Spinner
 private lateinit var calculate: TextView
 private lateinit var result: TextView
 private lateinit var message: TextView
 private lateinit var copy: TextView
 private var busy=false
 private var password=""
 override fun onCreate(state: Bundle?) {
  super.onCreate(state)
  val body=ui.column().apply {setPadding(ui.dp(22),ui.dp(16),ui.dp(22),ui.dp(28))}
  val scroll=ScrollView(this).apply {isFillViewport=true;setBackgroundColor(ui.bg);addView(body)}
  setContentView(scroll);ui.fitSystemBars(this,scroll)
  val header=ui.row();header.addView(ui.iconButton(R.drawable.ic_back,"返回我的") {finish()});ui.gap(header,14);ui.weighted(header,ui.text("工程模式密码计算器",21f,ui.white,true));body.addView(header);ui.space(body,24)
  ui.label(body,"输入信息，获取工程密码",24f,ui.white,true);ui.space(body,8)
  ui.label(body,"填写车机显示的随机码，并选择对应版本。",14f,ui.secondary);ui.space(body,22)
  val form=ui.panel(18)
  fun field(title: String,hint: String,type: Int,length: Int): EditText {
   ui.label(form,title,13f,ui.secondary,true);ui.space(form,8)
   return EditText(this).apply {this.hint=hint;inputType=type;setSingleLine();textSize=17f;setTextColor(ui.white);setHintTextColor(ui.secondary);setPadding(ui.dp(12),ui.dp(14),ui.dp(12),ui.dp(14));background=ui.shape(ui.bg,12);filters=arrayOf(InputFilter.LengthFilter(length));isSaveEnabled=false;contentDescription=title;form.addView(this,LinearLayout.LayoutParams(-1,-2))}
  }
  vin=field("车辆 VIN","17位车辆识别码",InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_CAP_CHARACTERS,17).apply {filters=arrayOf(InputFilter.AllCaps(),InputFilter.LengthFilter(17));setText(state?.getString("vin") ?: intent.getStringExtra("vin").orEmpty())}
  ui.space(form,18)
  random=field("随机码","输入车机屏幕上的数字",InputType.TYPE_CLASS_NUMBER,16).apply {setText(state?.getString("random").orEmpty())}
  ui.space(form,18);ui.label(form,"车机版本",13f,ui.secondary,true);ui.space(form,8)
  version=Spinner(this).apply {background=ui.shape(ui.bg,12);contentDescription="车机版本";minimumHeight=ui.dp(52);adapter=object: ArrayAdapter<String>(this@EngineeringPasswordActivity,android.R.layout.simple_spinner_item,EngineeringPassword.versions.keys.toList()) {
   override fun getView(position: Int,convertView: View?,parent: android.view.ViewGroup)=super.getView(position,convertView,parent).apply {(this as TextView).setTextColor(ui.white);setPadding(ui.dp(14),ui.dp(12),ui.dp(14),ui.dp(12));textSize=17f;val arrow=getDrawable(R.drawable.ic_chevron)?.mutate();arrow?.setTint(ui.secondary);setCompoundDrawablesWithIntrinsicBounds(null,null,arrow,null)}
   override fun getDropDownView(position: Int,convertView: View?,parent: android.view.ViewGroup)=super.getDropDownView(position,convertView,parent).apply {(this as TextView).setTextColor(ui.white);setBackgroundColor(ui.card);setPadding(ui.dp(16),ui.dp(16),ui.dp(16),ui.dp(16))}
  };setSelection((state?.getInt("version") ?: 0).coerceIn(0,3));form.addView(this,LinearLayout.LayoutParams(-1,-2))}
  body.addView(form);ui.space(body,12)
  ui.label(body,"点击计算会将 VIN、随机码和所选版本发送至计算服务 api.jaecoo-apps.store。",12f,ui.secondary);ui.space(body,16)
  calculate=ui.action("计算密码",true) {calculate()};body.addView(calculate);ui.space(body,20)
  val output=ui.panel(20,color=ui.accentSurface)
  ui.label(output,"计算结果",13f,ui.secondary,true);ui.space(output,14)
  result=ui.label(output,"等待计算",27f,ui.white,true).apply {typeface=Typeface.MONOSPACE;setTextIsSelectable(true)}
  ui.space(output,10);message=ui.label(output,"计算后可一键复制密码。",13f,ui.secondary)
  ui.space(output,16);copy=ui.action("复制密码") {(getSystemService(CLIPBOARD_SERVICE) as ClipboardManager).setPrimaryClip(ClipData.newPlainText("工程模式密码",password));Toast.makeText(this,"密码已复制",Toast.LENGTH_SHORT).show()};output.addView(copy);body.addView(output)
  val watcher=object: TextWatcher {override fun beforeTextChanged(s: CharSequence?,start: Int,count: Int,after: Int){};override fun onTextChanged(s: CharSequence?,start: Int,before: Int,count: Int) {vin.error=null;random.error=null;clearResult()};override fun afterTextChanged(s: Editable?) {}}
  vin.addTextChangedListener(watcher);random.addTextChangedListener(watcher)
  version.onItemSelectedListener=object: AdapterView.OnItemSelectedListener {override fun onNothingSelected(parent: AdapterView<*>?){};override fun onItemSelected(parent: AdapterView<*>?,view: View?,position: Int,id: Long) {clearResult()}}
  ui.space(body,28)
  val footer=ui.column().apply {gravity=Gravity.CENTER;setPadding(0,ui.dp(12),0,0)}
  ui.label(footer,"技术支持",12f,ui.secondary).gravity=Gravity.CENTER
  footer.addView(ui.action("drive-smart.app · 使用指南") {runCatching {startActivity(Intent(Intent.ACTION_VIEW,Uri.parse(EngineeringPassword.GUIDE)))}.onFailure {Toast.makeText(this,"未找到可用浏览器",Toast.LENGTH_SHORT).show()}})
  body.addView(footer);clearResult()
 }
 private fun clearResult() {password="";if(::result.isInitialized) {result.text="等待计算";message.text="计算后可一键复制密码。";message.setTextColor(ui.secondary);copy.isEnabled=false;copy.alpha=.4f}}
 private fun calculate() {
  if(busy)return
  val input=runCatching {EngineeringPassword.input(vin.text.toString(),random.text.toString(),EngineeringPassword.versions.values.elementAt(version.selectedItemPosition))}.getOrElse {message.text=it.message;message.setTextColor(ui.orange);if(it.message?.contains("VIN")==true) {vin.error=it.message;vin.requestFocus()} else {random.error=it.message;random.requestFocus()};return}
  (getSystemService(INPUT_METHOD_SERVICE) as InputMethodManager).hideSoftInputFromWindow(random.windowToken,0)
  clearResult();busy=true;controls();result.text="计算中…";message.text="正在请求计算服务"
  worker.execute {
   val response=runCatching {EngineeringPassword.fetch(input)}
   runOnUiThread {if(!isDestroyed && !isFinishing) {busy=false;controls();response.fold({password=it;result.text=it;message.text="已生成 · ${EngineeringPassword.versions.keys.elementAt(version.selectedItemPosition)}";message.setTextColor(ui.mint);copy.isEnabled=true;copy.alpha=1f},{result.text="计算失败";message.text=if(it is IllegalStateException)it.message else "连接计算服务失败，请检查网络后重试";message.setTextColor(ui.orange)})}}
  }
 }
 private fun controls() {vin.isEnabled=!busy;random.isEnabled=!busy;version.isEnabled=!busy;calculate.isEnabled=!busy;calculate.alpha=if(busy).5f else 1f;calculate.text=if(busy)"正在计算…" else "计算密码"}
 override fun onSaveInstanceState(out: Bundle) {out.putString("vin",vin.text.toString());out.putString("random",random.text.toString());out.putInt("version",version.selectedItemPosition);super.onSaveInstanceState(out)}
 override fun onDestroy() {worker.shutdownNow();super.onDestroy()}
}
