package io.github.cherycontrol

import android.content.ContentProvider
import android.content.ContentValues
import android.database.Cursor
import android.database.MatrixCursor
import android.net.Uri
import android.os.ParcelFileDescriptor
import android.provider.OpenableColumns
import java.io.File
import java.io.FileNotFoundException

/** Exposes only the two bundled public images via temporary read grants. */
class SponsorImageProvider: ContentProvider() {
    override fun onCreate() = true
    private fun image(uri: Uri): File {
        val name = uri.pathSegments.singleOrNull()
        if(name !in listOf("wechat.jpg","alipay.jpg") || uri.query != null) throw FileNotFoundException()
        val ctx = context ?: throw FileNotFoundException()
        val file = File(ctx.cacheDir,"sponsor-$name")
        synchronized(this) {
            if(!file.exists()) ctx.assets.open("sponsor/$name").use { input -> file.outputStream().use { input.copyTo(it) } }
        }
        return file
    }
    override fun openFile(uri: Uri, mode: String): ParcelFileDescriptor {
        if(mode != "r") throw FileNotFoundException("Read only")
        return ParcelFileDescriptor.open(image(uri),ParcelFileDescriptor.MODE_READ_ONLY)
    }
    override fun getType(uri: Uri): String { image(uri); return "image/jpeg" }
    override fun query(uri: Uri, projection: Array<out String>?, selection: String?, selectionArgs: Array<out String>?, sortOrder: String?): Cursor {
        val file = image(uri)
        val columns = projection ?: arrayOf(OpenableColumns.DISPLAY_NAME,OpenableColumns.SIZE)
        return MatrixCursor(columns).apply { addRow(columns.map { when(it) {
            OpenableColumns.DISPLAY_NAME -> uri.lastPathSegment
            OpenableColumns.SIZE -> file.length()
            else -> null
        } }) }
    }
    override fun insert(uri: Uri, values: ContentValues?): Uri? = throw UnsupportedOperationException()
    override fun delete(uri: Uri, selection: String?, selectionArgs: Array<out String>?): Int = throw UnsupportedOperationException()
    override fun update(uri: Uri, values: ContentValues?, selection: String?, selectionArgs: Array<out String>?): Int = throw UnsupportedOperationException()
}
