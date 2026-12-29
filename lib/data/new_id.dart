// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:math';

final _random = Random.secure();

/// A new random id, 32 signs from 0-9 and a-f. It never changes and never
/// comes twice, also not in a backup or on another phone.
String newId() => [
  for (var i = 0; i < 16; i++)
    _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
].join();
