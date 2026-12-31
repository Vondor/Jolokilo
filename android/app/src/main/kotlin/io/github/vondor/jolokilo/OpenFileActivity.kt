// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

package io.github.vondor.jolokilo

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Bundle

/**
 * "Open with Jolokilo": what another app calls with a file. It shows nothing
 * and hands the address on to the app.
 *
 * Without it Android would start the whole app a second time inside the task
 * of the other app, beside the one where a workout may be running, and both
 * would write into the same database.
 */
class OpenFileActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val uri = intent.data?.takeIf { intent.action == Intent.ACTION_VIEW }
        try {
            startActivity(SharedFiles.toOpen(this, uri ?: Uri.EMPTY))
        } catch (_: SecurityException) {
            // The other app has not given the permission to read the file.
            // The user hears that it can't be read.
            startActivity(SharedFiles.toOpen(this, Uri.EMPTY))
        }
        // Android asks for this before the end of onResume.
        finish()
    }
}
