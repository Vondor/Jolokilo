#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Takes the database out of a backup, without the app.

    pip install cryptography            # 44 or later, only for a locked one
    python3 tools/open_backup.py backup.jolokilo database.db

It asks for the password if the backup has one. It shows that the form written
down in docs/DATA_FORMAT.md, "The backup file", is enough to open every backup
with other programs, and the checks use it to look into what the app made.
"""

import getpass
import json
import sys
import unicodedata
import zlib
from pathlib import Path

MAGIC = b"JOLOKILO-BACKUP 1"
PROTECTION = "argon2id-chacha20-poly1305"
# The spaces of other scripts and layouts, which count as a usual one.
SPACES = "\u00a0\u1680\u202f\u205f\u3000" + "".join(map(chr, range(0x2000, 0x200B)))


class NotOpened(Exception):
    pass


def prepared(password):
    """What counts as the password, whatever keyboard it comes from."""
    password = password.translate({ord(it): " " for it in SPACES})
    return unicodedata.normalize("NFC", password).strip(" ")


def parts(content):
    """The two readable lines, what the second one says, and the database part."""
    if len(content) < 9 or b"%08x\n" % zlib.crc32(content[:-9]) != content[-9:]:
        raise NotOpened("The file is damaged or cut off, or it is no backup.")
    first, second, rest = content[:-9].split(b"\n", 2)
    if first != MAGIC:
        raise NotOpened(f"Another form: {first[:40]!r}")
    header = json.loads(second)
    if len(rest) != header["database_bytes"]:
        raise NotOpened("The file does not have the length it says.")
    return first + b"\n" + second + b"\n", header, rest


def database_of(content, password=None):
    """The database in the backup. `password()` is asked only if it is locked."""
    readable, header, locked = parts(content)
    if header["protection"] == "none":
        return locked
    if header["protection"] != PROTECTION:
        raise NotOpened(f"Locked in another way: {header['protection']}")
    from cryptography.exceptions import InvalidTag
    from cryptography.hazmat.primitives.ciphers.aead import ChaCha20Poly1305
    from cryptography.hazmat.primitives.kdf.argon2 import Argon2id

    key = Argon2id(
        salt=bytes.fromhex(header["salt"]),
        length=32,
        iterations=header["passes"],
        lanes=header["lanes"],
        memory_cost=header["memory_kib"],
    ).derive(prepared(password()).encode())
    try:
        nonce = bytes.fromhex(header["nonce"])
        return ChaCha20Poly1305(key).decrypt(nonce, locked, readable)
    except InvalidTag:
        raise NotOpened("Another password, or somebody changed the file.") from None


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    backup, database = map(Path, sys.argv[1:])
    try:
        content = database_of(backup.read_bytes(), lambda: getpass.getpass("Password: "))
    except NotOpened as error:
        sys.exit(str(error))
    except ImportError as error:
        sys.exit(f"{error}. Try: pip install cryptography")
    with database.open("xb") as file:  # Never over a file that is there.
        file.write(content)


if __name__ == "__main__":
    main()
