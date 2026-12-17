package io.github.cheryvehiclesdk
import org.json.JSONObject
import java.net.URI
/** Explicit private HTTPS helper, never given phone numbers or app tokens. */
class CaptchaSolver(baseURL:String,private val token:String,private val transport:HTTPTransport=NativeHTTPTransport()) {
 private val endpoint:String
 init {val u=URI(baseURL);require(u.scheme=="https"&&!u.host.isNullOrEmpty()&&(u.port==-1||u.port in 1..65535)&&u.rawUserInfo==null&&u.rawQuery==null&&u.rawFragment==null&&!baseURL.any{it.isWhitespace()}&&token.isNotEmpty()&&token.all{it.code in 33..126});endpoint=baseURL.trimEnd('/')+"/v1/captcha/solve"}
 override fun toString()="CaptchaSolver([redacted])"
 fun solve(phone:String):CaptchaTicket {
  require(phone.matches(Regex("[0-9]{11}")));val start=System.nanoTime()
  val r=transport.request("POST",endpoint,mapOf("Authorization" to "Bearer $token","Content-Type" to "application/json"),"{}",30000)
  require(r.status==200&&r.body.toByteArray(Charsets.UTF_8).size<=65536){"CAPTCHA helper rejected request"}
  val root=JSONObject(r.body);require(root.opt("status") is Number&&root.getDouble("status")==200.0){"Invalid CAPTCHA helper response"}
  return CaptchaTicket(phone,root.getJSONObject("data"),start)
 }
}
class CaptchaTicket internal constructor(private val phone:String,value:JSONObject,private val started:Long) {
 private var proof:JSONObject?=JSONObject(value.toString())
 init {val p=proof!!;require(p.opt("platform") is Number&&p.getDouble("platform")==4.0)
  for((k,n) in mapOf("ticket" to 16384,"randstr" to 1024)){val v=p.opt(k);require(v is String&&v.isNotEmpty()&&v.toByteArray(Charsets.UTF_8).size<=n&&!v.any{it.code<33||it.code==127})}
  require(!p.getString("ticket").startsWith("terror_")&&!p.getString("ticket").startsWith("trerror_"))
  for(k in listOf("ret","errorCode")){require(!p.has(k)||(p.opt(k) is Number&&p.getDouble(k)==0.0))}
  for((k,v) in mapOf("appkey" to SliderSession.APPKEY,"scene" to SliderSession.SCENE)){require(!p.has(k)||p.opt(k)==v);p.put(k,v)}
  require(p.toString().toByteArray(Charsets.UTF_8).size<=32768)
 }
 override fun toString()="CaptchaTicket([redacted])"
 @Synchronized fun consume(phone:String):JSONObject {check(phone==this.phone&&System.nanoTime()-started<120000000000L&&proof!=null){"CAPTCHA ticket expired, consumed or bound to another phone"};val p=proof!!;proof=null;return p}
}
