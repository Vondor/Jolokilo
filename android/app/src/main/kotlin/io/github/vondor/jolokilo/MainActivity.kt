// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// Started from the template of `flutter create` (The Flutter Authors, BSD-3-Clause).

package io.github.vondor.jolokilo

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private val saveWindow by lazy { SaveWindow(this) }
    private val backupFolder by lazy { BackupFolder(this) }
    private val restQuestions by lazy { RestQuestions(this) }
    private val sharedFiles by lazy { SharedFiles(this) }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        sharedFiles.onStart(intent, savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        sharedFiles.onIntent(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        saveWindow.listenTo(messenger)
        backupFolder.listenTo(messenger)
        BackupKeyStore.ofBackups(applicationContext).listenTo(messenger)
        BackupKeyStore.ofNextcloud(applicationContext).listenTo(messenger)
        PhoneBrowser(this).listenTo(messenger)
        restQuestions.listenTo(messenger)
        sharedFiles.listenTo(messenger)
        AppVersion(this).listenTo(messenger)
        RestButtons.app = RestSignal(this).listenTo(messenger)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        RestButtons.app = null
        sharedFiles.forget()
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        restQuestions.onPermissionAnswer(requestCode)
    }

    override fun onResume() {
        super.onResume()
        saveWindow.onResume()
        backupFolder.onResume()
    }

    override fun onPause() {
        saveWindow.onPause()
        backupFolder.onPause()
        super.onPause()
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (!saveWindow.onAnswer(requestCode, resultCode, data) &&
            !backupFolder.onAnswer(requestCode, resultCode, data) &&
            !restQuestions.onAnswer(requestCode) &&
            !sharedFiles.onAnswer(requestCode, resultCode, data)
        ) {
            super.onActivityResult(requestCode, resultCode, data)
        }
    }
}
