package io.github.cherycontrol

import android.content.Intent
import android.widget.TextView
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.*
import org.junit.Test

class UpdateFeedbackIntegrationTest {
 @Test fun updatePageShowsSpecificFailureAndNeverOffersInstaller() {
  val i=InstrumentationRegistry.getInstrumentation();val c=i.targetContext
  val a=i.startActivitySync(Intent(c,AppUpdateActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) as AppUpdateActivity
  fun field(name: String)=AppUpdateActivity::class.java.getDeclaredField(name).apply {isAccessible=true}.get(a)
  fun waitIdle() {val end=System.currentTimeMillis()+20000;while(System.currentTimeMillis()<end) {var idle=false;i.runOnMainSync {idle=field("working")==false};if(idle)return;Thread.sleep(50)};fail("Update page did not become idle")}
  try {
   waitIdle()
   val job=AppUpdateActivity::class.java.getDeclaredMethod("job",UpdateStage::class.java,kotlin.jvm.functions.Function1::class.java).apply {isAccessible=true}
   for((issue,expected) in listOf(UpdateIssue.HASH to "SHA-256",UpdateIssue.INSTALLED_SIGNATURE to "当前安装版本的签名",UpdateIssue.DOWNLOADED_SIGNATURE to "下载包的签名")) {
    i.runOnMainSync {job.invoke(a,UpdateStage.DOWNLOAD,{_:AppUpdateTransfer->throw UpdateValidationException(issue)})}
    waitIdle()
    i.runOnMainSync {assertTrue((field("statusView") as TextView).text.toString().contains(expected));assertNull(field("verified"))}
   }
  } finally {i.runOnMainSync {a.finish()}}
 }
}
