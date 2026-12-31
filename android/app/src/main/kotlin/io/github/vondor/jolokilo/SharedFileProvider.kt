// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

package io.github.vondor.jolokilo

import android.content.ContentProvider
import android.content.ContentValues
import android.content.Context
import android.database.Cursor
import android.database.MatrixCursor
import android.net.Uri
import android.os.ParcelFileDescriptor
import android.provider.OpenableColumns
import java.io.File
import java.io.FileNotFoundException
import java.security.SecureRandom

/**
 * Lets the app that the user picked in Android's share window read the one file
 * that was shared, and nothing else.
 *
 * It is not exported, so another app gets in only with the permission that
 * Android gives it for one address. Each address has 128 random bits of its
 * own. There is no way to write, to delete or to list what is there.
 *
 * The files are in the cache, one per folder. Android can remove them; this
 * does it a day after sharing, because some apps send a file only later.
 */
class SharedFileProvider : ContentProvider() {
    override fun onCreate() = true

    override fun openFile(uri: Uri, mode: String): ParcelFileDescriptor {
        if (mode != "r") throw SecurityException("Can only be read")
        val file = fileOf(uri) ?: throw FileNotFoundException("Not there any more")
        return ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)
    }

    /** The name and the size, which is what other apps ask for. */
    override fun query(
        uri: Uri,
        projection: Array<out String>?,
        selection: String?,
        selectionArgs: Array<out String>?,
        sortOrder: String?,
    ): Cursor {
        val columns = (projection ?: arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE))
            .filter { it == OpenableColumns.DISPLAY_NAME || it == OpenableColumns.SIZE }
        val cursor = MatrixCursor(columns.toTypedArray(), 1)
        val file = fileOf(uri) ?: return cursor
        cursor.addRow(
            columns.map { if (it == OpenableColumns.SIZE) file.length() else file.name },
        )
        return cursor
    }

    override fun getType(uri: Uri) = TYPE

    override fun insert(uri: Uri, values: ContentValues?): Uri? = throw notPossible()

    override fun update(
        uri: Uri,
        values: ContentValues?,
        selection: String?,
        selectionArgs: Array<out String>?,
    ): Int = throw notPossible()

    override fun delete(uri: Uri, selection: String?, selectionArgs: Array<out String>?): Int =
        throw notPossible()

    private fun notPossible() = UnsupportedOperationException("Can only be read")

    /**
     * Only a file that is really listed in the folder of its address: a name
     * such as ".." never is.
     */
    private fun fileOf(uri: Uri): File? {
        val (token, name) = uri.pathSegments.takeIf { it.size == 2 } ?: return null
        if (!TOKEN.matches(token)) return null
        return File(folder(context!!), token).listFiles()?.firstOrNull { it.name == name }
    }

    internal companion object {
        /**
         * What every app takes. A type of our own would be known to nobody,
         * and most apps replace it with this one anyway.
         */
        const val TYPE = "application/octet-stream"
        private const val DAY_MS = 24 * 60 * 60 * 1000L
        private val TOKEN = Regex("[0-9a-f]{32}")

        private fun folder(context: Context) = File(context.cacheDir, "shared_plans")

        /** Puts [content] at an address that nobody can guess. */
        fun put(context: Context, name: String, content: ByteArray): Uri {
            val token = ByteArray(16).also(SecureRandom()::nextBytes)
                .joinToString("") { "%02x".format(it) }
            val place = File(folder(context), token)
            if (!place.mkdirs()) throw FileNotFoundException("No room for the file")
            try {
                File(place, name).writeBytes(content)
            } catch (error: Exception) {
                place.deleteRecursively()
                throw error
            }
            return Uri.Builder()
                .scheme("content")
                .authority("${context.packageName}.shared")
                .appendPath(token)
                .appendPath(name)
                .build()
        }

        /** Also what seems to come from the future, after the clock was changed. */
        fun removeOld(context: Context) {
            val now = System.currentTimeMillis()
            folder(context).listFiles()
                ?.filter { it.lastModified() !in now - DAY_MS..now + DAY_MS }
                ?.forEach { it.deleteRecursively() }
        }
    }
}
