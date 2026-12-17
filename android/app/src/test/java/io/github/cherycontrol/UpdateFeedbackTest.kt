package io.github.cherycontrol

import org.junit.Assert.*
import org.junit.Test
import java.util.concurrent.CancellationException

class UpdateFeedbackTest {
 private val offer=UpdateOffer(1,2,"new","",3,3,AppUpdateProtocol.digest("apk".toByteArray()),"https://deploy.wfsever.cn/api/download/3")
 private val installed=UpdatePackageIdentity(AppUpdateProtocol.PACKAGE_NAME,1,"old",setOf(AppUpdateProtocol.RELEASE_CERT),false)
 @Test fun fileDamageAndSizeHaveDifferentReasons() {
  val f=java.io.File.createTempFile("chery-update-",".part")
  try {
   f.writeText("bad");assertEquals(UpdateIssue.HASH,assertThrows(UpdateValidationException::class.java) {AppUpdateProtocol.verifyFile(f,offer)}.issue)
   f.writeText("shorter-or-longer");assertEquals(UpdateIssue.SIZE,assertThrows(UpdateValidationException::class.java) {AppUpdateProtocol.verifyFile(f,offer)}.issue)
   f.writeText("apk");AppUpdateProtocol.verifyFile(f,offer)
  } finally {f.delete()}
 }
 @Test fun installedAndDownloadedCertificateMismatchAreDistinctAndNeverBypassed() {
  val candidate=installed.copy(build=2,version="new")
  assertEquals(UpdateIssue.INSTALLED_SIGNATURE,assertThrows(UpdateValidationException::class.java) {AppUpdateProtocol.verifyIdentity(installed.copy(certificates=setOf("other")),candidate,offer)}.issue)
  assertEquals(UpdateIssue.DOWNLOADED_SIGNATURE,assertThrows(UpdateValidationException::class.java) {AppUpdateProtocol.verifyIdentity(installed,candidate.copy(certificates=setOf("other")),offer)}.issue)
  assertEquals(UpdateIssue.DEBUG_PACKAGE,assertThrows(UpdateValidationException::class.java) {AppUpdateProtocol.verifyIdentity(installed,candidate.copy(debuggable=true),offer)}.issue)
  AppUpdateProtocol.verifyIdentity(installed,candidate,offer)
 }
 @Test fun stagesAndNetworkTLSCannotBeConfusedWithAPKSignature() {
  assertTrue(UpdateFeedback.message(UpdateValidationException(UpdateIssue.HASH),UpdateStage.DOWNLOAD).contains("下载更新失败：下载文件 SHA-256"))
  assertTrue(UpdateFeedback.message(IllegalArgumentException("secret URL or server body"),UpdateStage.CHECK).contains("更新信息"))
  assertFalse(UpdateFeedback.message(IllegalArgumentException("secret URL or server body"),UpdateStage.CHECK).contains("secret"))
  assertTrue(UpdateFeedback.message(javax.net.ssl.SSLHandshakeException("private host"),UpdateStage.CHECK).contains("不是 APK 签名错误"))
  assertEquals("已取消",UpdateFeedback.message(CancellationException(),UpdateStage.DOWNLOAD))
 }
}
