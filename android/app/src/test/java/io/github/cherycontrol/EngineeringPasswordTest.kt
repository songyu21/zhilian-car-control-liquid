package io.github.cherycontrol
import org.junit.Test
import org.junit.Assert.*
class EngineeringPasswordTest {
 @Test fun versionMappingAndQueryPreserveLeadingZeros() {
  assertEquals(listOf("1","2","3","31"),EngineeringPassword.versions.values.toList())
  for((_,v) in EngineeringPassword.versions) {
   val input=EngineeringPassword.input(" laaaaaaaaaaaaaaaa ","0021",v)
   assertEquals("https://api.jaecoo-apps.store/pass?id=LAAAAAAAAAAAAAAAA&rand=0021&version=$v",EngineeringPassword.url(input))
  }
  assertEquals("https://drive-smart.app",EngineeringPassword.headers["origin"]);assertEquals("https://drive-smart.app/",EngineeringPassword.headers["referer"]);assertTrue(EngineeringPassword.headers["user-agent"]!!.contains("Chrome/158"));assertEquals("cors",EngineeringPassword.headers["sec-fetch-mode"])
 }
 @Test fun rejectInvalidInputBeforeNetwork() {
  for(vin in listOf("", "LAAAAAAAAAAAAAAAI","LAAAA&rand=12"))assertThrows(IllegalArgumentException::class.java) {EngineeringPassword.input(vin,"2131","31")}
  for(rand in listOf("", "-1", "2&version=1","12345678901234567"))assertThrows(IllegalArgumentException::class.java) {EngineeringPassword.input("LAAAAAAAAAAAAAAAA",rand,"31")}
  assertThrows(IllegalArgumentException::class.java) {EngineeringPassword.input("LAAAAAAAAAAAAAAAA","2131","4")}
 }
 @Test fun plainAndJsonPasswordsRemainExact() {assertEquals("001234",EngineeringPassword.decode(200,"001234\n"));assertEquals("001234",EngineeringPassword.decode(200,"\"001234\""));assertEquals("Ab1-93",EngineeringPassword.decode(200,"Ab1-93"))}
 @Test fun failuresNeverAppearAsPasswords() {for(body in listOf("", "null","error","<html>error</html>","{\"error\":\"invalid VIN\"}","1".repeat(4097)))assertThrows(IllegalStateException::class.java) {EngineeringPassword.decode(200,body)};assertThrows(IllegalStateException::class.java) {EngineeringPassword.decode(503,"123456")}}
}
