// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

package io.github.vondor.jolokilo

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * What Android wakes the app for during a rest, also after it has ended the
 * app: the alarm, the two buttons, and everything after which the alarm has to
 * be set again. Only Android itself and this app can send to it.
 */
class RestReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val signal = RestSignal(context)
        when (intent.action) {
            OVER -> signal.onAlarm()
            DONE, MORE -> {
                val rest = intent.getStringExtra(REST) ?: return
                signal.onTapped()
                RestButtons.press(context, intent.action!!, rest, goAsync())
            }
            Intent.ACTION_BOOT_COMPLETED -> signal.goOn(afterStart = true)
            // The clock was changed, the app updated, or the user allowed
            // alarms that are on time.
            else -> signal.goOn()
        }
    }

    internal companion object {
        const val OVER = "over"
        const val DONE = "done"
        const val MORE = "more"
        const val REST = "rest"
    }
}
