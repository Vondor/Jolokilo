// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../l10n/generated/app_localizations.dart';
import 'muscle.dart';

/// The words for the body picture, seen and read aloud.
extension PictureTexts on AppLocalizations {
  String muscle(Muscle muscle) => switch (muscle) {
    Muscle.upperBack => pictureMuscleUpperBack,
    Muscle.frontShoulders => pictureMuscleFrontShoulders,
    Muscle.sideShoulders => pictureMuscleSideShoulders,
    Muscle.rearShoulders => pictureMuscleRearShoulders,
    Muscle.chest => pictureMuscleChest,
    Muscle.biceps => pictureMuscleBiceps,
    Muscle.triceps => pictureMuscleTriceps,
    Muscle.forearms => pictureMuscleForearms,
    Muscle.abs => pictureMuscleAbs,
    Muscle.sideAbs => pictureMuscleSideAbs,
    Muscle.lats => pictureMuscleLats,
    Muscle.lowerBack => pictureMuscleLowerBack,
    Muscle.glutes => pictureMuscleGlutes,
    Muscle.frontThighs => pictureMuscleFrontThighs,
    Muscle.backThighs => pictureMuscleBackThighs,
    Muscle.innerThighs => pictureMuscleInnerThighs,
    Muscle.calves => pictureMuscleCalves,
  };

  String muscleMark(MuscleMark mark) => switch (mark) {
    MuscleMark.main => pictureMarkMain,
    MuscleMark.helping => pictureMarkHelping,
    MuscleMark.light => pictureMarkLight,
    MuscleMark.notTrained => pictureMarkNotTrained,
    MuscleMark.little => pictureMarkLittle,
    MuscleMark.enough => pictureMarkEnough,
    MuscleMark.lot => pictureMarkLot,
    MuscleMark.maybeTooMuch => pictureMarkMaybeTooMuch,
  };

  /// The whole body picture in words: every marked muscle by name.
  String bodyPicture(Map<Muscle, MuscleMark> marks) {
    final groups = [
      for (final mark in MuscleMark.values)
        if (marks.containsValue(mark))
          '${muscleMark(mark)}: ${[for (final name in Muscle.values)
            if (marks[name] == mark) muscle(name)].join(', ')}.',
    ];
    return pictureBody(groups.isEmpty ? pictureBodyNoMark : groups.join(' '));
  }
}
