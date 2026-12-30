// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

package io.github.vondor.jolokilo

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ContentResolver
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import android.system.ErrnoException
import android.system.Os
import android.system.OsConstants
import android.widget.Toast
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.io.IOException
import java.io.InputStream
import java.security.MessageDigest
import kotlin.concurrent.thread

/**
 * Saves a file of the app at a place the user picks in Android's own window.
 * The other half is `lib/platform/files/save_window.dart`.
 *
 * It says "saved" only after it has read the file back from its new place and
 * found every byte. After a failure it removes what was written.
 *
 * If the user picks a file that is already there, a copy of it is kept inside
 * the app until the new one is safe, and goes back after a failure. Without
 * such a copy the older file is not touched. If the place does not even say
 * whether there is one, nothing is removed after a failure, and the user is
 * told to look.
 */
internal class SaveWindow(private val activity: Activity) {
    private class Request(val size: Long, val result: MethodChannel.Result)

    private val resolver: ContentResolver = activity.applicationContext.contentResolver

    /** Set while the window is open, unless Android ended the app meanwhile. */
    private var request: Request? = null

    /**
     * Android quietly ignores a window opened while the app is in the
     * background. Then this waits until the user is back.
     */
    private var toOpen: Intent? = null
    private var isInFront = false

    fun onResume() {
        isInFront = true
        toOpen?.let(::open)
    }

    fun onPause() {
        isInFront = false
    }

    fun listenTo(messenger: BinaryMessenger) {
        MethodChannel(messenger, "jolokilo/save_window").setMethodCallHandler { call, result ->
            when (call.method) {
                "newFile" -> result.success(source().path)
                "save" -> openWindow(call, result)
                else -> result.notImplemented()
            }
        }
    }

    /**
     * What is to be saved. Always the same name, so that it is found again if
     * Android ends the app while the user looks for a place.
     */
    private fun source() = File(activity.cacheDir, "to_be_saved").apply { parentFile?.mkdirs() }

    private fun openWindow(call: MethodCall, result: MethodChannel.Result) {
        if (request != null) {
            result.error("busy", "The window is already open", null)
            return
        }
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType(call.argument<String>("mimeType"))
            .putExtra(Intent.EXTRA_TITLE, call.argument<String>("name"))
        request = Request(call.argument<Number>("size")!!.toLong(), result)
        if (isInFront) open(intent) else toOpen = intent
    }

    private fun open(intent: Intent) {
        toOpen = null
        try {
            activity.startActivityForResult(intent, REQUEST_CODE)
        } catch (_: ActivityNotFoundException) {
            val asked = request
            request = null
            source().delete()
            asked?.result?.success(mapOf("outcome" to "noWindow"))
        }
    }

    /** Returns false if the answer is not for this class. */
    fun onAnswer(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST_CODE) return false
        val asked = request
        request = null
        val target = data?.data?.takeIf { resultCode == Activity.RESULT_OK }
        if (target == null) {
            source().delete()
            asked?.result?.success(mapOf("outcome" to "cancelled"))
            return true
        }
        val source = source()
        val app = activity.applicationContext
        thread(name = "save file") {
            val answer = copy(source, asked?.size, target)
            Handler(Looper.getMainLooper()).post {
                if (asked != null) {
                    asked.result.success(answer)
                } else {
                    // Android had ended the app and started it again, so the
                    // page that asked is gone. The user still has to know.
                    val text = when {
                        answer["outcome"] == "saved" -> R.string.file_saved
                        answer["outcome"] == "notChecked" -> R.string.file_not_checked
                        answer["olderFile"] == "lost" -> R.string.file_older_lost
                        answer["olderFile"] == "notChecked" -> R.string.file_older_not_checked
                        else -> R.string.file_not_saved
                    }
                    Toast.makeText(app, text, Toast.LENGTH_LONG).show()
                }
            }
        }
        return true
    }

    private fun copy(source: File, size: Long?, target: Uri): Map<String, Any?> {
        val name = nameOf(target)
        // The window has made an empty file, or the user picked an older one.
        val olderFile = File(activity.cacheDir, "older_file")
        val isEmpty = isEmpty(target)
        var hasWritten = false
        val older = try {
            if (isEmpty == false) keep(target, olderFile) else null
        } catch (_: Exception) {
            source.delete()
            olderFile.delete()
            return mapOf("outcome" to "taken", "name" to name)
        }
        return try {
            val sent = FileInputStream(source).use { input ->
                // Still readable here, but gone for everybody else.
                source.delete()
                val found = input.channel.size()
                if (found == 0L || (size != null && found != size)) {
                    throw IOException("The file to be saved is not complete")
                }
                openForWriting(target).use { place ->
                    hasWritten = true
                    val output = FileOutputStream(place.fileDescriptor)
                    val sent = digest(input, output::write)
                    output.flush()
                    writeThrough(place)
                    sent
                }
            }
            val outcome = if (isThere(target, sent)) "saved" else "notChecked"
            mapOf("outcome" to outcome, "name" to name)
        } catch (error: Exception) {
            // Not only IOException: the place is another app, and what goes
            // wrong there can arrive here as anything.
            val olderNow = when {
                older != null -> putBack(olderFile, older, target)
                isEmpty == null && hasWritten -> "notChecked"
                else -> null
            }
            // What may be an older file stays, even if it may not be whole.
            val mayRemove = when (olderNow) {
                null -> isEmpty == true
                "lost" -> hasWritten
                else -> false
            }
            mapOf(
                "outcome" to if (isFull(error)) "full" else "failed",
                "name" to name,
                "isLeftBehind" to (mayRemove && !remove(target)),
                "olderFile" to olderNow,
            )
        } finally {
            olderFile.delete()
        }
    }

    /**
     * False if an older file would be written over. A place that can't be read
     * is asked for the size; null if it doesn't say that either.
     */
    private fun isEmpty(target: Uri): Boolean? = try {
        resolver.openInputStream(target)!!.use { it.read() < 0 }
    } catch (_: Exception) {
        sizeOf(target)?.let { it <= 0 }
    }

    /** Copies the older file into the app and returns its digest. */
    private fun keep(target: Uri, copy: File): ByteArray =
        FileOutputStream(copy).use { output ->
            val digest = resolver.openInputStream(target)!!.use { digest(it, output::write) }
            output.fd.sync()
            digest
        }

    /**
     * "kept" only if the older file is there again, byte for byte. "notChecked"
     * if it was written back whole, but the place does not let us read it.
     */
    private fun putBack(copy: File, older: ByteArray, target: Uri): String = try {
        // The failure may have come before the first byte was written.
        if (holds(target, older)) {
            "kept"
        } else {
            openForWriting(target).use { place ->
                val output = FileOutputStream(place.fileDescriptor)
                FileInputStream(copy).use { digest(it, output::write) }
                writeThrough(place)
            }
            if (isThere(target, older)) "kept" else "notChecked"
        }
    } catch (_: Exception) {
        "lost"
    }

    private fun holds(target: Uri, content: ByteArray): Boolean = try {
        resolver.openInputStream(target)!!.use { digest(it) }.contentEquals(content)
    } catch (_: Exception) {
        false
    }

    /** "wt" also cuts off what a longer file had before; not every place knows it. */
    private fun openForWriting(target: Uri): ParcelFileDescriptor = try {
        resolver.openFileDescriptor(target, "wt")
    } catch (_: IllegalArgumentException) {
        resolver.openFileDescriptor(target, "w")
    } catch (_: UnsupportedOperationException) {
        resolver.openFileDescriptor(target, "w")
    } ?: throw IOException("The place gives no way to write")

    /** A full place is sometimes only noticed here, not while writing. */
    private fun writeThrough(place: ParcelFileDescriptor) {
        try {
            Os.fsync(place.fileDescriptor)
        } catch (error: ErrnoException) {
            // Not possible where the file goes straight to another app.
            if (error.errno != OsConstants.EINVAL && error.errno != OsConstants.ENOSYS) throw error
        }
    }

    /**
     * Reads the file back. True: every byte is there. False: the place does
     * not let us read. Throws if the place has something else. A cloud place
     * may need a moment until it gives back what it got.
     */
    private fun isThere(target: Uri, sent: ByteArray): Boolean {
        var isReadable = false
        for (pause in PAUSES_MS) {
            Thread.sleep(pause)
            try {
                val found = resolver.openInputStream(target)?.use { digest(it) } ?: continue
                if (found.contentEquals(sent)) return true
                isReadable = true
            } catch (_: Exception) {
                isReadable = false
            }
        }
        if (isReadable) throw IOException("The file is not complete at its new place")
        return false
    }

    private fun digest(
        input: InputStream,
        also: (ByteArray, Int, Int) -> Unit = { _, _, _ -> },
    ): ByteArray {
        val digest = MessageDigest.getInstance("SHA-256")
        val buffer = ByteArray(64 * 1024)
        while (true) {
            val count = input.read(buffer)
            if (count < 0) return digest.digest()
            also(buffer, 0, count)
            digest.update(buffer, 0, count)
        }
    }

    /**
     * Not at once: a moment after a file was closed, Android's own list of
     * downloads notes its new size. If the file is gone by then, that part of
     * Android crashes and takes the app with it (seen on Android 16).
     */
    private fun remove(target: Uri): Boolean = try {
        Thread.sleep(PAUSE_BEFORE_REMOVING_MS)
        DocumentsContract.deleteDocument(resolver, target)
    } catch (_: Exception) {
        false
    }

    private fun nameOf(target: Uri): String? = try {
        resolver.query(target, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use {
            if (it.moveToFirst()) it.getString(0) else null
        }
    } catch (_: Exception) {
        null
    }

    private fun sizeOf(target: Uri): Long? = try {
        resolver.query(target, arrayOf(OpenableColumns.SIZE), null, null, null)?.use {
            if (it.moveToFirst() && !it.isNull(0)) it.getLong(0) else null
        }
    } catch (_: Exception) {
        null
    }

    private fun isFull(error: Throwable): Boolean = generateSequence(error) { it.cause }
        .filterIsInstance<ErrnoException>()
        .any { it.errno == OsConstants.ENOSPC || it.errno == OsConstants.EDQUOT }

    private companion object {
        const val REQUEST_CODE = 2513
        const val PAUSE_BEFORE_REMOVING_MS = 2000L
        val PAUSES_MS = longArrayOf(0, 500, 1500, 3000, 5000)
    }
}
