// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/features/plans/list/archive_page.dart';
import 'package:jolokilo/features/plans/list/folder_menu_page.dart';
import 'package:jolokilo/features/plans/list/folder_page.dart';
import 'package:jolokilo/features/plans/list/name_page.dart';
import 'package:jolokilo/features/plans/list/new_folder_page.dart';
import 'package:jolokilo/features/plans/plan_menu_page.dart';
import 'package:jolokilo/features/plans/plans_page.dart';
import 'package:jolokilo/widgets/app_button.dart';
import 'package:jolokilo/widgets/app_icon.dart';
import 'package:material_ui/material_ui.dart';

import '../support/looks.dart';
import '../support/services.dart';
import 'sample_plans.dart';

Future<AppServices> _filled(WidgetTester tester) =>
    openServices(tester, fill: fillPlans);

Future<AppServices> _longNames(WidgetTester tester) =>
    openServices(tester, fill: (writer) => fillPlans(writer, longNames: true));

Finder _icon(AppIcons icon) =>
    find.byWidgetPredicate((it) => it is AppIcon && it.icon == icon);

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  // Pictures 1.4 and 1.6.
  testLooks('plans', page: PlansPage.new, services: _filled);
  testLooks('plans_long_names', page: PlansPage.new, services: _longNames);
  testLooks('plans_none', page: PlansPage.new, services: openServices);
  testLooks(
    'plan_menu',
    page: PlanMenuPage.new,
    argument: 'push',
    services: _filled,
  );

  // N1 to N8, in this order.
  testLooks(
    'plans_add',
    page: PlansPage.new,
    services: _filled,
    prepare: (tester) => _tap(tester, _icon(AppIcons.plus)),
  );
  testLooks(
    'folder_new',
    page: NewFolderPage.new,
    services: _filled,
    prepare: (tester) => tester.enterText(find.byType(TextField), 'Winter'),
  );
  testLooks('folder', page: () => const FolderPage('home'), services: _filled);
  testLooks(
    'folder_current',
    page: () => const FolderPage('ppl'),
    services: _longNames,
  );
  testLooks(
    'folder_menu',
    page: () => const FolderMenuPage('home'),
    services: _filled,
  );
  testLooks(
    'folder_rename',
    page: () => NamePage(
      title: 'Rename folder',
      button: 'Save',
      name: 'Home, no machines',
      onSave: (_, _) async {},
    ),
    services: _filled,
  );
  testLooks(
    'plans_now_training',
    page: PlansPage.new,
    services: _filled,
    prepare: (tester) async {
      await _tap(tester, find.text('Home, no machines'));
      await _tap(tester, find.byType(AppButton).first);
    },
  );
  testLooks('archive', page: ArchivePage.new, services: _filled);
  testLooks('archive_long_names', page: ArchivePage.new, services: _longNames);
  testLooks(
    'archive_back',
    page: ArchivePage.new,
    services: _filled,
    prepare: (tester) async {
      await tester.scrollUntilVisible(
        find.text('My first plan'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await _tap(tester, find.byType(AppButton).last);
    },
  );
  testLooks('archive_none', page: ArchivePage.new, services: openServices);

  // Without a picture.
  testLooks(
    'plan_move',
    page: PlansPage.new,
    services: _filled,
    prepare: (tester) async {
      await tester.ensureVisible(find.text('Pull'));
      await tester.pumpAndSettle();
      await tester.longPress(find.text('Pull'));
    },
  );
}
