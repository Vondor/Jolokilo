# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""python3 -m unittest discover -s tools"""

import unittest

import check_apk as c

GOOD = """package: name='org.example.app' versionCode='1' versionName='0.1.0'
minSdkVersion:'24'
targetSdkVersion:'36'
uses-permission: name='org.example.app.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION'
uses-permission: name='android.permission.INTERNET'
uses-permission: name='android.permission.VIBRATE'
"""
NO_BACKUP = "A: http://schemas.android.com/apk/res/android:allowBackup(0x01010280)=false"
NO_CLEARTEXT = "A: http://schemas.android.com/apk/res/android:usesCleartextTraffic(0x010104ec)=false"
MANIFEST = f"{NO_BACKUP}\n{NO_CLEARTEXT}"


class Manifest(unittest.TestCase):
    def problems(self, badging=GOOD, manifest=MANIFEST):
        return list(c.manifest_problems(badging, manifest))

    def test_a_good_app_passes(self):
        self.assertEqual(self.problems(), [])

    def test_of_the_network_only_the_internet_permission_passes(self):
        for name in ("ACCESS_NETWORK_STATE", "ACCESS_WIFI_STATE", "CHANGE_NETWORK_STATE"):
            extra = f"uses-permission: name='android.permission.{name}'\n"
            self.assertEqual(
                self.problems(GOOD + extra), [f"asks for the permission android.permission.{name}"]
            )

    def test_without_the_internet_permission_it_fails(self):
        less = "uses-permission: name='android.permission.INTERNET'\n"
        self.assertEqual(len(self.problems(GOOD.replace(less, ""))), 1)

    def test_unencrypted_connections_must_be_off(self):
        self.assertEqual(len(self.problems(manifest=NO_BACKUP)), 1)
        on = MANIFEST.replace(NO_CLEARTEXT, NO_CLEARTEXT.replace("false", "true"))
        self.assertEqual(len(self.problems(manifest=on)), 1)
        other = "\nA: http://schemas.android.com/apk/res/android:networkSecurityConfig(0x01010527)=@0x7f"
        self.assertEqual(len(self.problems(manifest=MANIFEST + other)), 1)

    def test_the_advertising_id_fails(self):
        extra = "uses-permission: name='com.google.android.gms.permission.AD_ID'\n"
        self.assertEqual(len(self.problems(GOOD + extra)), 1)

    def test_a_permission_only_for_newer_phones_fails_too(self):
        extra = "uses-permission-sdk-23: name='android.permission.CAMERA'\n"
        self.assertEqual(len(self.problems(GOOD + extra)), 1)

    def test_backup_must_be_off(self):
        self.assertEqual(len(self.problems(manifest=NO_CLEARTEXT)), 1)
        on = MANIFEST.replace(NO_BACKUP, NO_BACKUP.replace("false", "true"))
        self.assertEqual(len(self.problems(manifest=on)), 1)

    def test_other_android_versions_and_debug_builds_fail(self):
        self.assertEqual(len(self.problems(GOOD.replace("'24'", "'23'"))), 1)
        self.assertEqual(len(self.problems(GOOD.replace("'36'", "'35'"))), 1)
        self.assertEqual(len(self.problems(GOOD + "application-debuggable\n")), 1)


class Transfer(unittest.TestCase):
    def rules(self, ways=c.WAYS_OUT, domains=c.DOMAINS):
        lines = ["E: data-extraction-rules (line=1)"]
        for way in ways:
            lines.append(f"  E: {way} (line=2)")
            for domain in domains:
                lines += ["    E: exclude (line=3)", f'      A: domain="{domain}" (Raw: "")']
        return "\n".join(lines)

    def test_everything_shut_passes(self):
        self.assertEqual(list(c.transfer_problems(self.rules())), [])

    def test_a_missing_way_or_folder_fails(self):
        self.assertEqual(len(list(c.transfer_problems(self.rules(ways=c.WAYS_OUT[:1])))), 2)
        rules = self.rules(domains=c.DOMAINS - {"database"})
        self.assertEqual(len(list(c.transfer_problems(rules))), 3)

    def test_an_include_fails(self):
        rules = self.rules() + "\n    E: include (line=9)"
        self.assertEqual(len(list(c.transfer_problems(rules))), 1)


class Libraries(unittest.TestCase):
    def test_the_sqlite_of_the_tests_stays_out(self):
        names = ["lib/x86_64/libapp.so", "lib/x86_64/libflutter.so", "assets/sqlite.txt"]
        self.assertEqual(list(c.library_problems(names)), [])
        self.assertEqual(len(list(c.library_problems([*names, "lib/x86_64/libsqlite3.so"]))), 1)


if __name__ == "__main__":
    unittest.main()
