package io.github.cherycontrol

import org.json.JSONObject
import java.math.BigDecimal
import java.math.RoundingMode
import java.time.LocalDate
import java.util.UUID
import java.net.URL
import java.net.HttpURLConnection

internal data class PublicSupporter(val id: String,val name: String,val amountCents: Int?,val date: String,val message: String) {
 val amountText get()=amountCents?.let {"¥"+BigDecimal(it).movePointLeft(2).setScale(2).toPlainString()} ?: "金额未公开"
}
internal data class SupporterFeed(val entries: List<PublicSupporter>,val total: BigDecimal?,val goal: BigDecimal?,val notes: String) {
 val hasHiddenAmounts get()=entries.any {it.amountCents==null}
 val progress: Double? get()=if(total!=null && goal!=null && goal>BigDecimal.ZERO) total.divide(goal,8,RoundingMode.HALF_UP).toDouble().coerceIn(0.0,1.0) else null
 companion object {
  const val URL="https://car.wfsever.cn/reward.json"
  const val LIMIT=524288
  fun currency(amount: BigDecimal?)=amount?.let {"¥"+it.setScale(2,RoundingMode.HALF_UP).toPlainString()} ?: "未公布"
  fun decode(bytes: ByteArray): SupporterFeed {
   require(bytes.size<=LIMIT) {"公示数据过大"}
   val j=JSONObject(bytes.toString(Charsets.UTF_8));require(j.get("schema_version") is Number && j.getDouble("schema_version")==1.0)
   fun amount(key: String): BigDecimal? {
    if(j.isNull(key)) return null
    val raw=j.get(key);require(raw is Number);val n=raw.toString().toBigDecimal();require(n>=BigDecimal.ZERO && n<=BigDecimal("1000000000") && n.stripTrailingZeros().scale()<=2);return n
   }
   fun string(o: JSONObject,key: String): String {val v=o.get(key);require(v is String);return v}
   val a=j.getJSONArray("entries");require(a.length()<=2000)
   val ids=mutableSetOf<String>()
   val entries=(0 until a.length()).map {i->
    val e=a.getJSONObject(i);val id=string(e,"id");require(UUID.fromString(id).toString().equals(id,true) && ids.add(id.lowercase()))
    val name=string(e,"nickname");val date=string(e,"donated_on");val message=string(e,"message");val anon=e.get("is_anonymous");require(anon is Boolean)
    require(name.isNotBlank() && name.length<=30 && message.length<=300 && Regex("[0-9]{4}-[0-9]{2}-[0-9]{2}").matches(date) && LocalDate.parse(date).toString()==date)
    val cents=if(e.isNull("amount_cents")) null else {val raw=e.get("amount_cents");require(raw is Number);val n=raw.toString().toBigDecimal();require(n>=BigDecimal.ONE && n<=BigDecimal("100000000") && n.stripTrailingZeros().scale()<=0);n.intValueExact()}
    PublicSupporter(id,if(anon as Boolean) "匿名支持者" else name,cents,date,message)
   }.sortedWith(compareByDescending<PublicSupporter> {it.amountCents ?: -1}.thenByDescending {it.date})
   val notes=if(j.isNull("notes")) "" else string(j,"notes");require(notes.length<=2000)
   return SupporterFeed(entries,BigDecimal(entries.sumOf { (it.amountCents ?: 0).toLong() }).movePointLeft(2),amount("goal"),notes.trim())
  }
  /** Dedicated anonymous connection: no vehicle client, cookie jar, credentials, redirects or disk cache. */
  fun fetch(): SupporterFeed {
   val c=java.net.URL(URL).openConnection() as HttpURLConnection
   c.instanceFollowRedirects=false;c.useCaches=false;c.connectTimeout=15000;c.readTimeout=15000
   c.setRequestProperty("Accept","application/json");c.setRequestProperty("Cache-Control","no-cache")
   try {
    check(c.responseCode==200) {"暂时无法获取公示记录（HTTP ${c.responseCode}）"}
    require(c.contentLengthLong<=LIMIT) {"公示数据过大"}
    return c.inputStream.use {s->val out=java.io.ByteArrayOutputStream();val b=ByteArray(8192);val deadline=System.nanoTime()+20_000_000_000L;while(true) {check(System.nanoTime()<deadline) {"获取公示超时，请重试"};val n=s.read(b);if(n<0) break;require(out.size()+n<=LIMIT);out.write(b,0,n)};decode(out.toByteArray())}
   } finally {c.disconnect()}
  }
 }
}
