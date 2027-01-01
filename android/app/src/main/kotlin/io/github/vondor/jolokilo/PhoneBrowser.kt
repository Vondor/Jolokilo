// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

package io.github.vondor.jolokilo

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Opens an https page in the browser of the phone. The other half is
 * `lib/platform/backup/phone_browser.dart`.
 *
 * It does not ask beforehand whether there is a browser: starting one needs no
 * entry under `queries` in the manifest, asking would.
 */
internal class PhoneBrowser(private val activity: Activity) {
    fun listenTo(messenger: BinaryMessenger) {
        MethodChannel(messenger, "jolokilo/browser").setMethodCallHandler { call, result ->
            when (call.method) {
                "open" -> result.success(open(call.argument<String>("page")!!))
                else -> result.notImplemented()
            }
        }
    }

    private fun open(page: String): Boolean {
        val address = Uri.parse(page)
        if (address.scheme != "https" || address.host.isNullOrEmpty()) return false
        val question = Intent(Intent.ACTION_VIEW, address)
            .addCategory(Intent.CATEGORY_BROWSABLE)
            // So that the way back leads to this app and not through the browser.
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        return try {
            activity.startActivity(question)
            true
        } catch (_: ActivityNotFoundException) {
            false
        } catch (_: SecurityException) {
            // An app that says it opens pages, but not for others.
            false
        }
    }
}
