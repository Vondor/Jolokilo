// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../domain/muscles/set_limits.dart';
import '../database.dart';

/// Setting of the user: from how many sets a week it is enough, and up to how
/// many. Without a row the values from studies hold.
const muscleLimitsSetting = 'muscle_limits';

/// The user's own limits, one pair for all muscles.
extension MuscleLimitsStore on JolokiloDatabase {
  Future<MuscleLimits> muscleLimits() async =>
      switch (await read.setting(muscleLimitsSetting)) {
        {'enough_from': final int from, 'enough_up_to': final int upTo} =>
          MuscleLimits(
            forAll:
                SetLimits.of(enoughFrom: from, enoughUpTo: upTo) ??
                SetLimits.standard,
          ),
        // Nothing this app wrote, so nothing it could understand.
        _ => const MuscleLimits(),
      };

  /// The values from studies are stored as "never changed", so that whoever
  /// goes back to them also gets better ones that a later version may bring.
  Future<void> setMuscleLimits(SetLimits limits) => write(
    (writer) => writer.setSetting(
      muscleLimitsSetting,
      limits == SetLimits.standard
          ? null
          : {
              'enough_from': limits.enoughFrom,
              'enough_up_to': limits.enoughUpTo,
            },
    ),
  );
}
