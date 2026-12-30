#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Makes the app's exercise list out of free-exercise-db.

    python3 tools/convert_exercises.py                        writes the list
    python3 tools/convert_exercises.py --take exercises.json  a new source first

The second form reads dist/exercises.json of the version named in SOURCE,
checks it and keeps only what we use in tools/exercises/source.json: no
pictures, no instruction texts. The rules are in tools/exercises/rules.py, our
own names and checked muscles in tools/exercises/basics.py; docs/EXERCISES.md
explains them.
"""

import argparse
import hashlib
import json
import re
import sys
from pathlib import Path

from exercises import rules
from exercises.basics import BASICS

ROOT = Path(__file__).resolve().parent.parent
TAKEN = ROOT / "tools/exercises/source.json"
LIST = ROOT / "assets/exercises/exercises.json"
VERSION = ROOT / "lib/data/exercises/exercise_list_version.g.dart"

SOURCE = {
    "url": "https://github.com/yuhonas/free-exercise-db",
    "commit": "a304abf2afcf2d2e89db658431f2a1ae52b5ebf1",
    "sha256": "92bc8e1dc8f083023edfdf3e10eae7e829e9f64d3d3631d7d268b438b38dc248",
}

# Entries the source gave a new id: new id -> id our key was made from.
RENAMED = {}

FORCES = {"push", "pull", "static"}
CATEGORIES = {
    "strength", "powerlifting", "olympic weightlifting", "strongman", "plyometrics",
    "stretching", "cardio",
}
MUSCLES = set(rules.AREAS) | {"shoulders", "abdominals"}


class BadSource(ValueError):
    pass


def check(entry):
    """The parts of an entry we use, or BadSource. The file is not trusted."""

    def need(is_right, what):
        if not is_right:
            raise BadSource(f"{what}: {str(entry)[:200]!r}")

    need(isinstance(entry, dict), "not an entry")
    for field in ("id", "name", "force", "category", "equipment"):
        need(isinstance(entry.get(field), str), f"{field} is not a text")
    need(re.fullmatch(r"[A-Za-z0-9_-]{1,80}", entry["id"]), "odd id")
    need(re.fullmatch(r"[A-Za-z0-9/(][A-Za-z0-9 /()',.-]{1,79}", entry["name"]), "odd name")
    need(entry["force"] in FORCES, "unknown force")
    need(entry["category"] in CATEGORIES, "unknown category")
    need(entry["equipment"] in rules.EQUIPMENT, "unknown equipment")
    for field in ("primaryMuscles", "secondaryMuscles"):
        found = entry.get(field)
        need(isinstance(found, list) and all(isinstance(m, str) for m in found), f"{field} is no list")
        need(set(found) <= MUSCLES, f"unknown muscle in {field}")
    need(entry["primaryMuscles"], "no main muscle")
    fields = ("id", "name", "force", "category", "equipment", "primaryMuscles", "secondaryMuscles")
    return {field: entry[field] for field in fields}


def take(data):
    """The checked strength exercises of the source, in the order of their ids."""
    entries = json.loads(data)
    if not isinstance(entries, list):
        raise BadSource("not a list")
    taken = [e for e in map(check, entries) if e["category"] not in rules.LEFT_OUT]
    taken.sort(key=lambda e: e["id"])
    if len({e["id"] for e in taken}) != len(taken):
        raise BadSource("an id comes twice")
    return taken


def lines(head, entries):
    """JSON with one entry per line, so that a change is easy to read."""
    rows = ",\n".join(json.dumps(e, ensure_ascii=False, separators=(",", ":")) for e in entries)
    start = json.dumps(head, ensure_ascii=False)[1:-1]
    return f'{{{start + ", " if start else ""}"exercises": [\n{rows}\n]}}\n'


def key_of(source_id):
    return re.sub(r"[^a-z0-9]+", "_", RENAMED.get(source_id, source_id).lower()).strip("_")


def convert(taken, basics=None):
    """Our list: the basic movements first, then the rest by name."""
    basics = BASICS if basics is None else basics
    by_id = {e["id"]: e for e in taken}
    basic_of = {b["source"]: key for key, b in basics.items()}
    variation_of = {v: key for key, b in basics.items() for v in b["variations"]}
    named = [b["source"] for b in basics.values()] + [
        v for b in basics.values() for v in b["variations"]
    ]
    if missing := sorted(set(named) - set(by_id)):
        raise BadSource(f"basics.py names entries the source does not have: {missing}")
    if len(set(named)) != len(named):
        raise BadSource("basics.py names an entry twice")

    def ours(entry):
        key = basic_of.get(entry["id"])
        parent = variation_of.get(entry["id"])
        checked = basics[key or parent]["checked"] if key or parent else None
        muscles = dict(checked or rules.muscles(entry))
        if parent and checked and entry["id"] in basics[parent]["without"]:
            del muscles[basics[parent]["without"][entry["id"]]]
        result = {
            "key": key or key_of(entry["id"]),
            "names": basics[key]["names"] if key else {"en": entry["name"]},
            "kind": rules.kind(entry),
            "equipment": rules.EQUIPMENT[entry["equipment"]],
            "check": "not_checked" if not checked else "checked" if key else "guess",
            "muscles": dict(sorted(muscles.items(), key=lambda m: (ROLES.index(m[1]), m[0]))),
        }
        if parent:
            result["variation_of"] = parent
        return result

    first = [ours(by_id[b["source"]]) | {"basic": True} for b in basics.values()]
    rest = [ours(e) for e in taken if e["id"] not in basic_of]
    rest.sort(key=lambda e: (e["names"]["en"].lower(), e["key"]))
    result = first + rest
    if len({e["key"] for e in result}) != len(result):
        raise BadSource("two exercises get the same key")
    return result


ROLES = ["main", "helping", "light"]


def broken_promises(old, new):
    """What the new list may not do to people who already use the old one."""
    kinds = {e["key"]: e["kind"] for e in new}
    for entry in old:
        key = entry["key"]
        if key not in kinds:
            yield f"{key} is gone; plans on phones point to it"
        elif kinds[key] != entry["kind"]:
            yield f"{key} is logged differently now ({entry['kind']} -> {kinds[key]})"


def list_text(taken):
    return lines({}, convert(taken))


def version_text(text):
    digest = hashlib.sha256(text.encode()).hexdigest()[:16]
    return f"""// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

// Written by tools/convert_exercises.py, never by hand.

/// Changes whenever the list changes, so that the app reads the list only then.
const exerciseListVersion = '{digest}';
"""


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--take", type=Path, metavar="FILE", help="dist/exercises.json of the source")
    parser.add_argument(
        "--nobody-has-it-yet",
        action="store_true",
        help="allow gone keys and changed kinds; only before the first build for people",
    )
    arguments = parser.parse_args()

    if arguments.take:
        data = arguments.take.read_bytes()
        if hashlib.sha256(data).hexdigest() != SOURCE["sha256"]:
            sys.exit("This is not the file of the version named in SOURCE.")
        TAKEN.write_text(lines({"source": SOURCE}, take(data)), encoding="utf-8")

    taken = json.loads(TAKEN.read_text(encoding="utf-8"))["exercises"]
    text = list_text(taken)
    new = json.loads(text)["exercises"]
    if LIST.exists() and not arguments.nobody_has_it_yet:
        old = json.loads(LIST.read_text(encoding="utf-8"))["exercises"]
        if problems := list(broken_promises(old, new)):
            sys.exit("\n".join(["Not written:", *problems]))
    LIST.parent.mkdir(parents=True, exist_ok=True)
    LIST.write_text(text, encoding="utf-8")
    VERSION.write_text(version_text(text), encoding="utf-8")
    states = [e["check"] for e in new]
    print(f"{len(new)} exercises:", {s: states.count(s) for s in dict.fromkeys(states)})


if __name__ == "__main__":
    main()
