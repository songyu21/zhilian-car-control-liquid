package io.github.cherycontrol

import org.junit.Assert.*
import org.junit.Test
import java.net.URL
import javax.net.ssl.HttpsURLConnection
import java.security.cert.Certificate
import java.io.ByteArrayInputStream
import java.io.File

class AppUpdateTransferTest {
    private class Connection(private val code: Int,private val bytes: ByteArray): HttpsURLConnection(URL("https://deploy.wfsever.cn")) {
        val headers=mutableMapOf<String,String>()
        var consumed=false
        var closed=false
        override fun getResponseCode()=code
        override fun getContentLengthLong()=bytes.size.toLong()
        override fun getContentEncoding(): String?=null
        override fun getInputStream()=ByteArrayInputStream(bytes).also { consumed=true }
        override fun setRequestProperty(key: String,value: String) { headers[key]=value }
        override fun disconnect() { closed=true }
        override fun usingProxy()=false
        override fun connect() {}
        override fun getCipherSuite()="test-only"
        override fun getLocalCertificates(): Array<Certificate>?=null
        override fun getServerCertificates(): Array<Certificate> = emptyArray()
    }
    @Test fun metadataUsesAnonymousAndroidURLAndNoRedirects() {
        val c=Connection(200,"""{"code":200,"data":{"update_available":false,"release":null,"artifact":null}}""".toByteArray())
        val transfer=AppUpdateTransfer { url -> assertEquals(AppUpdateProtocol.checkURL(1000001),url); c }
        assertNull(transfer.check(1000001))
        assertEquals(setOf("Accept","Accept-Encoding"),c.headers.keys)
        assertFalse(c.instanceFollowRedirects); assertFalse(c.useCaches); assertTrue(c.closed)
    }
    @Test fun redirectNeverReadsBodyAndCancelledCheckNeverConnects() {
        val c=Connection(302,ByteArray(0))
        assertThrows(Exception::class.java) { AppUpdateTransfer { c }.check(4) }
        assertFalse(c.consumed);assertTrue(c.closed)
        val cancelled=AppUpdateTransfer { throw AssertionError("Must not connect") }
        cancelled.cancel()
        assertThrows(java.util.concurrent.CancellationException::class.java) { cancelled.check(4) }
    }
    @Test fun corruptOrOversizedDownloadIsDeletedAndNeverOffered() {
        val offer=UpdateOffer(21,5,"0.1.4","",22,3,AppUpdateProtocol.digest("apk".toByteArray()),"https://deploy.wfsever.cn/api/download/22")
        for(body in listOf("bad","apk-extra")) {
            val file=File.createTempFile("chery-transfer-",".part")
            try {
                val c=Connection(200,body.toByteArray())
                assertThrows(Exception::class.java) { AppUpdateTransfer { c }.download(offer,file) {} }
                assertFalse(file.exists());assertTrue(c.closed)
            } finally { file.delete() }
        }
    }
}
