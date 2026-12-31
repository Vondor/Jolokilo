// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

package org.example.messenger;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;

/**
 * A tap on a file in the chat. Extras: "app" to open it with, "file" with what
 * is in it, "name" and "type" as the chat gives them, "secret" if it forgets
 * the permission to read.
 */
public class Open extends Activity {
    @Override
    protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        Intent asked = getIntent();
        Uri uri = new Uri.Builder().scheme("content").authority("org.example.messenger.files")
                .appendPath(asked.getStringExtra("file"))
                .appendPath(asked.getStringExtra("name")).build();
        Intent open = new Intent(Intent.ACTION_VIEW)
                .setDataAndType(uri, asked.getStringExtra("type"))
                .setPackage(asked.getStringExtra("app"));
        if (!asked.hasExtra("secret")) open.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
        // In the task of the chat, as most apps do it.
        startActivity(open);
        finish();
    }
}
