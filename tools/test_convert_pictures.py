# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""python3 -m unittest discover -s tools"""

import math
import re
import shutil
import tempfile
import unittest
from pathlib import Path

import convert_pictures as c
from pictures import movements
from pictures import parts as m
from pictures.movements.batch_1 import romanian_deadlift, row


class Pictures(unittest.TestCase):
    def test_the_app_has_the_newest_drawings(self):
        self.assertEqual(c.outdated(c.TARGET), [], "Run: python3 tools/convert_pictures.py")

    def test_a_wrong_a_missing_and_a_left_over_file_are_found(self):
        with tempfile.TemporaryDirectory() as folder:
            copy = Path(folder) / "pictures"
            shutil.copytree(c.TARGET, copy)
            (copy / "movements/batch_1.g.dart").write_text("", encoding="utf-8")
            (copy / "movements.g.dart").unlink()
            (copy / "movements/gone.g.dart").write_text("", encoding="utf-8")
            self.assertEqual(
                c.outdated(copy),
                ["movements.g.dart", "movements/batch_1.g.dart", "movements/gone.g.dart"],
            )

    def test_no_exercise_is_drawn_twice(self):
        keys = [key for drawings in movements.BATCHES.values() for key in drawings]
        self.assertEqual(len(keys), len(set(keys)))

    def test_only_a_held_exercise_has_a_single_step(self):
        held = [key for key, draw in movements.MOVEMENTS.items() if len(c.steps(draw)) == 1]
        self.assertEqual(held, ["plank"])

    def test_a_closed_curve_passes_through_every_point_and_ends_at_the_start(self):
        points = [(0, 0), (10, 0), (10, 10), (0, 10)]
        numbers = c.closed_curve(points, 0.17)
        self.assertEqual(len(numbers), 2 + 6 * len(points))
        pieces = [tuple(numbers[i : i + 2]) for i in range(6, len(numbers), 6)]
        self.assertEqual(pieces, points[1:] + points[:1])

    def test_a_straight_run_stays_straight(self):
        numbers = c.closed_curve([(0, 0), (10, 0), (20, 0), (10, 10)], 0.13)
        self.assertEqual([numbers[9], numbers[13]], [0, 0])

    def test_numbers_are_short(self):
        self.assertEqual(c.dart_numbers([1, 2.0, -0.04, 3.16]), "1, 2, 0, 3.2")

    def test_an_unknown_shape_stops_the_converter(self):
        with self.assertRaises(ValueError):
            c.dart_shape(("star", "figure", [], 0))

    def test_every_muscle_of_the_app_is_drawn(self):
        source = (c.TARGET / "muscle.dart").read_text(encoding="utf-8")
        names = re.findall(r"^  (\w+),", source.split("enum Muscle {")[1].split("}")[0], re.M)
        drawn = {m for m, _ in c.body.FRONT + c.body.BACK if m}
        self.assertEqual(len(names), 17)
        self.assertEqual(drawn, set(names))


def seated_cable_row(lowered):
    """Not in the app yet: shows how little a new movement needs."""
    hip = (150, 312)
    hand = m.hang(hip, 88, -12) if lowered else (212, 258)
    body = m.pose(hip, 88, hand, m.leg(hip, (326, 330), 80), elbow=-1)
    held = m.cable((430, 236), hand)
    seat = m.bench((120, 345), (250, 345), 140, 230)
    return m.draw(body, [*seat, *held.behind], front=held.front)


VARIATIONS = {
    "with dumbbells": lambda lowered: romanian_deadlift(lowered, load=m.dumbbell),
    "with a small plate": lambda lowered: row(lowered, load=lambda at: m.barbell(at, 30)),
    "seated cable row": seated_cable_row,
}


def limbs(shapes):
    """The lengths of the parts of the figure: {(width of the line, part): lengths}."""
    found = {}
    for kind, ink, points, width in shapes:
        if kind == "line" and ink == m.FIGURE:
            for part, ends in enumerate(zip(points, points[1:])):
                found.setdefault((width, part), []).append(math.dist(*ends))
    return found


def edges(shape):
    """Left, top, right and bottom of a shape."""
    kind, _, place, size = shape
    if kind == "bar":
        x, y, width, height = place
        return x, y, x + width, y + height
    points = [place] if kind == "dot" else place
    reach = {"dot": size, "line": size / 2}.get(kind, 0)
    xs, ys = zip(*points)
    return min(xs) - reach, min(ys) - reach, max(xs) + reach, max(ys) + reach


class Movements(unittest.TestCase):
    # Approved as they are (D-006): in the bench press the elbows point at the
    # viewer, so the arms look shorter, and the squat was placed by hand.
    ROUNDED = {"bench_press": 30, "squat": 5}

    def steps(self):
        for drawings in (*movements.BATCHES.values(), VARIATIONS):
            for name, movement in drawings.items():
                yield name, movement(True), movement(False)

    def test_limbs_are_equally_long_in_both_steps(self):
        for name, *steps in self.steps():
            first, second = map(limbs, steps)
            self.assertEqual(first.keys(), second.keys(), name)
            for part in first:
                lengths = first[part] + second[part]
                difference = max(lengths) - min(lengths)
                self.assertLess(difference, self.ROUNDED.get(name, 0.01), f"{name}, {part}")

    def test_nothing_leaves_the_sheet(self):
        width, height = m.SHEET
        for name, *steps in self.steps():
            for shape in [shape for step in steps for shape in step]:
                left, top, right, bottom = edges(shape)
                inside = left >= 4 and top >= 4 and right <= width - 4 and bottom <= height - 4
                self.assertTrue(inside, f"{name}: {shape}")

    def test_only_the_floor_is_as_low_as_the_floor(self):
        floor = edges(m.FLOOR)[1]
        for name, *steps in self.steps():
            for shape in [shape for step in steps for shape in step[1:]]:
                self.assertLessEqual(edges(shape)[3], floor + 1.5, f"{name}: {shape}")

    def test_nothing_covers_the_number_of_the_step(self):
        # Middle and radius as in lib/pictures/exercise_picture.dart.
        for name, *steps in self.steps():
            for shape in [shape for step in steps for shape in step]:
                left, top, _, _ = edges(shape)
                self.assertFalse(left < 42 + 24 and top < 40 + 24, f"{name}: {shape}")

    def test_a_limb_that_is_too_short_stops_the_drawing(self):
        with self.assertRaises(ValueError):
            m.leg((200, 100), (200, 386))


if __name__ == "__main__":
    unittest.main()
