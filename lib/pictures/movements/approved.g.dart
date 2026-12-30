// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// Written by tools/convert_pictures.py from tools/pictures/. Do not edit.
// dart format off

import '../shapes.dart';

const approved = <String, List<List<PictureShape>>>{
  'bench_press': [
    [
      BarShape(PictureInk.support, 20, 404, 420, 4, 2),
      StrokeShape(PictureInk.support, [120, 318, 120, 400], 10),
      StrokeShape(PictureInk.support, [290, 318, 290, 400], 10),
      BarShape(PictureInk.support, 72, 298, 246, 20, 8),
      DotShape(PictureInk.weight, 196, 226, 50),
      DotShape(PictureInk.card, 196, 226, 17),
      DotShape(PictureInk.figure, 98, 271, 24),
      StrokeShape(PictureInk.card, [306, 282, 388, 262, 388, 386, 410, 390], 30),
      CurveShape(PictureInk.figure, [140, 258, 145.6, 252.4, 157.2, 248.9, 170, 247, 182.8, 245.1, 199.4, 245.3, 215, 247, 230.6, 248.7, 246.5, 254.3, 262, 257, 277.5, 259.7, 296.1, 259.1, 306, 263, 315.9, 266.9, 320, 274.4, 320, 280, 320, 285.6, 334.9, 293.3, 306, 296, 277.1, 298.7, 178.7, 298.7, 150, 296, 121.3, 293.3, 138.7, 286.5, 137, 280, 135.3, 273.5, 134.4, 263.6, 140, 258]),
      StrokeShape(PictureInk.figure, [300, 280, 388, 264, 388, 388, 412, 391], 24),
      StrokeShape(PictureInk.card, [166, 268, 196, 318, 196, 226], 33),
      StrokeShape(PictureInk.figure, [166, 268, 196, 318, 196, 226], 22),
      DotShape(PictureInk.card, 196, 226, 7),
      StrokeShape(PictureInk.arrow, [258, 150, 258, 215], 6),
      PolygonShape(PictureInk.arrow, [246, 209, 258, 227, 270, 209]),
    ],
    [
      BarShape(PictureInk.support, 20, 404, 420, 4, 2),
      StrokeShape(PictureInk.support, [120, 318, 120, 400], 10),
      StrokeShape(PictureInk.support, [290, 318, 290, 400], 10),
      BarShape(PictureInk.support, 72, 298, 246, 20, 8),
      DotShape(PictureInk.weight, 178, 138, 50),
      DotShape(PictureInk.card, 178, 138, 17),
      DotShape(PictureInk.figure, 98, 271, 24),
      StrokeShape(PictureInk.card, [306, 282, 388, 262, 388, 386, 410, 390], 30),
      CurveShape(PictureInk.figure, [140, 258, 145.6, 252.4, 157.2, 248.9, 170, 247, 182.8, 245.1, 199.4, 245.3, 215, 247, 230.6, 248.7, 246.5, 254.3, 262, 257, 277.5, 259.7, 296.1, 259.1, 306, 263, 315.9, 266.9, 320, 274.4, 320, 280, 320, 285.6, 334.9, 293.3, 306, 296, 277.1, 298.7, 178.7, 298.7, 150, 296, 121.3, 293.3, 138.7, 286.5, 137, 280, 135.3, 273.5, 134.4, 263.6, 140, 258]),
      StrokeShape(PictureInk.figure, [300, 280, 388, 264, 388, 388, 412, 391], 24),
      StrokeShape(PictureInk.card, [166, 268, 172, 205, 178, 138], 33),
      StrokeShape(PictureInk.figure, [166, 268, 172, 205, 178, 138], 22),
      DotShape(PictureInk.card, 178, 138, 7),
      StrokeShape(PictureInk.arrow, [258, 215, 258, 150], 6),
      PolygonShape(PictureInk.arrow, [246, 156, 258, 138, 270, 156]),
    ],
  ],
  'squat': [
    [
      BarShape(PictureInk.support, 20, 404, 420, 4, 2),
      DotShape(PictureInk.weight, 201, 246, 50),
      StrokeShape(PictureInk.card, [158, 332, 212, 246], 52),
      StrokeShape(PictureInk.card, [200, 386, 250, 311, 158, 332], 36),
      DotShape(PictureInk.card, 243, 206, 29),
      StrokeShape(PictureInk.figure, [158, 332, 212, 246], 42),
      StrokeShape(PictureInk.figure, [158, 332, 250, 311], 28),
      StrokeShape(PictureInk.figure, [250, 311, 200, 386, 230, 391], 24),
      DotShape(PictureInk.figure, 243, 206, 24),
      StrokeShape(PictureInk.card, [158, 282, 201, 246], 29),
      StrokeShape(PictureInk.figure, [158, 282, 201, 246], 19),
      DotShape(PictureInk.figure, 201, 246, 15),
      DotShape(PictureInk.card, 201, 246, 7),
      StrokeShape(PictureInk.arrow, [318, 210, 318, 275], 6),
      PolygonShape(PictureInk.arrow, [306, 269, 318, 287, 330, 269]),
    ],
    [
      BarShape(PictureInk.support, 20, 404, 420, 4, 2),
      DotShape(PictureInk.weight, 198, 106, 50),
      StrokeShape(PictureInk.card, [198, 206, 209, 104], 52),
      StrokeShape(PictureInk.card, [200, 386, 206, 298, 198, 206], 36),
      DotShape(PictureInk.card, 222, 60, 29),
      StrokeShape(PictureInk.figure, [198, 206, 209, 104], 42),
      StrokeShape(PictureInk.figure, [198, 206, 206, 298], 28),
      StrokeShape(PictureInk.figure, [206, 298, 200, 386, 230, 391], 24),
      DotShape(PictureInk.figure, 222, 60, 24),
      StrokeShape(PictureInk.card, [166, 150, 198, 106], 29),
      StrokeShape(PictureInk.figure, [166, 150, 198, 106], 19),
      DotShape(PictureInk.figure, 198, 106, 15),
      DotShape(PictureInk.card, 198, 106, 7),
      StrokeShape(PictureInk.arrow, [318, 225, 318, 160], 6),
      PolygonShape(PictureInk.arrow, [306, 166, 318, 148, 330, 166]),
    ],
  ],
};
