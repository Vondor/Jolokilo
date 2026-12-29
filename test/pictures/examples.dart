// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:jolokilo/l10n/generated/app_localizations.dart';
import 'package:jolokilo/pictures/muscle.dart';
import 'package:material_ui/material_ui.dart';

/// The example plan "Push" of the approved picture 1.5.
const push = {
  Muscle.chest: MuscleMark.main,
  Muscle.frontShoulders: MuscleMark.main,
  Muscle.sideShoulders: MuscleMark.main,
  Muscle.triceps: MuscleMark.main,
  Muscle.upperBack: MuscleMark.helping,
};

/// The squat of the approved picture 2.6, with all three marks.
const squat = {
  Muscle.frontThighs: MuscleMark.main,
  Muscle.glutes: MuscleMark.main,
  Muscle.innerThighs: MuscleMark.main,
  Muscle.lowerBack: MuscleMark.helping,
  Muscle.backThighs: MuscleMark.light,
  Muscle.calves: MuscleMark.light,
  Muscle.abs: MuscleMark.light,
};

/// The balance of the approved pictures 3.1 and 8.3, plus one muscle for each
/// mark that they do not show.
final balance = {
  for (final muscle in Muscle.values) muscle: MuscleMark.enough,
  Muscle.abs: MuscleMark.little,
  Muscle.innerThighs: MuscleMark.little,
  Muscle.lowerBack: MuscleMark.little,
  Muscle.sideAbs: MuscleMark.notTrained,
  Muscle.calves: MuscleMark.notTrained,
  Muscle.lats: MuscleMark.lot,
  Muscle.chest: MuscleMark.maybeTooMuch,
};

/// [child] on a plain page of [width], as a screen would show it.
Widget page(
  Widget child, {
  ThemeData? theme,
  Locale locale = const Locale('en'),
  double width = 350,
}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: theme,
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: Center(
      child: SizedBox(width: width, child: child),
    ),
  ),
);
