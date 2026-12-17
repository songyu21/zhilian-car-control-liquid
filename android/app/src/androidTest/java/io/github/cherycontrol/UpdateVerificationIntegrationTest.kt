package io.github.cherycontrol

import android.content.pm.PackageManager
import android.os.Build
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.*
import org.junit.Assume.assumeTrue
import org.junit.Test
import java.io.File

class UpdateVerificationIntegrationTest {
 @Test fun livePublishedUpdateOnOlderInstalledBuild() {
  assumeTrue("Explicit network opt-in required",InstrumentationRegistry.getArguments().getString("realUpdateNetwork")=="true")
  val c=InstrumentationRegistry.getInstrumentation().targetContext
  val installed=c.packageManager.getPackageInfo(c.packageName,0)
  val current=ApkUpdateVerifier.build(installed)
  val transfer=AppUpdateTransfer();val offer=transfer.check(current) ?: error("Install an older original-signed APK to exercise an upgrade")
  val directory=File(c.cacheDir,"update-verification-test").apply {mkdirs()}
  val part=File(directory,"download.part")
  try {
   transfer.download(offer,part) {}
   AppUpdateProtocol.verifyFile(part,offer)
   val flags=if(Build.VERSION.SDK_INT>=28) PackageManager.GET_SIGNING_CERTIFICATES else PackageManager.GET_SIGNATURES
   fun summary(file: File): String {
    val p=c.packageManager.getPackageArchiveInfo(file.absolutePath,flags) ?: return "parse=null"
    return "package=${p.packageName}, build=${ApkUpdateVerifier.build(p)}, applicationInfo=${p.applicationInfo!=null}, signingInfo=${p.signingInfo!=null}, signers=${p.signingInfo?.apkContentsSigners?.size}"
   }
   val apk=File(directory,"copied.apk");part.copyTo(apk,overwrite=true)
   val detail="installed=$current, offered=${offer.build}, .part=[${summary(part)}], .apk=[${summary(apk)}]"
   try {ApkUpdateVerifier.verify(c,part,offer)} catch(e: Exception) {throw AssertionError("Native update verification failed: ${e.javaClass.simpleName}: ${e.message}; $detail",e)}
   println("Verified published APK through native update flow; $detail")
  } finally {directory.deleteRecursively()}
 }
}
