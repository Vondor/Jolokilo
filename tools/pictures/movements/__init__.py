# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The movement pictures: the project's own drawings, not traced from any picture.

Each exercise has two steps, each on a sheet of 460 x 430. One that is held has
the same drawing for both and becomes a single picture. Every file in this
folder is one batch and becomes a Dart file and two test images of its own, so
several batches can be drawn at the same time. After a change run

    python3 tools/convert_pictures.py

To add exercises, make a new file here: one function per exercise, named after
its permanent key, that takes `lowered` (True for step 1, the weight down), and
`MOVEMENTS = drawn(...)` at the end. The parts are in ../parts.py. Only the short
list lib/pictures/movements.g.dart is shared: after a merge write it again.

An exercise that looks the same as one drawn here needs no function, only a line
in lib/pictures/shared_movements.dart.
"""

import importlib
import pkgutil

BATCHES = {
    name: importlib.import_module(f"{__name__}.{name}").MOVEMENTS
    for name in sorted(module.name for module in pkgutil.iter_modules(__path__))
}

MOVEMENTS = {key: draw for drawings in BATCHES.values() for key, draw in drawings.items()}
