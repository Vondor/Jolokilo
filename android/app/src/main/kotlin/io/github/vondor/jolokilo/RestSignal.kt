// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

package io.github.vondor.jolokilo

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONException
import org.json.JSONObject

/**
 * One rest as `lib/platform/rest/rest_notice.dart` describes it: when it ends,
 * and every word of its notifications. [text] is kept as it came, so that the
 * buttons can hand it back.
 */
internal class Rest(val text: String) {
    private val json = JSONObject(text)
    val started: Long = json.getLong("started")
    val ends: Long = json.getLong("ends")
    val vibrates: Boolean = json.getBoolean("vibrates")

    fun words(name: String): String = json.getString(name)

    /** Null if there is no set that can be logged with one tap. */
    val done: String? = if (json.has("done")) json.getString("done_button") else null
}

/**
 * The quiet notification that counts down during a rest, and the one that
 * vibrates at its end. The other half is `lib/platform/rest/rest_signal.dart`.
 *
 * Android counts down by itself and wakes this app with an alarm, so nothing
 * runs in between. What is shown is kept in a small file: after a restart of
 * the phone or a change of its clock everything is set again from there.
 */
internal class RestSignal(context: Context) {
    private val app: Context = context.applicationContext
    private val notifications = app.getSystemService(NotificationManager::class.java)
    private val alarms = app.getSystemService(AlarmManager::class.java)
    private val store = app.getSharedPreferences("rest", Context.MODE_PRIVATE)

    fun listenTo(messenger: BinaryMessenger): MethodChannel {
        val channel = MethodChannel(messenger, CHANNEL)
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "permissions" -> result.success(
                    mapOf(
                        "notifications" to mayNotify(),
                        "canAsk" to canAsk(),
                        "exact" to isOnTime(),
                    ),
                )
                "show" -> {
                    show(call.arguments as String)
                    result.success(null)
                }
                "over" -> {
                    onAlarm()
                    result.success(null)
                }
                "clear" -> {
                    clear()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        return channel
    }

    /** The user said yes, or this Android never asks. */
    fun mayNotify(): Boolean = notifications.areNotificationsEnabled()

    /** From Android 13 on. Before, "no" is only possible in Android's settings. */
    private fun canAsk(): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            app.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED

    /** Whether Android wakes the app to the second, also in its deepest sleep. */
    fun isOnTime(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()

    private fun show(text: String) {
        if (!mayNotify()) return clear()
        // At once, not later: Android may end the app right after this.
        store.edit().putString(REST, text).putBoolean(IS_OVER, false).commit()
        goOn()
    }

    /**
     * Sets countdown and alarm for what is left. [afterStart]: the phone was
     * off meanwhile, and nobody needs a signal for a rest long gone.
     */
    fun goOn(afterStart: Boolean = false) {
        val rest = stored() ?: return
        if (isOver()) {
            if (afterStart) clear()
            return
        }
        val now = System.currentTimeMillis()
        val left = rest.ends - now
        when {
            // The clock was turned back; the same rule as in times.dart.
            left > rest.ends - rest.started + SMALL_CORRECTION_MS -> clear()
            left > 0 -> {
                notifications.notify(COUNTDOWN, countdown(rest, left))
                notifications.cancel(OVER)
                setAlarm(rest)
            }
            afterStart && left < -TOO_LATE_MS -> clear()
            else -> over(rest)
        }
    }

    fun onAlarm() {
        val rest = stored() ?: return
        if (rest.ends > System.currentTimeMillis()) goOn() else if (!isOver()) over(rest)
    }

    private fun over(rest: Rest) {
        store.edit().putBoolean(IS_OVER, true).commit()
        alarms.cancel(alarm())
        notifications.notify(OVER, isOverNotice(rest, rest.words("over_text")))
        notifications.cancel(COUNTDOWN)
    }

    fun clear() {
        store.edit().clear().commit()
        alarms.cancel(alarm())
        notifications.cancel(COUNTDOWN)
        notifications.cancel(OVER)
    }

    /** A button was tapped. It is gone at once, so that nobody taps it twice. */
    fun onTapped() = notifications.cancel(OVER)

    /** What the button should do did not work: says so and offers it again. */
    fun onFailed() {
        val rest = stored() ?: return
        // Otherwise the countdown is still there with its button.
        if (isOver()) {
            notifications.notify(OVER, isOverNotice(rest, rest.words("failed_text")))
        }
    }

    private fun stored(): Rest? = try {
        store.getString(REST, null)?.let(::Rest)
    } catch (_: JSONException) {
        // Written by another version of the app.
        null
    }

    private fun isOver() = store.getBoolean(IS_OVER, false)

    private fun setAlarm(rest: Rest) {
        if (isOnTime()) {
            // The kind of an alarm clock: Android never puts it off.
            val clock = AlarmManager.AlarmClockInfo(rest.ends, openApp())
            alarms.setAlarmClock(clock, alarm())
        } else {
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, rest.ends, alarm())
        }
    }

    private fun alarm(): PendingIntent = PendingIntent.getBroadcast(
        app,
        0,
        Intent(app, RestReceiver::class.java)
            .setAction(RestReceiver.OVER)
            .addFlags(Intent.FLAG_RECEIVER_FOREGROUND),
        FLAGS,
    )

    private fun openApp(): PendingIntent = PendingIntent.getActivity(
        app,
        0,
        app.packageManager.getLaunchIntentForPackage(app.packageName)!!,
        FLAGS,
    )

    private fun button(action: String, label: String, rest: Rest): Notification.Action {
        val tapped = PendingIntent.getBroadcast(
            app,
            0,
            Intent(app, RestReceiver::class.java)
                .setAction(action)
                .putExtra(RestReceiver.REST, rest.text),
            FLAGS,
        )
        return Notification.Action.Builder(null, label, tapped).build()
    }

    private fun countdown(rest: Rest, left: Long): Notification {
        val text = rest.words("countdown_text")
        val builder = builder(
            COUNTDOWN_CHANNEL,
            rest.words("countdown_channel"),
            NotificationManager.IMPORTANCE_LOW,
            vibrates = false,
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            // If the signal should ever fail, the countdown does not stay.
            builder.setTimeoutAfter(left + TOO_LATE_MS)
        }
        return builder
            .setContentTitle(rest.words("countdown_title"))
            .setContentText(text)
            .setStyle(Notification.BigTextStyle().bigText(text))
            .setWhen(rest.ends)
            .setUsesChronometer(true)
            .setChronometerCountDown(true)
            .setOnlyAlertOnce(true)
            // A watch gets the signal at the end, that is enough.
            .setLocalOnly(true)
            .setPublicVersion(hidden(rest, "countdown_title"))
            .addAction(button(RestReceiver.MORE, rest.words("more_button"), rest))
            .build()
    }

    private fun isOverNotice(rest: Rest, text: String): Notification {
        val (id, other) = if (rest.vibrates) OVER_CHANNELS else OVER_CHANNELS.reversedPair()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            // How a channel vibrates can't be changed later, so there is one
            // for each, and only the one in use is in Android's settings.
            notifications.deleteNotificationChannel(other)
        }
        val builder = builder(
            id,
            rest.words("over_channel"),
            NotificationManager.IMPORTANCE_HIGH,
            rest.vibrates,
        )
            .setContentTitle(rest.words("over_title"))
            .setContentText(text)
            .setStyle(Notification.BigTextStyle().bigText(text))
            .setWhen(System.currentTimeMillis())
            .setCategory(Notification.CATEGORY_REMINDER)
            .setAutoCancel(true)
            .setPublicVersion(hidden(rest, "over_title"))
        rest.done?.let { builder.addAction(button(RestReceiver.DONE, it, rest)) }
        return builder
            .addAction(button(RestReceiver.MORE, rest.words("more_button"), rest))
            .build()
    }

    /** For a lock screen on which the user hides what notifications say. */
    private fun hidden(rest: Rest, title: String): Notification =
        look(builderFor(COUNTDOWN_CHANNEL)).setContentTitle(rest.words(title)).build()

    private fun builder(
        id: String,
        name: String,
        importance: Int,
        vibrates: Boolean,
    ): Notification.Builder {
        val builder = look(builderFor(id))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            notifications.createNotificationChannel(
                NotificationChannel(id, name, importance).apply {
                    setSound(null, null)
                    enableVibration(vibrates)
                    if (vibrates) vibrationPattern = VIBRATION
                    setShowBadge(false)
                },
            )
        } else {
            @Suppress("DEPRECATION")
            builder.setPriority(
                if (importance >= NotificationManager.IMPORTANCE_HIGH) {
                    Notification.PRIORITY_HIGH
                } else {
                    Notification.PRIORITY_LOW
                },
            )
            @Suppress("DEPRECATION")
            if (vibrates) builder.setVibrate(VIBRATION)
        }
        return builder.setContentIntent(openApp())
    }

    private fun builderFor(id: String): Notification.Builder =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(app, id)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(app)
        }

    private fun look(builder: Notification.Builder) = builder
        .setSmallIcon(R.drawable.ic_notification)
        .setColor(app.getColor(R.color.notification))
        .setShowWhen(true)
        .setVisibility(Notification.VISIBILITY_PRIVATE)

    internal companion object {
        const val CHANNEL = "jolokilo/rest"

        private const val COUNTDOWN = 1
        private const val OVER = 2
        private const val COUNTDOWN_CHANNEL = "rest_countdown"
        private val OVER_CHANNELS = "rest_over" to "rest_over_still"
        private fun Pair<String, String>.reversedPair() = second to first

        private const val REST = "rest"
        private const val IS_OVER = "is_over"

        /** Waits, vibrates, waits, vibrates; can be felt in a pocket. */
        private val VIBRATION = longArrayOf(0, 400, 200, 400)

        /** Phones correct their clock by a little all the time. */
        private const val SMALL_CORRECTION_MS = 5_000L

        /** Our own choice: whoever is back later than this is not resting. */
        private const val TOO_LATE_MS = 5 * 60_000L

        private const val FLAGS =
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    }
}
