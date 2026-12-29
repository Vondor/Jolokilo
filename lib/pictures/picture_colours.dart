// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import 'muscle.dart';
import 'shapes.dart';

/// Every colour of the body and movement pictures. Those the rest of the app
/// uses too come from the theme.
///
/// A widget takes its set as a parameter; without one it follows the theme's
/// light or dark.
@immutable
class PictureColours {
  const PictureColours({
    required this.background,
    required this.body,
    required this.muscle,
    required this.dashes,
    required this.strong,
    required this.cardBorder,
  });

  /// What the app has a colour for comes from its theme, the rest is here.
  PictureColours._with(
    AppColors theme, {
    required this.body,
    required this.muscle,
    required this.strong,
  }) : background = theme.background,
       dashes = theme.ink,
       cardBorder = theme.line;

  static final light = PictureColours._with(
    AppColors.light,
    body: const Color(0xFFDDE1E5),
    muscle: const Color(0xFFC2C9CF),
    strong: AppColors.light.action,
  );

  static final dark = PictureColours._with(
    AppColors.dark,
    body: const Color(0xFF39444F),
    muscle: const Color(0xFF56626E),
    strong: const Color(0xFF2F9D69),
  );

  /// The set for the light or dark theme around [context].
  static PictureColours of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;

  /// What the body picture lies on: the gaps between the muscles and the
  /// inside of a muscle that was not trained.
  final Color background;

  /// The body, and a muscle without a mark.
  final Color body, muscle;

  /// The dashed line around a muscle that was not trained.
  final Color dashes;

  /// Main muscles, and muscles trained enough.
  final Color strong;

  /// The edge of the card under the movement pictures.
  final Color cardBorder;

  // The same in light and dark.
  static final _weak = AppColors.light.highlight;
  static const _light = Color(0xFFE3F2C4);
  static const _lot = Color(0xFF2F6F9F);
  static const _tooMuch = Color(0xFFE4572E);

  /// The stripes on a muscle that is maybe trained too much.
  static const stripes = Color(0xFF8F2A0D);

  /// Around the small square for "light", which is pale on white.
  static const lightEdge = Color(0xFF8FA36A);

  /// The movement pictures lie on a light card in both themes.
  static final card = AppColors.light.background;

  Color mark(MuscleMark? mark) => switch (mark) {
    null => muscle,
    MuscleMark.main || MuscleMark.enough => strong,
    MuscleMark.helping || MuscleMark.little => _weak,
    MuscleMark.light => _light,
    MuscleMark.notTrained => background,
    MuscleMark.lot => _lot,
    MuscleMark.maybeTooMuch => _tooMuch,
  };

  static Color ink(PictureInk ink) => switch (ink) {
    PictureInk.figure => const Color(0xFF2B3440),
    PictureInk.weight => AppColors.light.action,
    PictureInk.support => const Color(0xFFC9D1DB),
    PictureInk.arrow => _tooMuch,
    PictureInk.card => card,
  };
}
