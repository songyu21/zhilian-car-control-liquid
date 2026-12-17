package io.github.cheryvehiclesdk
import org.junit.Assert.*
import org.junit.Test
import org.json.JSONObject
class CaptchaSolverTest {
 @Test fun helperContract() {
  var calls=0
  val transport=HTTPTransport { method,url,headers,body,_ ->
   calls++;assertEquals("POST",method);assertEquals("https://helper.example/v1/captcha/solve",url);assertEquals("{}",body);assertEquals("Bearer synthetic",headers["Authorization"])
   HTTPResponse(200,"""{"status":200,"data":{"platform":4,"ticket":"synthetic-ticket","randstr":"synthetic"}}""")
  }
  val solver=CaptchaSolver("https://helper.example","synthetic",transport);val t=solver.solve("10000000000")
  assertThrows(IllegalStateException::class.java){t.consume("10000000001")};assertEquals("nc_register_h5",t.consume("10000000000").getString("scene"));assertThrows(IllegalStateException::class.java){t.consume("10000000000")};assertEquals(1,calls)
  val old=CaptchaTicket("10000000000",JSONObject("""{"platform":4,"ticket":"synthetic","randstr":"synthetic"}"""),System.nanoTime()-121000000000L);assertThrows(IllegalStateException::class.java){old.consume("10000000000")}
  for(u in listOf("http://helper.example","https://u@helper.example","https://helper.example?q=x")){assertThrows(IllegalArgumentException::class.java){CaptchaSolver(u,"synthetic",transport)}}
  assertThrows(IllegalArgumentException::class.java){CaptchaTicket("10000000000",JSONObject("""{"platform":true,"ticket":"synthetic","randstr":"synthetic"}"""),System.nanoTime())}
 }
}
