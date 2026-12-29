// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';

import '../support/looks.dart';
import 'gallery_page.dart';

void main() {
  testLooks(
    'gallery',
    page: () => const GalleryPage(),
    size: const Size(390, 2960),
  );

  testLooks('gallery_timer', page: () => const TimerGalleryPage());

  testLooks(
    'gallery_question',
    page: () => const GalleryPage(),
    prepare: (tester) => tester.tap(find.byTooltip('Remove')),
  );

  testLooks(
    'gallery_sheet',
    page: () => const GalleryPage(),
    prepare: (tester) => tester.tap(find.byTooltip('More')),
  );

  testLooks(
    'gallery_notice',
    page: () => const GalleryPage(),
    prepare: (tester) async {
      await tester.tap(find.byTooltip('Remove'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Move to the bin').last);
      await tester.tap(find.text('Move to the bin').last);
    },
  );
}
