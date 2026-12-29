// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

package io.github.vondor.jolokilo

import android.content.BroadcastReceiver
import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

/**
 * Does what a button of the notification says, without opening the app. The
 * work itself is Dart, in `lib/features/workout/rest/rest_buttons.dart`, so
 * that the rules exist only once. It runs in an engine without a screen that
 * lives for as long as there is something to do. Everything here happens on
 * the main thread, one tap after the other.
 */
internal object RestButtons {
    private class Press(
        val kind: String,
        val rest: String,
        /** Keeps Android from ending the app before the work is done. */
        val waiting: BroadcastReceiver.PendingResult,
    )

    /** The app itself, while it runs. It reads again after a tap. */
    var app: MethodChannel? = null

    private val main = Handler(Looper.getMainLooper())
    private val presses = ArrayDeque<Press>()
    private var current: Press? = null
    private var engine: FlutterEngine? = null
    private var watch: Runnable? = null

    fun press(
        context: Context,
        kind: String,
        rest: String,
        waiting: BroadcastReceiver.PendingResult,
    ) {
        presses.addLast(Press(kind, rest, waiting))
        start(context.applicationContext)
    }

    private fun start(context: Context) {
        if (engine != null || presses.isEmpty()) return
        // Android allows a minute. After that it would call the app frozen.
        val late = Runnable { giveUp(context) }
        watch = late
        main.postDelayed(late, GIVE_UP_AFTER_MS)
        try {
            val loader = FlutterInjector.instance().flutterLoader()
            loader.startInitialization(context)
            loader.ensureInitializationComplete(context, null)
            val started = FlutterEngine(context)
            engine = started
            val messenger = started.dartExecutor.binaryMessenger
            RestSignal(context).listenTo(messenger)
            MethodChannel(messenger, "jolokilo/rest_buttons").setMethodCallHandler { call, result ->
                when (call.method) {
                    "next" -> {
                        current = presses.removeFirstOrNull()
                        result.success(current?.let { mapOf("kind" to it.kind, "rest" to it.rest) })
                        if (current == null) stop()
                    }
                    "done" -> {
                        result.success(null)
                        finish(context, worked = call.arguments as Boolean)
                    }
                    else -> result.notImplemented()
                }
            }
            started.dartExecutor.executeDartEntrypoint(
                DartExecutor.DartEntrypoint(loader.findAppBundlePath(), LIBRARY, "restButtons"),
            )
        } catch (_: Exception) {
            giveUp(context)
        }
    }

    private fun finish(context: Context, worked: Boolean) {
        val press = current ?: return
        current = null
        if (!worked) RestSignal(context).onFailed()
        app?.invokeMethod("changed", null)
        press.waiting.finish()
    }

    private fun giveUp(context: Context) {
        while (true) {
            if (current == null) current = presses.removeFirstOrNull() ?: break
            finish(context, worked = false)
        }
        stop()
    }

    private fun stop() {
        watch?.let(main::removeCallbacks)
        watch = null
        val old = engine ?: return
        engine = null
        // Not in the middle of a call from it.
        main.post { old.destroy() }
    }

    private const val LIBRARY = "package:jolokilo/features/workout/rest/rest_buttons.dart"
    private const val GIVE_UP_AFTER_MS = 40_000L
}
