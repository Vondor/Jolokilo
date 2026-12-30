// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

package io.github.vondor.jolokilo

import android.content.Context
import android.content.pm.PackageManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** Tells the settings page which version is installed. */
internal class AppVersion(private val context: Context) {
    fun listenTo(messenger: BinaryMessenger) {
        MethodChannel(messenger, "jolokilo/version").setMethodCallHandler { call, result ->
            when (call.method) {
                "name" -> result.success(name())
                else -> result.notImplemented()
            }
        }
    }

    private fun name(): String? = try {
        context.packageManager.getPackageInfo(context.packageName, 0).versionName
    } catch (_: PackageManager.NameNotFoundException) {
        null
    }
}
