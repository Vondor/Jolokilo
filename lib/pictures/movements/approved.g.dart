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
      StrokeShape(PictureInk.card, [136.4, 341.9, 135.6, 322.6, 147.8, 306.8, 170.9, 290.7, 180.4, 266.2, 188.9, 243.3, 203.1, 226.3, 220.6, 226.7, 232.3, 240, 231.9, 263.2, 219, 285.7, 200.8, 307.1, 183.4, 329.1, 169, 348.3, 151.1, 352.4, 136.4, 341.9], 10),
      StrokeShape(PictureInk.card, [200, 386, 250, 311, 158, 332], 36),
      DotShape(PictureInk.card, 243, 206, 29),
      CurveShape(PictureInk.figure, [136.4, 341.9, 133.8, 336.9, 133.6, 328.6, 135.6, 322.6, 137.5, 316.6, 141.8, 312.2, 147.8, 306.8, 153.9, 301.4, 165.4, 297.6, 170.9, 290.7, 176.5, 283.8, 177.4, 274.2, 180.4, 266.2, 183.5, 258.1, 185.1, 250, 188.9, 243.3, 192.8, 236.5, 197.7, 229.1, 203.1, 226.3, 208.5, 223.5, 215.6, 224.4, 220.6, 226.7, 225.5, 229, 230.4, 233.7, 232.3, 240, 234.3, 246.2, 234.2, 255.4, 231.9, 263.2, 229.6, 271, 224.3, 278.2, 219, 285.7, 213.7, 293.1, 206.8, 299.7, 200.8, 307.1, 194.7, 314.5, 188.8, 322.1, 183.4, 329.1, 178, 336.1, 174.5, 344.4, 169, 348.3, 163.5, 352.3, 156.7, 353.4, 151.1, 352.4, 145.6, 351.3, 139, 347, 136.4, 341.9]),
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
      StrokeShape(PictureInk.card, [182.9, 224.6, 173.7, 207.4, 177.9, 187.6, 191.6, 162.8, 189.4, 136.3, 187, 111.7, 192.4, 90.1, 208.3, 82.7, 224.6, 89.5, 234.4, 110.8, 232.6, 136.9, 225.6, 164.5, 219.6, 192.1, 215, 215.9, 200.7, 227.5, 182.9, 224.6], 10),
      StrokeShape(PictureInk.card, [200, 386, 206, 298, 198, 206], 36),
      DotShape(PictureInk.card, 222, 60, 29),
      CurveShape(PictureInk.figure, [182.9, 224.6, 178.3, 221.2, 174.6, 213.7, 173.7, 207.4, 172.8, 201.1, 174.8, 195.2, 177.9, 187.6, 180.9, 180.1, 189.6, 171.6, 191.6, 162.8, 193.6, 154.1, 190.2, 145, 189.4, 136.3, 188.7, 127.6, 186.5, 119.6, 187, 111.7, 187.5, 103.9, 188.8, 95, 192.4, 90.1, 196, 85.1, 202.8, 82.8, 208.3, 82.7, 213.8, 82.6, 220.2, 84.7, 224.6, 89.5, 229.1, 94.3, 233.1, 102.7, 234.4, 110.8, 235.8, 118.8, 234.1, 127.8, 232.6, 136.9, 231.1, 146, 227.8, 155.1, 225.6, 164.5, 223.4, 173.9, 221.4, 183.4, 219.6, 192.1, 217.8, 200.9, 218.2, 209.9, 215, 215.9, 211.8, 221.9, 206.2, 226.1, 200.7, 227.5, 195.2, 229, 187.5, 228, 182.9, 224.6]),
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
