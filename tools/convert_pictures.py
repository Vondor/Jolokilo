#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Turns the drawings in tools/pictures/ into the Dart data the app paints.

    python3 tools/convert_pictures.py            writes lib/pictures/drawings.g.dart
    python3 tools/convert_pictures.py --check    fails if that file is out of date

The app needs no picture files and no package to read them this way.
"""

import sys
from pathlib import Path

from pictures import body, movements

TARGET = Path(__file__).resolve().parent.parent / "lib/pictures/drawings.g.dart"


def closed_curve(points, swing):
    """The start point, then control, control and end point of each piece."""
    numbers = list(points[0])
    count = len(points)
    for i in range(count):
        before, start = points[i - 1], points[i]
        end, after = points[(i + 1) % count], points[(i + 2) % count]
        numbers += [start[k] + (end[k] - before[k]) * swing for k in (0, 1)]
        numbers += [end[k] - (after[k] - start[k]) * swing for k in (0, 1)]
        numbers += end
    return numbers


def dart_numbers(numbers):
    """One decimal: a tenth of a unit is far below one pixel on a phone."""
    return ", ".join(f"{n:.1f}".replace("-0.0", "0.0").removesuffix(".0") for n in numbers)


def flat(points):
    return [n for point in points for n in point]


def dart_shape(shape):
    kind, ink, place, size = shape
    ink = f"PictureInk.{ink}"
    if kind == "line":
        return f"StrokeShape({ink}, [{dart_numbers(flat(place))}], {size})"
    if kind == "polygon":
        return f"PolygonShape({ink}, [{dart_numbers(flat(place))}])"
    if kind == "curve":
        return f"CurveShape({ink}, [{dart_numbers(closed_curve(place, size))}])"
    if kind == "dot":
        return f"DotShape({ink}, {dart_numbers(place)}, {size})"
    if kind == "bar":
        return f"BarShape({ink}, {dart_numbers(place)}, {size})"
    raise ValueError(f"unknown shape: {kind}")


def dart_muscles(name, shapes):
    yield f"const {name} = <(Muscle?, List<double>)>["
    for muscle, points in shapes:
        curve = dart_numbers(closed_curve(points, body.MUSCLE_CURVE))
        yield f"  ({f'Muscle.{muscle}' if muscle else 'null'}, [{curve}]),"
    yield "];"


def dart_file():
    x, y, width, height = body.VIEW
    middle_x, middle_y, half_width, half_height = body.HEAD
    head = (middle_x - half_width, middle_y - half_height, 2 * half_width, 2 * half_height)
    lines = [
        # REUSE-IgnoreStart
        "// SPDX-FileCopyrightText: 2026 Jolokilo contributors",
        "// SPDX-License-Identifier: GPL-3.0-or-later",
        # REUSE-IgnoreEnd
        "//",
        "// Written by tools/convert_pictures.py from tools/pictures/. Do not edit.",
        "// dart format off",
        "",
        "import 'dart:ui';",
        "",
        "import 'muscle.dart';",
        "import 'shapes.dart';",
        "",
        f"const bodyView = Rect.fromLTWH({dart_numbers((x, y, width, height))});",
        f"const bodyFrontX = {body.FRONT_X}.0;",
        f"const bodyBackX = {body.BACK_X}.0;",
        f"const bodyHead = Rect.fromLTWH({dart_numbers(head)});",
        f"const bodyNeck = Rect.fromLTWH({dart_numbers(body.NECK)});",
        "",
        "const bodySilhouette = <List<double>>[",
        *(f"  [{dart_numbers(closed_curve(p, body.SILHOUETTE_CURVE))}]," for p in body.SILHOUETTE),
        "];",
        "",
        *dart_muscles("bodyFront", body.FRONT),
        "",
        *dart_muscles("bodyBack", body.BACK),
        "",
        f"const movementSheet = Size({dart_numbers(movements.SHEET)});",
        "",
        "/// The two steps of each exercise that has a movement picture.",
        "const movements = <String, List<List<PictureShape>>>{",
    ]
    for key, step in movements.MOVEMENTS.items():
        lines.append(f"  '{key}': [")
        for lowered in (True, False):
            lines += ["    [", *(f"      {dart_shape(s)}," for s in step(lowered)), "    ],"]
        lines.append("  ],")
    return "\n".join([*lines, "};", ""])


def main(arguments):
    new = dart_file()
    if arguments == ["--check"]:
        if TARGET.read_text(encoding="utf-8") != new:
            sys.exit(f"{TARGET} is out of date. Run: python3 tools/convert_pictures.py")
        return
    if arguments:
        sys.exit(__doc__)
    TARGET.write_text(new, encoding="utf-8")


if __name__ == "__main__":
    main(sys.argv[1:])
