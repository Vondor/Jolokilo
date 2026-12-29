# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""python3 -m unittest discover -s tools"""

import re
import unittest

import convert_pictures as c


class Pictures(unittest.TestCase):
    def test_the_app_has_the_newest_drawings(self):
        self.assertEqual(
            c.TARGET.read_text(encoding="utf-8"),
            c.dart_file(),
            "Run: python3 tools/convert_pictures.py",
        )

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
        source = (c.TARGET.parent / "muscle.dart").read_text(encoding="utf-8")
        names = re.findall(r"^  (\w+),", source.split("enum Muscle {")[1].split("}")[0], re.M)
        drawn = {m for m, _ in c.body.FRONT + c.body.BACK if m}
        self.assertEqual(len(names), 17)
        self.assertEqual(drawn, set(names))


if __name__ == "__main__":
    unittest.main()
