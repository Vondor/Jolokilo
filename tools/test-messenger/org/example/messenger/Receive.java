// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

package org.example.messenger;

import android.app.Activity;
import android.content.Intent;
import android.database.Cursor;
import android.net.Uri;
import android.os.Bundle;
import android.provider.OpenableColumns;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;

/**
 * Keeps the shared file as "received". Then "report" says its name and size as
 * the other app gave them, and whether more was possible than reading it.
 */
public class Receive extends Activity {
    @Override
    @SuppressWarnings("deprecation")
    protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        Uri uri = getIntent().getParcelableExtra(Intent.EXTRA_STREAM);
        StringBuilder report = new StringBuilder();
        try {
            try (Cursor cursor = getContentResolver().query(uri, null, null, null, null)) {
                cursor.moveToFirst();
                report.append("name=").append(text(cursor, OpenableColumns.DISPLAY_NAME))
                        .append("\nsize=").append(text(cursor, OpenableColumns.SIZE));
            }
            try (InputStream in = getContentResolver().openInputStream(uri);
                    OutputStream out = new FileOutputStream(new File(getFilesDir(), "received"))) {
                copy(in, out);
            }
            report.append("\nwrite=");
            try (OutputStream out = getContentResolver().openOutputStream(uri)) {
                report.append("possible");
            } catch (Exception error) {
                report.append("refused");
            }
            // The same place with another number: that is not what was shared.
            String address = uri.toString();
            char last = uri.getPathSegments().get(0).charAt(31);
            int place = address.indexOf(uri.getPathSegments().get(0)) + 31;
            Uri other = Uri.parse(address.substring(0, place) + (last == '0' ? '1' : '0')
                    + address.substring(place + 1));
            report.append("\nother=");
            try (InputStream in = getContentResolver().openInputStream(other)) {
                report.append("possible");
            } catch (SecurityException error) {
                report.append("refused");
            } catch (Exception error) {
                report.append(error.getClass().getSimpleName());
            }
        } catch (Exception error) {
            report.append("\nfailed=").append(error);
        }
        try (OutputStream out = new FileOutputStream(new File(getFilesDir(), "report"))) {
            out.write(report.toString().getBytes(StandardCharsets.UTF_8));
        } catch (Exception error) {
            throw new RuntimeException(error);
        }
        finish();
    }

    private static String text(Cursor cursor, String column) {
        return cursor.getString(cursor.getColumnIndexOrThrow(column));
    }

    static void copy(InputStream in, OutputStream out) throws java.io.IOException {
        byte[] buffer = new byte[65536];
        for (int count = in.read(buffer); count >= 0; count = in.read(buffer)) {
            out.write(buffer, 0, count);
        }
    }
}
