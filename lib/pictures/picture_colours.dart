// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import 'muscle.dart';
import 'shapes.dart';

/// Every colour of the body and movement pictures, in one place.
///
/// A widget takes its set as a parameter; without one it follows the theme's
/// light or dark. The theme may supply its own set later.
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

  static const light = PictureColours(
    background: Color(0xFFFFFFFF),
    body: Color(0xFFDDE1E5),
    muscle: Color(0xFFC2C9CF),
    dashes: Color(0xFF1C242D),
    strong: Color(0xFF1F7A50),
    cardBorder: Color(0xFFDCE2E0),
  );

  static const dark = PictureColours(
    background: Color(0xFF161C22),
    body: Color(0xFF39444F),
    muscle: Color(0xFF56626E),
    dashes: Color(0xFFF2F5F3),
    strong: Color(0xFF2F9D69),
    cardBorder: Color(0xFF36424E),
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
  static const _weak = Color(0xFFB5E655);
  static const _light = Color(0xFFE3F2C4);
  static const _lot = Color(0xFF2F6F9F);
  static const _tooMuch = Color(0xFFE4572E);

  /// The stripes on a muscle that is maybe trained too much.
  static const stripes = Color(0xFF8F2A0D);

  /// Around the small square for "light", which is pale on white.
  static const lightEdge = Color(0xFF8FA36A);

  /// The movement pictures lie on a light card in both themes.
  static const card = Color(0xFFFFFFFF);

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
    PictureInk.weight => const Color(0xFF1F7A50),
    PictureInk.support => const Color(0xFFC9D1DB),
    PictureInk.arrow => const Color(0xFFE4572E),
    PictureInk.card => card,
  };
}
