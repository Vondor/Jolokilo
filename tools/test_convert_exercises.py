# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""python3 -m unittest discover -s tools"""

import json
import re
import unittest

import convert_exercises as c
from exercises import rules
from exercises.basics import BASICS
from pictures.movements import MOVEMENTS

ENTRY = {
    "id": "Made_Up_Press",
    "name": "Made Up Press",
    "force": "push",
    "category": "strength",
    "equipment": "barbell",
    "primaryMuscles": ["chest"],
    "secondaryMuscles": ["shoulders"],
}


def entry(**changes):
    return ENTRY | changes


class Exercises(unittest.TestCase):
    def setUp(self):
        taken = json.loads(c.TAKEN.read_text(encoding="utf-8"))
        self.source, self.taken = taken["source"], taken["exercises"]
        self.text = c.LIST.read_text(encoding="utf-8")
        self.list = {e["key"]: e for e in json.loads(self.text)["exercises"]}

    def test_the_app_has_the_newest_list(self):
        self.assertEqual(self.text, c.list_text(self.taken), "Run: python3 tools/convert_exercises.py")
        self.assertEqual(c.VERSION.read_text(encoding="utf-8"), c.version_text(self.text))

    def test_the_source_is_the_named_version_without_texts_and_pictures(self):
        self.assertEqual(self.source, c.SOURCE)
        self.assertEqual({k for e in self.taken for k in e}, set(ENTRY))
        self.assertEqual(c.take(json.dumps(self.taken)), self.taken)
        self.assertIn(c.SOURCE["commit"], (c.ROOT / "docs/THIRD_PARTY.md").read_text(encoding="utf-8"))

    def test_basic_movements_are_named_in_three_languages(self):
        basics = {k: e for k, e in self.list.items() if e.get("basic")}
        self.assertEqual(set(basics), set(BASICS))
        # Pull-up and lat pulldown are one movement with two entries.
        self.assertEqual(len(basics), 30 + 1)
        for language in ("en", "de", "pl"):
            names = [e["names"][language].strip() for e in basics.values()]
            self.assertTrue(all(names))
            self.assertEqual(len(set(names)), len(names), language)

    def test_every_movement_with_a_picture_is_in_the_list(self):
        self.assertLessEqual(set(MOVEMENTS), set(self.list))

    def test_every_basic_movement_has_a_picture(self):
        self.assertLessEqual(set(BASICS), set(MOVEMENTS))

    def test_only_muscles_from_studies_are_called_checked(self):
        for e in self.list.values():
            own = BASICS.get(e["key"], {}).get("checked")
            parents = BASICS.get(e.get("variation_of"), {}).get("checked")
            self.assertEqual(e["check"], "checked" if own else "guess" if parents else "not_checked")
        self.assertEqual(
            self.list["squat"]["muscles"],
            {"front_thighs": "main", "glutes": "main", "inner_thighs": "main",
             "lower_back": "helping", "back_thighs": "light"},
        )

    def test_a_variation_can_leave_out_a_muscle(self):
        self.assertIn("lower_back", self.list["row"]["muscles"])
        self.assertIn("lower_back", self.list["t_bar_row_with_handle"]["muscles"])
        self.assertNotIn("lower_back", self.list["lying_t_bar_row"]["muscles"])
        for basic in BASICS.values():
            self.assertLessEqual(set(basic["without"]), set(basic["variations"]))
            self.assertLessEqual(set(basic["without"].values()), set(basic["checked"] or {}))

    def test_the_documents_say_what_the_list_says(self):
        """RESEARCH.md for people who ask why, EXERCISES.md for those who build."""
        def areas(entry, role):
            found = [m.replace("_", " ") for m, r in entry["muscles"].items() if r == role]
            return ", ".join(found) or "-"

        research = (c.ROOT / "docs/RESEARCH.md").read_text(encoding="utf-8")
        exercises = (c.ROOT / "docs/EXERCISES.md").read_text(encoding="utf-8")
        for key in BASICS:
            entry = self.list[key]
            roles = " | ".join(areas(entry, role) for role in c.ROLES)
            sure = "Likely" if entry["check"] == "checked" else "Guess"
            self.assertIn(f"\n| {entry['names']['en']} | {roles} | {sure} | ", research)
            count = len(BASICS[key]["variations"])
            self.assertRegex(exercises, rf"\n\| `{key}` \|.* \| {re.escape(roles)} \| {count} \|\n")

    def test_the_app_knows_every_muscle(self):
        dart = (c.ROOT / "lib/domain/model/choices.dart").read_text(encoding="utf-8")
        known = set(re.findall(r"\('(\w+)'\)", dart.split("enum TrainedMuscle")[1].split("const ")[0]))
        self.assertEqual(len(known), 17 + 2)
        self.assertLessEqual({m for e in self.list.values() for m in e["muscles"]}, known)

    def test_shoulders_and_belly_become_areas(self):
        for name, force, main, area in [
            ("Made Up Press", "push", "shoulders", "front_shoulders"),
            ("Made Up Row", "pull", "shoulders", "rear_shoulders"),
            ("Side Lateral Raise", "push", "shoulders", "side_shoulders"),
            ("Lying Rear Lateral Raise", "push", "shoulders", "rear_shoulders"),
            ("Made Up Crunch", "pull", "abdominals", "abs"),
            ("Made Up Side Bend", "pull", "abdominals", "side_abs"),
        ]:
            with self.subTest(name):
                made_up = entry(name=name, force=force, primaryMuscles=[main], secondaryMuscles=[])
                self.assertEqual(rules.muscles(made_up), {area: "main"})

    def test_an_area_named_twice_keeps_the_stronger_role(self):
        made_up = entry(primaryMuscles=["traps"], secondaryMuscles=["middle back", "neck"])
        self.assertEqual(rules.muscles(made_up), {"upper_back": "main", "neck": "helping"})

    def test_what_is_logged(self):
        for changes, kind in [
            ({}, "weight_reps"),
            ({"force": "static"}, "seconds"),
            ({"equipment": "body only"}, "reps"),
            ({"equipment": "other"}, "weight_reps"),
            ({"equipment": "other", "category": "plyometrics"}, "reps"),
        ]:
            self.assertEqual(rules.kind(entry(**changes)), kind)
        ids = {e["id"] for e in self.taken}
        self.assertLessEqual(rules.OTHER_WITHOUT_KILOS | set(rules.KIND_BY_HAND), ids)

    def test_stretching_and_cardio_stay_out(self):
        entries = [entry(), entry(id="A", category="stretching"), entry(id="B", category="cardio")]
        self.assertEqual(c.take(json.dumps(entries)), [ENTRY])

    def test_texts_and_pictures_stay_out(self):
        self.assertEqual(c.take(json.dumps([entry(instructions=["x"], images=["y"])])), [ENTRY])

    def test_a_bad_source_stops_the_converter(self):
        for changes in [
            {"id": "../x"}, {"name": "<b>"}, {"name": "x\n"}, {"name": ""}, {"name": 1}, {"force": None},
            {"category": "new"}, {"equipment": "new"}, {"primaryMuscles": []},
            {"primaryMuscles": "chest"}, {"secondaryMuscles": ["new"]}, {"secondaryMuscles": [[]]},
        ]:
            with self.subTest(changes), self.assertRaises(c.BadSource):
                c.take(json.dumps([entry(**changes)]))
        for bad in ({}, ["x"], [ENTRY, ENTRY]):
            with self.subTest(bad), self.assertRaises(c.BadSource):
                c.take(json.dumps(bad))

    def test_two_entries_never_share_a_key(self):
        with self.assertRaises(c.BadSource):
            c.convert([entry(id="A_b"), entry(id="A-b")], basics={})

    def test_a_key_or_kind_people_use_does_not_change(self):
        old = [{"key": "a", "kind": "reps"}, {"key": "b", "kind": "reps"}]
        self.assertEqual(list(c.broken_promises(old, old + [{"key": "c", "kind": "reps"}])), [])
        self.assertEqual(len(list(c.broken_promises(old, [{"key": "a", "kind": "seconds"}]))), 2)


if __name__ == "__main__":
    unittest.main()
