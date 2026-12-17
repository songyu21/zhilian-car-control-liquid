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

/** Only a validated APK is exposed, using a temporary URI read grant to the system installer. */
class UpdatePackageProvider: ContentProvider() {
    override fun onCreate()=true
    private fun file(uri: Uri): File {
        val segments=uri.pathSegments
        if(segments.size!=2 || !Regex("[a-f0-9-]{36}").matches(segments[0]) || segments[1]!="verified.apk" || uri.query!=null) throw FileNotFoundException()
        val file=File(context!!.cacheDir,"app-updates/${segments[0]}/verified.apk")
        if(!file.isFile) throw FileNotFoundException()
        return file
    }
    override fun openFile(uri: Uri,mode: String): ParcelFileDescriptor {
        if(mode!="r") throw FileNotFoundException()
        return ParcelFileDescriptor.open(file(uri),ParcelFileDescriptor.MODE_READ_ONLY)
    }
    override fun getType(uri: Uri)="application/vnd.android.package-archive"
    override fun query(uri: Uri,projection: Array<out String>?,selection: String?,selectionArgs: Array<out String>?,sortOrder: String?): Cursor {
        val f=file(uri); val columns=projection ?: arrayOf(OpenableColumns.DISPLAY_NAME,OpenableColumns.SIZE)
        return MatrixCursor(columns).apply { addRow(columns.map { when(it) { OpenableColumns.DISPLAY_NAME -> "CheryControl-update.apk"; OpenableColumns.SIZE -> f.length(); else -> null } }) }
    }
    override fun insert(uri: Uri,values: ContentValues?): Uri?=throw UnsupportedOperationException()
    override fun update(uri: Uri,values: ContentValues?,selection: String?,selectionArgs: Array<out String>?): Int=throw UnsupportedOperationException()
    override fun delete(uri: Uri,selection: String?,selectionArgs: Array<out String>?): Int=throw UnsupportedOperationException()
}
