package io.github.cherycontrol

import org.json.JSONObject
import org.junit.Assert.*
import org.junit.Test
import java.io.File

class AppUpdateProtocolTest {
    private fun fixture(): JSONObject {
        val release=JSONObject().put("id",21).put("project_id",10).put("version","0.1.4").put("build_number",5).put("channel","stable").put("status","published").put("notes","更新说明")
        val artifact=JSONObject().put("id",22).put("release_id",21).put("filename","CheryControl.apk").put("size",3).put("sha256",AppUpdateProtocol.digest("apk".toByteArray()))
            .put("platform","android").put("arch","universal").put("package_type","installer").put("component","main").put("asset_key","main").put("download_url","/api/download/22")
        return JSONObject().put("code",200).put("data",JSONObject().put("update_available",true).put("release",release).put("artifact",artifact))
    }
    private fun decode(j: JSONObject,build: Long=4)=AppUpdateProtocol.decode(j.toString().toByteArray(),build)
    @Test fun androidRequestTupleIsSeparateFromIOS() {
        val uri=java.net.URI(AppUpdateProtocol.checkURL(4))
        assertEquals("deploy.wfsever.cn",uri.host)
        assertEquals("/api/update/cherry-car",uri.path)
        assertEquals(setOf("build=4","platform=android","arch=universal","package_type=installer","channel=stable","component=main","asset_key=main"),uri.query.split('&').toSet())
        assertFalse(uri.query.contains("ios")); assertFalse(uri.query.contains("archive"))
    }
    @Test fun validOfferAndCurrentVersion() {
        val offer=decode(fixture())!!
        assertEquals(5L,offer.build); assertEquals("https://deploy.wfsever.cn/api/download/22",offer.url)
        assertNull(decode(fixture(),5))
        val j=fixture(); j.getJSONObject("data").getJSONObject("artifact").remove("download_url")
        assertEquals(offer,decode(j))
    }
    @Test fun realNoUpdateShapeRequiresExplicitNulls() {
        val j=JSONObject("""{"code":200,"data":{"update_available":false,"release":null,"artifact":null},"msg":""}""")
        assertNull(decode(j))
        j.getJSONObject("data").remove("artifact")
        assertThrows(Exception::class.java) { decode(j) }
    }
    @Test fun rejectsIOSAndAllMismatchedArtifactSelectors() {
        for((key,value) in listOf("platform" to "ios","arch" to "arm64","package_type" to "archive","component" to "backend","asset_key" to "ios","filename" to "CheryControl.ipa","release_id" to 99)) {
            val j=fixture(); j.getJSONObject("data").getJSONObject("artifact").put(key,value)
            assertThrows(Exception::class.java) { decode(j) }
        }
        for((key,value) in listOf("project_id" to 11,"status" to "draft","channel" to "beta","build_number" to "5")) {
            val j=fixture(); j.getJSONObject("data").getJSONObject("release").put(key,value)
            assertThrows(Exception::class.java) { decode(j) }
        }
    }
    @Test fun rejectsHostRedirectRoutesTraversalAndArtifactIDMismatch() {
        for(url in listOf("http://deploy.wfsever.cn/api/download/22","https://evil.example/api/download/22","//evil.example/api/download/22","/api/download/21","/api/download/22?token=x","/api/download/22#x","/api/download/%32%32","/api/download/../22","https://x@deploy.wfsever.cn/api/download/22")) {
            assertThrows(Exception::class.java) { AppUpdateProtocol.downloadURL(url,22) }
        }
    }
    @Test fun refusesMissingCompatibilityEvenForStaleVersions() {
        for(key in listOf("platform","arch","package_type")) {
            val j=fixture(); j.getJSONObject("data").getJSONObject("artifact").remove(key)
            assertThrows(Exception::class.java) { decode(j,99) }
        }
    }
    @Test fun verifiesDownloadedSizeAndHash() {
        val offer=decode(fixture())!!
        val file=File.createTempFile("chery-update-",".apk")
        try {
            file.writeText("apk"); AppUpdateProtocol.verifyFile(file,offer)
            file.writeText("bad"); assertThrows(Exception::class.java) { AppUpdateProtocol.verifyFile(file,offer) }
            file.writeText("apk-extra"); assertThrows(Exception::class.java) { AppUpdateProtocol.verifyFile(file,offer) }
        } finally { file.delete() }
    }
    @Test fun identityRequiresSameReleaseCertificateAndExactNewerPackage() {
        val offer=decode(fixture())!!
        val installed=UpdatePackageIdentity("cn.wfsever.cherycontrol",4,"0.1.3",setOf(AppUpdateProtocol.RELEASE_CERT),false)
        val candidate=installed.copy(build=5,version="0.1.4")
        AppUpdateProtocol.verifyIdentity(installed,candidate,offer)
        for(bad in listOf(candidate.copy(name="other.package"),candidate.copy(build=4),candidate.copy(version="fake"),candidate.copy(certificates=setOf("debug")),candidate.copy(certificates=emptySet()),candidate.copy(debuggable=true))) {
            assertThrows(Exception::class.java) { AppUpdateProtocol.verifyIdentity(installed,bad,offer) }
        }
        assertThrows(Exception::class.java) { AppUpdateProtocol.verifyIdentity(installed.copy(certificates=setOf("debug")),candidate,offer) }
        assertThrows(Exception::class.java) { AppUpdateProtocol.verifyIdentity(installed.copy(name="io.github.cherycontrol"),candidate.copy(name="io.github.cherycontrol"),offer) }
    }
    @Test fun boundsMetadataAndArtifactSize() {
        assertThrows(Exception::class.java) { AppUpdateProtocol.decode(ByteArray(AppUpdateProtocol.MAX_METADATA+1),4) }
        for(size in listOf(0L,AppUpdateProtocol.MAX_BYTES+1)) {
            val j=fixture();j.getJSONObject("data").getJSONObject("artifact").put("size",size)
            assertThrows(Exception::class.java) { decode(j) }
        }
    }
}
