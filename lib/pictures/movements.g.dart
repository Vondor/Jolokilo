// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// Written by tools/convert_pictures.py from tools/pictures/. Do not edit.
// dart format off

import 'dart:ui';

import 'movements/approved.g.dart';
import 'movements/batch_1.g.dart';
import 'movements/batch_2.g.dart';
import 'movements/batch_3.g.dart';
import 'movements/variations_2_core.g.dart';
import 'movements/variations_2_legs.g.dart';
import 'movements/variations_2_pull.g.dart';
import 'movements/variations_2_push.g.dart';
import 'movements/variations_3_core.g.dart';
import 'movements/variations_3_legs.g.dart';
import 'movements/variations_3_pull.g.dart';
import 'movements/variations_3_push.g.dart';
import 'movements/variations_4_core.g.dart';
import 'movements/variations_4_legs.g.dart';
import 'movements/variations_4_pull.g.dart';
import 'movements/variations_4_push.g.dart';
import 'movements/variations_5_core.g.dart';
import 'movements/variations_5_legs.g.dart';
import 'movements/variations_5_pull.g.dart';
import 'movements/variations_5_push.g.dart';
import 'movements/variations_6_jumps.g.dart';
import 'movements/variations_6_rest.g.dart';
import 'movements/variations_6_sideways.g.dart';
import 'movements/variations_6_strongman.g.dart';
import 'movements/variations_6_throws.g.dart';
import 'movements/variations_legs.g.dart';
import 'movements/variations_pull.g.dart';
import 'movements/variations_push.g.dart';
import 'shapes.dart';

const movementSheet = Size(460, 430);

/// The movement pictures by the file in tools/pictures/movements/ they come from.
const movementBatches = <String, Map<String, List<List<PictureShape>>>>{
  'approved': approved,
  'batch_1': batch1,
  'batch_2': batch2,
  'batch_3': batch3,
  'variations_2_core': variations2Core,
  'variations_2_legs': variations2Legs,
  'variations_2_pull': variations2Pull,
  'variations_2_push': variations2Push,
  'variations_3_core': variations3Core,
  'variations_3_legs': variations3Legs,
  'variations_3_pull': variations3Pull,
  'variations_3_push': variations3Push,
  'variations_4_core': variations4Core,
  'variations_4_legs': variations4Legs,
  'variations_4_pull': variations4Pull,
  'variations_4_push': variations4Push,
  'variations_5_core': variations5Core,
  'variations_5_legs': variations5Legs,
  'variations_5_pull': variations5Pull,
  'variations_5_push': variations5Push,
  'variations_6_jumps': variations6Jumps,
  'variations_6_rest': variations6Rest,
  'variations_6_sideways': variations6Sideways,
  'variations_6_strongman': variations6Strongman,
  'variations_6_throws': variations6Throws,
  'variations_legs': variationsLegs,
  'variations_pull': variationsPull,
  'variations_push': variationsPush,
};

/// The two steps of each exercise that has a movement picture, or the one
/// position of an exercise that is held. An exercise drawn in two batches does
/// not compile.
const movements = <String, List<List<PictureShape>>>{
  ...approved,
  ...batch1,
  ...batch2,
  ...batch3,
  ...variations2Core,
  ...variations2Legs,
  ...variations2Pull,
  ...variations2Push,
  ...variations3Core,
  ...variations3Legs,
  ...variations3Pull,
  ...variations3Push,
  ...variations4Core,
  ...variations4Legs,
  ...variations4Pull,
  ...variations4Push,
  ...variations5Core,
  ...variations5Legs,
  ...variations5Pull,
  ...variations5Push,
  ...variations6Jumps,
  ...variations6Rest,
  ...variations6Sideways,
  ...variations6Strongman,
  ...variations6Throws,
  ...variationsLegs,
  ...variationsPull,
  ...variationsPush,
};
