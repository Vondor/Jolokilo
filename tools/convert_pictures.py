#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Turns the drawings in tools/pictures/ into the Dart data the app paints.

    python3 tools/convert_pictures.py            writes the files lib/pictures/**/*.g.dart
    python3 tools/convert_pictures.py --check    fails if one of them is out of date

The body is drawings.g.dart. Every batch of movements has a file of its own in
movements/, and movements.g.dart puts them together.

The app needs no picture files and no package to read them this way.
"""

import sys
from pathlib import Path

from pictures import body, movements, parts

TARGET = Path(__file__).resolve().parent.parent / "lib/pictures"

HEADER = [
    # REUSE-IgnoreStart
    "// SPDX-FileCopyrightText: 2026 Jolokilo contributors",
    "// SPDX-License-Identifier: GPL-3.0-or-later",
    # REUSE-IgnoreEnd
    "//",
    "// Written by tools/convert_pictures.py from tools/pictures/. Do not edit.",
    "// dart format off",
    "",
]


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


def body_file():
    x, y, width, height = body.VIEW
    middle_x, middle_y, half_width, half_height = body.HEAD
    head = (middle_x - half_width, middle_y - half_height, 2 * half_width, 2 * half_height)
    return [
        "import 'dart:ui';",
        "",
        "import 'muscle.dart';",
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
    ]


def dart_name(batch):
    first, *others = batch.split("_")
    return first + "".join(word.capitalize() for word in others)


def steps(movement):
    """Weight down, then up; a position that is held has only one step."""
    down, up = movement(True), movement(False)
    return [down] if down == up else [down, up]


def batch_file(batch, drawings):
    yield "import '../shapes.dart';"
    yield ""
    yield f"const {dart_name(batch)} = <String, List<List<PictureShape>>>{{"
    for key, movement in drawings.items():
        yield f"  '{key}': ["
        for shapes in steps(movement):
            yield "    ["
            yield from (f"      {dart_shape(shape)}," for shape in shapes)
            yield "    ],"
        yield "  ],"
    yield "};"


def list_file(batches):
    return [
        "import 'dart:ui';",
        "",
        *(f"import 'movements/{batch}.g.dart';" for batch in batches),
        "import 'shapes.dart';",
        "",
        f"const movementSheet = Size({dart_numbers(parts.SHEET)});",
        "",
        "/// The movement pictures by the file in tools/pictures/movements/ they come from.",
        "const movementBatches = <String, Map<String, List<List<PictureShape>>>>{",
        *(f"  '{batch}': {dart_name(batch)}," for batch in batches),
        "};",
        "",
        "/// The two steps of each exercise that has a movement picture, or the one",
        "/// position of an exercise that is held. An exercise drawn in two batches does",
        "/// not compile.",
        "const movements = <String, List<List<PictureShape>>>{",
        *(f"  ...{dart_name(batch)}," for batch in batches),
        "};",
    ]


def dart_files():
    """What each file in lib/pictures/ has to contain."""
    files = {"drawings.g.dart": body_file(), "movements.g.dart": list_file(movements.BATCHES)}
    for batch, drawings in movements.BATCHES.items():
        files[f"movements/{batch}.g.dart"] = batch_file(batch, drawings)
    return {name: "\n".join([*HEADER, *lines, ""]) for name, lines in files.items()}


def outdated(folder):
    """The files that are missing, wrong or left over from a batch that is gone."""
    files = dart_files()
    found = {
        path.relative_to(folder).as_posix(): path.read_text(encoding="utf-8")
        for path in folder.rglob("*.g.dart")
    }
    return sorted(name for name in files.keys() | found if files.get(name) != found.get(name))


def main(arguments):
    if arguments == ["--check"]:
        if wrong := outdated(TARGET):
            sys.exit(f"Out of date: {', '.join(wrong)}. Run: python3 tools/convert_pictures.py")
        return
    if arguments:
        sys.exit(__doc__)
    files = dart_files()
    for name in outdated(TARGET):
        path = TARGET / name
        if name in files:
            path.parent.mkdir(exist_ok=True)
            path.write_text(files[name], encoding="utf-8")
        else:
            path.unlink()


if __name__ == "__main__":
    main(sys.argv[1:])
