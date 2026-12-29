// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// The 17 muscle areas of the body picture, from the shoulders down.
///
/// The names are used in tools/pictures/body.py too. Renaming one there and
/// here is safe; what is stored in the database is decided by its own step.
enum Muscle {
  upperBack,
  frontShoulders,
  sideShoulders,
  rearShoulders,
  chest,
  biceps,
  triceps,
  forearms,
  abs,
  sideAbs,
  lats,
  lowerBack,
  glutes,
  frontThighs,
  backThighs,
  innerThighs,
  calves,
}

/// How a muscle is marked on the body picture.
enum MuscleMark {
  /// What an exercise or a plan trains.
  main,
  helping,
  light,

  /// How much a muscle was trained.
  notTrained,
  little,
  enough,
  lot,
  maybeTooMuch;

  static const usedKey = [main, helping, light];
  static const trainedKey = [notTrained, little, enough, lot];
}
