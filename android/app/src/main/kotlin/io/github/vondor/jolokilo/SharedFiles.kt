// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

package io.github.vondor.jolokilo

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.ContentResolver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.FileNotFoundException
import kotlin.concurrent.thread

/**
 * Gives plans to another app through Android's share window, and takes files
 * that come from outside: through "Open with" or picked in Android's own
 * window. The other half is `lib/platform/share/shared_files.dart`.
 *
 * Needs no permission: Android opens the one file for the other app, or for
 * this one, and no other.
 */
internal class SharedFiles(private val activity: Activity) {
    private val resolver: ContentResolver = activity.applicationContext.contentResolver
    private var channel: MethodChannel? = null

    /** The last file that came, until the pages ask for it. */
    private var waiting: Uri? = null

    fun listenTo(messenger: BinaryMessenger) {
        val app = activity.applicationContext
        thread(name = "old shared files") { SharedFileProvider.removeOld(app) }
        channel = MethodChannel(messenger, "jolokilo/shared_files").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "share" -> share(call, result)
                    "waiting" -> {
                        result.success(waiting?.toString())
                        waiting = null
                    }
                    "read" -> read(Uri.parse(call.argument<String>("address")!!), call, result)
                    "pick" -> pick(result)
                    else -> result.notImplemented()
                }
            }
        }
    }

    fun forget() {
        channel = null
    }

    /**
     * [saved] is what Android kept of an app it had ended. Then, and when the
     * app is opened from the list of recent apps, the intent is an old one.
     */
    fun onStart(intent: Intent, saved: Bundle?) {
        val isOld = saved != null ||
            intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        if (!isOld) onIntent(intent)
    }

    fun onIntent(intent: Intent) {
        if (!intent.hasExtra(OPEN)) return
        intent.removeExtra(OPEN)
        came(intent.clipData?.takeIf { it.itemCount > 0 }?.getItemAt(0)?.uri ?: Uri.EMPTY)
    }

    private fun came(uri: Uri) {
        waiting = uri
        channel?.invokeMethod("came", null)
    }

    private fun share(call: MethodCall, result: MethodChannel.Result) {
        val name = call.argument<String>("name")!!
        val content = call.argument<ByteArray>("content")!!
        val title = call.argument<String>("title")
        val app = activity.applicationContext
        thread(name = "share plans") {
            val uri = try {
                SharedFileProvider.removeOld(app)
                SharedFileProvider.put(app, name, content)
            } catch (_: Exception) {
                null
            }
            onMain {
                if (uri == null) return@onMain result.success(false)
                val send = Intent(Intent.ACTION_SEND)
                    .setType(SharedFileProvider.TYPE)
                    .putExtra(Intent.EXTRA_STREAM, uri)
                    // Android takes the permission to read from here, also for
                    // the share window itself.
                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                send.clipData = ClipData.newRawUri(name, uri)
                try {
                    activity.startActivity(Intent.createChooser(send, title))
                    result.success(true)
                } catch (_: ActivityNotFoundException) {
                    result.success(false)
                }
            }
        }
    }

    /** At most one byte more than asked for: enough to see that it is too long. */
    private fun read(uri: Uri, call: MethodCall, result: MethodChannel.Result) {
        val most = call.argument<Number>("most")!!.toInt() + 1
        thread(name = "read shared plans") {
            val content = try {
                // Not "file": that could point into this app's own storage.
                if (uri.scheme != ContentResolver.SCHEME_CONTENT) throw FileNotFoundException()
                resolver.openInputStream(uri)!!.use { input ->
                    val all = ByteArrayOutputStream()
                    val buffer = ByteArray(64 * 1024)
                    while (all.size() < most) {
                        val count = input.read(buffer, 0, minOf(buffer.size, most - all.size()))
                        if (count < 0) break
                        all.write(buffer, 0, count)
                    }
                    all.toByteArray()
                }
            } catch (_: Exception) {
                // The place is another app: anything can go wrong there.
                null
            }
            onMain { result.success(content) }
        }
    }

    /**
     * Any kind of file, because most places don't know this one. The answer
     * comes like a file that was opened from outside, so that nothing is lost
     * if Android ends the app behind its window.
     */
    private fun pick(result: MethodChannel.Result) {
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType("*/*")
        try {
            activity.startActivityForResult(intent, REQUEST_CODE)
            result.success(true)
        } catch (_: ActivityNotFoundException) {
            result.success(false)
        }
    }

    /** Returns false if the answer is not for this class. */
    fun onAnswer(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST_CODE) return false
        data?.data?.takeIf { resultCode == Activity.RESULT_OK }?.let(::came)
        return true
    }

    private fun onMain(action: () -> Unit) {
        Handler(Looper.getMainLooper()).post(action)
    }

    companion object {
        private const val REQUEST_CODE = 2515
        private const val OPEN = "io.github.vondor.jolokilo.OPEN"

        /**
         * Brings the app to the front, or starts it, with the file at [uri].
         * Looks like a tap on its icon, so that Android finds the task that is
         * already there. An empty address means that it can't be read.
         */
        fun toOpen(context: Context, uri: Uri): Intent {
            val intent = Intent(Intent.ACTION_MAIN)
                .addCategory(Intent.CATEGORY_LAUNCHER)
                .setClass(context, MainActivity::class.java)
                .addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP,
                )
                .putExtra(OPEN, true)
            if (uri != Uri.EMPTY) {
                intent.clipData = ClipData.newRawUri("", uri)
                intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            return intent
        }
    }
}
