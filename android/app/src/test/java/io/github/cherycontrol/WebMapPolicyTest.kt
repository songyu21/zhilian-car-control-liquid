package io.github.cherycontrol

import org.json.JSONObject
import org.junit.Assert.*
import org.junit.Test

class WebMapPolicyTest {
 private val host="https://car.wfsever.cn/_AMapService"
 @Test fun fixedHttpsDocumentAndStrictResourceBoundaries() {
  assertEquals("https://car.wfsever.cn/chery-map/index.html",WebMapPolicy.document(host))
  assertTrue(WebMapPolicy.trustedDocument(WebMapPolicy.document(host),host))
  assertTrue(WebMapPolicy.csp(host).substringBefore("; style-src").contains(host+"/"))
  for(url in listOf("http://car.wfsever.cn/chery-map/index.html","https://evil.test/chery-map/index.html","https://car.wfsever.cn/chery-map/index.html?vin=private","https://car.wfsever.cn/other","https://user@car.wfsever.cn/chery-map/index.html")) assertFalse(WebMapPolicy.trustedDocument(url,host))
  for(url in listOf("https://webapi.amap.com/maps?v=2.0","https://wprd01.is.autonavi.com/appmaptile","https://car.wfsever.cn/_AMapService/v3/assistant/coordinate/convert","data:image/png;base64,test")) assertTrue(url,WebMapPolicy.resource(url,host))
  for(url in listOf("http://webapi.amap.com/maps","https://amap.com.evil.test/","https://evilamap.com/","file:///data/private","content://private","javascript:alert(1)","https://car.wfsever.cn/reward.json","https://u:p@webapi.amap.com/","data:text/html,hello","https://car.wfsever.cn/_AMapService/../private","https://car.wfsever.cn/_AMapService/%2e%2e/private")) assertFalse(url,WebMapPolicy.resource(url,host))
 }
 @Test fun payloadNeverIncludesVehicleIdentityOrCredentials() {
  val j=JSONObject(WebMapPolicy.point(VehicleLocation(31.2,121.5,VehicleCoordinateSystem.WGS84,"private-vehicle-time"),"fresh-token"))
  assertEquals(setOf("latitude","longitude","system","token"),j.keys().asSequence().toSet());assertFalse(j.toString().contains("private-vehicle-time"))
  assertThrows(IllegalArgumentException::class.java) {WebMapPolicy.point(VehicleLocation(31.2,121.5),"</script>")}
  val config=JSONObject(WebMapPolicy.configuration("a".repeat(32),host));assertEquals(setOf("key","serviceHost"),config.keys().asSequence().toSet())
 }
 @Test fun invalidConfigurationAndReturnedCoordinatesFailClosed() {
  for(url in listOf("http://car.wfsever.cn/_AMapService","https://user:secret@car.wfsever.cn/_AMapService","https://car.wfsever.cn/_AMapService?secret=test","https://car.wfsever.cn/other")) assertThrows(IllegalArgumentException::class.java) {WebMapPolicy.configuration("a".repeat(32),url)}
  val s=JSONObject().put("ready",true).put("error","").put("token","fresh-token").put("latitude",31.2).put("longitude",121.5)
  assertEquals(31.2,WebMapPolicy.status(s.toString()).point!!.latitude,0.0)
  for(j in listOf(JSONObject(s.toString()).put("latitude",91),JSONObject(s.toString()).put("latitude","31.2"),JSONObject(s.toString()).put("error","arbitrary page data"),JSONObject(s.toString()).put("ready","true"))) assertThrows(Exception::class.java) {WebMapPolicy.status(j.toString())}
 }
}
