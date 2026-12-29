// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

package io.github.vondor.jolokilo

import android.Manifest
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Android's own two questions behind N15 and N16. They need the open app, all
 * the rest of the signal does not. Each answers once the user is back.
 */
internal class RestQuestions(private val activity: Activity) {
    private val signal = RestSignal(activity)
    private var asked: MethodChannel.Result? = null

    fun listenTo(messenger: BinaryMessenger) {
        MethodChannel(messenger, "jolokilo/rest_questions").setMethodCallHandler { call, result ->
            if (asked != null) {
                result.error("busy", "A question is already open", null)
                return@setMethodCallHandler
            }
            when (call.method) {
                "notifications" -> {
                    asked = result
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        activity.requestPermissions(
                            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                            NOTIFICATIONS,
                        )
                    } else {
                        answer(signal.mayNotify())
                    }
                }
                "exact" -> {
                    asked = result
                    openSwitch()
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun openSwitch() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return answer(true)
        val intent = Intent(
            Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
            Uri.parse("package:${activity.packageName}"),
        )
        try {
            activity.startActivityForResult(intent, EXACT)
        } catch (_: ActivityNotFoundException) {
            answer(signal.isOnTime())
        }
    }

    private fun answer(yes: Boolean) {
        val result = asked
        asked = null
        result?.success(yes)
    }

    fun onPermissionAnswer(requestCode: Int) {
        if (requestCode == NOTIFICATIONS) answer(signal.mayNotify())
    }

    /** Returns false if the answer is not for this class. */
    fun onAnswer(requestCode: Int): Boolean {
        if (requestCode != EXACT) return false
        answer(signal.isOnTime())
        return true
    }

    private companion object {
        const val NOTIFICATIONS = 2311
        const val EXACT = 2312
    }
}
