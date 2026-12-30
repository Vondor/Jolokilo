# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""python3 -m unittest discover -s tools

The signing needs a Java JDK and uses a throwaway key.
"""

import base64
import hashlib
import os
import re
import shutil
import subprocess
import tempfile
import unittest
import zipfile
import zlib
from pathlib import Path

import check_play_bundle as c
import check_test_build

TOOLS = Path(c.__file__).parent
ROOT = TOOLS.parent


class Ids(unittest.TestCase):
    """Whoever changes one of these takes the app and its data from people's phones."""

    def test_the_id_in_the_store_never_changes(self):
        self.assertEqual(c.APP_ID, "de.serpentsoftware.jolokilo")
        text = (ROOT / "android/app/build.gradle.kts").read_text()
        self.assertEqual(
            re.findall(r"^\s*applicationId\w*\b.*$", text, re.M),
            ['        applicationId = "de.serpentsoftware.jolokilo"'],
        )

    def test_the_id_of_the_test_build_never_changes(self):
        self.assertEqual(check_test_build.APP_ID, "io.github.vondor.jolokilo.test")
        text = (TOOLS / "test-build/test-build.gradle").read_text()
        self.assertEqual(
            re.findall(r"applicationId.*", text),
            ["applicationId = 'io.github.vondor.jolokilo.test'"],
        )


def printed(digest, name="CN=Example"):
    pairs = ":".join(re.findall("..", digest.upper()))
    return f"Owner: {name}\n\t SHA1: 00:11\n\t SHA256: {pairs}\n"


class Signature(unittest.TestCase):
    ours, other = "a1" * 32, "b2" * 32
    names = ("base/dex/classes.dex", "META-INF/UPLOAD.SF", "META-INF/UPLOAD.RSA")

    def problems(self, text, names=names, verified="\njar verified.\n"):
        return list(c.signature_problems(names, verified, text, self.ours))

    def test_only_our_key_passes(self):
        self.assertEqual(self.problems(printed(self.ours)), [])
        self.assertEqual(len(self.problems(printed(self.other))), 1)
        self.assertEqual(len(self.problems(printed(self.ours) + printed(self.other))), 1)
        self.assertEqual(len(self.problems("")), 1)

    def test_a_debug_key_is_named(self):
        text = printed(self.other, "C=US, O=Android, CN=Android Debug")
        self.assertIn("is signed with a debug key", self.problems(text))

    def test_one_whole_signature(self):
        text = printed(self.ours)
        self.assertEqual(len(self.problems(text, [*self.names, "META-INF/B.EC"])), 1)
        self.assertEqual(len(self.problems(text, verified="jar is unsigned.")), 1)
        warned = "jar verified.\nThis jar contains unsigned entries which are not checked."
        self.assertEqual(len(self.problems(text, verified=warned)), 1)


class Content(unittest.TestCase):
    badging = (
        "package: name='de.serpentsoftware.jolokilo' versionCode='7' versionName='0.1.2' x='1'\n"
        "application-label:'Jolokilo'\napplication-label-de:'Jolokilo'\n"
    )

    def problems(self, old="", new=""):
        self.assertIn(old, self.badging)
        return list(c.identity_problems(self.badging.replace(old, new, 1), "0.1.2", 7))

    def test_id_version_and_name(self):
        self.assertEqual(self.problems(), [])
        for old, new in [
            ("de.serpentsoftware.jolokilo", "io.github.vondor.jolokilo.test"),
            ("'7'", "'8'"),
            ("0.1.2", "0.1.2-test"),
            ("-de:'Jolokilo'", "-de:'Jolokilo Test'"),
        ]:
            with self.subTest(new):
                self.assertEqual(len(self.problems(old, new)), 1)

    def test_no_second_module(self):
        names = ["base/manifest/AndroidManifest.xml", "BundleConfig.pb", "META-INF/MANIFEST.MF"]
        self.assertEqual(list(c.module_problems(names)), [])
        self.assertEqual(len(list(c.module_problems([*names, "more/dex/classes.dex"]))), 1)

    def test_the_licences_are_in_it(self):
        def problems(**files):
            with tempfile.TemporaryFile() as file:
                with zipfile.ZipFile(file, "w") as apk:
                    for name, content in files.items():
                        apk.writestr(getattr(c, name), content)
                return list(c.licence_problems(zipfile.ZipFile(file)))

        packer = zlib.compressobj(wbits=31)
        text = packer.compress(b"flutter\nsky_engine\n\nA licence\n---\nsqflite\n\nB") + packer.flush()
        self.assertEqual(problems(NOTICES=text, FONT_LICENCE="x"), [])
        self.assertEqual(len(problems(NOTICES=text)), 1)
        self.assertEqual(len(problems(FONT_LICENCE="x")), 1)
        self.assertEqual(len(problems(NOTICES=zlib.compress(b"flutter\n"), FONT_LICENCE="x")), 1)


@unittest.skipUnless(shutil.which("jarsigner") or "CI" in os.environ, "needs a Java JDK")
class Signing(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        folder = tempfile.TemporaryDirectory()
        cls.addClassCleanup(folder.cleanup)
        cls.folder = Path(folder.name)
        store = cls.folder / "key.p12"
        password = "only for this test"
        cls.java(
            "keytool", "-genkeypair", "-keystore", store, "-storetype", "PKCS12", "-alias", "upload",
            "-storepass", password, "-keyalg", "RSA", "-keysize", "2048", "-dname", "CN=Throwaway",
        )
        certificate = cls.java(
            "keytool", "-exportcert", "-keystore", store, "-alias", "upload", "-storepass", password
        )
        cls.fingerprint = hashlib.sha256(certificate).hexdigest()
        cls.secrets = {
            "SIGNING_KEYSTORE_B64": base64.b64encode(store.read_bytes()).decode(),
            "SIGNING_STORE_PASSWORD": password,
            "SIGNING_KEY_PASSWORD": password,
            "SIGNING_KEY_ALIAS": "upload",
        }
        cls.bundle = cls.folder / "unsigned.aab"
        with zipfile.ZipFile(cls.bundle, "w") as file:
            file.writestr("base/dex/classes.dex", "code")

    @staticmethod
    def java(*command):
        return subprocess.run(command, check=True, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL).stdout

    def sign(self, bundle=None, fingerprint=None, **changed):
        signed = self.folder / "signed.aab"
        signed.unlink(missing_ok=True)
        temporary = self.folder / "temporary"
        temporary.mkdir(exist_ok=True)
        done = subprocess.run(
            ["sh", TOOLS / "ci-sign-play-bundle.sh", bundle or self.bundle, signed,
             fingerprint or self.fingerprint],
            env={**os.environ, **self.secrets, "TMPDIR": str(temporary), **changed},
            capture_output=True, text=True,
        )
        said = done.stdout + done.stderr
        for secret in list(self.secrets.values())[:2] + [self.fingerprint]:
            self.assertNotIn(secret, said)
        self.assertEqual(list(temporary.iterdir()), [], "the key file is still there")
        self.assertEqual(signed.exists(), done.returncode == 0)
        return signed if done.returncode == 0 else said

    def problems(self, signed):
        # The real words of the tools, also in a computer that speaks German.
        verified, printed_ = (
            self.java(tool, "-J-Duser.language=en", *more, signed).decode()
            for tool, *more in (("jarsigner", "-verify"), ("keytool", "-printcert", "-jarfile"))
        )
        names = zipfile.ZipFile(signed).namelist()
        return list(c.signature_problems(names, verified, printed_, self.fingerprint))

    def test_the_right_key_signs_once(self):
        signed = self.sign()
        self.assertEqual(self.problems(signed), [])
        again = self.sign(bundle=shutil.copy(signed, self.folder / "again.aab"))
        self.assertIn("has a signature already", again)

    def test_a_file_added_after_signing_is_noticed(self):
        signed = self.sign()
        with zipfile.ZipFile(signed, "a") as file:
            file.writestr("base/dex/classes2.dex", "more code")
        self.assertIn("is not signed, or not completely", self.problems(signed))

    def test_any_other_key_or_a_missing_secret_is_refused(self):
        self.assertIn("not the upload key", self.sign(fingerprint="a" * 64))
        self.assertIn("can't be opened", self.sign(SIGNING_STORE_PASSWORD="wrong"))
        self.assertIn("can't be opened", self.sign(SIGNING_KEY_ALIAS="other"))
        self.assertIn("not base64", self.sign(SIGNING_KEYSTORE_B64="?"))
        for name in self.secrets:
            self.assertIn(f"{name} is empty", self.sign(**{name: ""}))


if __name__ == "__main__":
    unittest.main()
