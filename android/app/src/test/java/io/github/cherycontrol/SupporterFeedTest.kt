package io.github.cherycontrol

import org.json.JSONObject
import org.json.JSONArray
import org.junit.Assert.*
import org.junit.Test

class SupporterFeedTest {
 private fun record()=JSONObject().put("id","12345678-1234-1234-1234-123456789012").put("nickname","测试支持者").put("donated_on","2026-11-30").put("amount_cents",1005).put("is_anonymous",true).put("message","感谢")
 private fun json()=JSONObject().put("schema_version",1).put("entries",JSONArray().put(record())).put("total_amount",35.5).put("goal",100).put("notes","测试用途")
 private fun decode(j: JSONObject)=SupporterFeed.decode(j.toString().toByteArray())
 @Test fun amountsAnonymityAndSummary() {val f=decode(json());assertEquals("匿名支持者",f.entries[0].name);assertEquals("¥10.05",f.entries[0].amountText);assertEquals("¥10.05",SupporterFeed.currency(f.total));assertEquals(.1005,f.progress!!,1e-7);assertEquals(.1005,decode(json().put("total_amount",120)).progress!!,0.0)}
 @Test fun hiddenAmountsAndZeroGoal() {val j=json().put("goal",0).put("total_amount",JSONObject.NULL);j.getJSONArray("entries").getJSONObject(0).put("amount_cents",JSONObject.NULL);val f=decode(j);assertNull(f.progress);assertEquals("金额未公开",f.entries[0].amountText)}
 @Test fun rejectMalformedPublicRecords() {
  for(e in listOf(record().put("donated_on","2026-02-30"),record().put("amount_cents",10.1),record().put("amount_cents",0),record().put("nickname"," "),record().put("id","123"),record().put("is_anonymous","true"))) assertThrows(Exception::class.java) {decode(json().put("entries",JSONArray().put(e)))}
  assertThrows(Exception::class.java) {decode(json().put("entries",JSONArray().put(record()).put(record())))}
  for(j in listOf(json().put("schema_version",2),json().put("goal",-1),json().put("notes","x".repeat(2001)))) assertThrows(Exception::class.java) {decode(j)}
  assertThrows(Exception::class.java) {SupporterFeed.decode(ByteArray(SupporterFeed.LIMIT+1))}
 }
 @Test fun publicRecordsSortNewestFirst() {val a=record().put("id","12345678-1234-1234-1234-123456789013").put("donated_on","2026-11-29");val f=decode(json().put("entries",JSONArray().put(a).put(record())));assertEquals("2026-11-30",f.entries[0].date)}
 @Test fun rankingHiddenAndStableTies() {
  val a=record().put("amount_cents",5000)
  val b=record().put("id","12345678-1234-1234-1234-123456789013").put("amount_cents",JSONObject.NULL)
  val c=record().put("id","12345678-1234-1234-1234-123456789014").put("amount_cents",5000)
  val f=decode(json().put("entries",JSONArray().put(b).put(a).put(c)))
  assertEquals(listOf(a.getString("id"),c.getString("id"),b.getString("id")),f.entries.map {it.id})
  assertEquals("¥100.00",SupporterFeed.currency(f.total));assertTrue(f.hasHiddenAmounts);assertEquals(1.0,f.progress!!,0.0)
 }

}
