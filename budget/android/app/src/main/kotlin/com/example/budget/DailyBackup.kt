package com.budget.tracker_app

import android.content.ContentUris
import android.content.ContentValues
import android.content.Context
import android.os.Build
import android.provider.MediaStore
import java.io.File

/** The daily copy in Documents/PocketSafe, which stays when the app is uninstalled. */
object DailyBackup {
    private const val KEEP = 14
    private const val FOLDER = "Documents/PocketSafe/"

    fun save(ctx: Context, from: File, name: String) {
        check(Build.VERSION.SDK_INT >= 29) { "needs Android 10" }
        val r = ctx.contentResolver
        val files = MediaStore.Files.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        val uri = r.insert(files, ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, name)
            put(MediaStore.MediaColumns.MIME_TYPE, "application/octet-stream")
            put(MediaStore.MediaColumns.RELATIVE_PATH, FOLDER)
            put(MediaStore.MediaColumns.IS_PENDING, 1)
        })!!
        try {
            r.openOutputStream(uri)!!.use { o -> from.inputStream().use { it.copyTo(o) } }
            r.update(uri, ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) }, null, null)
        } catch (e: Exception) {
            r.delete(uri, null, null) // never leave half a copy
            throw e
        }
        // By _ID, not date: after a wrong clock the new copy would look like the oldest and go.
        // Only daily copies this install made: Android doesn't show the app any other files here.
        runCatching {
            r.query(files, arrayOf(MediaStore.MediaColumns._ID),
                "${MediaStore.MediaColumns.RELATIVE_PATH} = ? AND ${MediaStore.MediaColumns.DISPLAY_NAME} LIKE 'pocketsafe-____-__-__%.sql'",
                arrayOf(FOLDER), "${MediaStore.MediaColumns._ID} DESC")?.use { c ->
                var n = 0
                while (c.moveToNext()) if (++n > KEEP) r.delete(ContentUris.withAppendedId(files, c.getLong(0)), null, null)
            }
        }
    }
}
