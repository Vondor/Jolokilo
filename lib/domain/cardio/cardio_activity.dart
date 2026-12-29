// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// What the user can choose for cardio (2.8), in the order of the picture. The
/// database holds [stored]; a stored name never changes.
enum CardioActivity {
  running('running'),
  cycling('cycling', metresPerTap: 1000),
  rowing('rowing'),
  walking('walking'),
  swimming('swimming'),
  other('other');

  const CardioActivity(this.stored, {this.metresPerTap = 100});

  final String stored;

  /// What one tap on plus adds to the distance.
  final int metresPerTap;

  /// An activity that this version does not know is an "other" one.
  static CardioActivity of(String stored) =>
      values.firstWhere((it) => it.stored == stored, orElse: () => other);
}

/// What the page shows before anybody has ever saved cardio; our own choice.
const firstCardioSeconds = 30 * 60;
