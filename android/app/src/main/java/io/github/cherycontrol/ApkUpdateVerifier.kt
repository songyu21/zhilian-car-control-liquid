package io.github.cherycontrol

import android.content.Context
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.os.Build
import java.io.File

object ApkUpdateVerifier {
    @Suppress("DEPRECATION")
    private fun certificates(info: PackageInfo): Set<String> {
        val signatures=if(Build.VERSION.SDK_INT>=28) info.signingInfo?.apkContentsSigners else info.signatures
        if(signatures.isNullOrEmpty()) throw UpdateValidationException(UpdateIssue.SIGNATURE_UNREADABLE)
        return signatures.map { AppUpdateProtocol.digest(it.toByteArray()) }.toSet()
    }
    @Suppress("DEPRECATION")
    fun build(info: PackageInfo): Long = if(Build.VERSION.SDK_INT>=28) info.longVersionCode else info.versionCode.toLong()
    @Suppress("DEPRECATION")
    fun verify(context: Context,file: File,offer: UpdateOffer) {
        AppUpdateProtocol.verifyFile(file,offer)
        val flags=if(Build.VERSION.SDK_INT>=28) PackageManager.GET_SIGNING_CERTIFICATES else PackageManager.GET_SIGNATURES
        val installed=context.packageManager.getPackageInfo(context.packageName,flags)
        val candidate=context.packageManager.getPackageArchiveInfo(file.absolutePath,flags) ?: throw UpdateValidationException(UpdateIssue.APK_UNREADABLE)
        fun identity(info: PackageInfo): UpdatePackageIdentity {
            val application=info.applicationInfo ?: throw UpdateValidationException(UpdateIssue.APK_METADATA)
            return UpdatePackageIdentity(info.packageName,build(info),info.versionName,certificates(info),
                application.flags and android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE!=0)
        }
        AppUpdateProtocol.verifyIdentity(identity(installed),identity(candidate),offer)
    }
}
