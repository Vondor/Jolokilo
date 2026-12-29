// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/widgets/app_icon.dart';
import 'package:jolokilo/widgets/app_page.dart';
import 'package:jolokilo/widgets/number_kind.dart';
import 'package:jolokilo/widgets/number_stepper.dart';
import 'package:material_ui/material_ui.dart';

import 'support/looks.dart';

class _Page extends StatefulWidget {
  const _Page(this.start, {this.canClear = false, this.min = 0});

  final int start;
  final bool canClear;
  final int min;

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  late int? value = widget.start;

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'Weight',
    children: [
      NumberStepper(
        label: 'Weight',
        unit: 'kg',
        kind: const NumberKind.decimal(3),
        step: 2500,
        min: widget.min,
        max: 500000,
        value: value,
        onChanged: (next) => setState(() => value = next),
        onCleared: widget.canClear ? () => setState(() => value = null) : null,
      ),
    ],
  );
}

Finder _button(AppIcons icon) => find.byWidgetPredicate(
  (widget) => widget is AppIcon && widget.icon == icon,
);

void main() {
  final minus = _button(AppIcons.minus);
  final plus = _button(AppIcons.plus);
  final field = find.byType(TextField);

  Future<int? Function()> open(
    WidgetTester tester,
    int start, {
    bool canClear = false,
    int min = 0,
    String language = 'en',
  }) async {
    setPhone(tester, language: language);
    await startApp(tester);
    await openPage(tester, _Page(start, canClear: canClear, min: min));
    return () => tester.state<_PageState>(find.byType(_Page)).value;
  }

  String shown(WidgetTester tester) =>
      tester.widget<TextField>(field).controller!.text;

  testWidgets('one tap is one step', (tester) async {
    final value = await open(tester, 80000);
    await tester.tap(plus);
    await tester.pump();
    expect((value(), shown(tester)), (82500, '82.5'));
    await tester.tap(minus);
    await tester.pump();
    await tester.tap(minus);
    await tester.pump();
    expect((value(), shown(tester)), (77500, '77.5'));
  });

  testWidgets('a screen reader hears what it changes and the number', (
    tester,
  ) async {
    await open(tester, 80000);
    expect(
      tester.getSemantics(plus),
      isSemantics(
        label: 'Weight: more',
        value: '80 kg',
        isButton: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(field),
      isSemantics(label: 'Weight, kg', value: '80', isTextField: true),
    );
  });

  testWidgets('holding repeats until the finger is lifted', (tester) async {
    final value = await open(tester, 0);
    final finger = await tester.startGesture(tester.getCenter(plus));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pump(const Duration(milliseconds: 120));
    final held = value()!;
    expect(held, greaterThanOrEqualTo(3 * 2500));
    await finger.up();
    await tester.pump(const Duration(seconds: 2));
    expect(value(), held);
  });

  testWidgets('never goes below zero, tapped or held', (tester) async {
    final value = await open(tester, 6000);
    await tester.tap(minus);
    await tester.pump();
    final finger = await tester.startGesture(tester.getCenter(minus));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 600));
      expect(value(), greaterThanOrEqualTo(0));
    }
    await finger.up();
    await tester.pumpAndSettle();
    expect((value(), shown(tester)), (0, '0'));
    await tester.tap(minus, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(value(), 0);
  });

  testWidgets('stops when the page closes under the finger', (tester) async {
    await open(tester, 0);
    final finger = await tester.startGesture(tester.getCenter(plus));
    await tester.pump(const Duration(milliseconds: 700));
    Navigator.pop(tester.element(find.byType(_Page)));
    await tester.pumpAndSettle();
    await finger.up();
  });

  testWidgets('a typed number counts at once, with comma or point', (
    tester,
  ) async {
    final value = await open(tester, 80000, language: 'de');
    await tester.tap(field);
    await tester.enterText(field, '61,25');
    expect(value(), 61250);
    await tester.enterText(field, '61.5');
    expect(value(), 61500);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(shown(tester), '61,5', reason: 'as the language writes it');
  });

  testWidgets('keys that give no number, or too much, do nothing', (
    tester,
  ) async {
    final value = await open(tester, 80000);
    await tester.tap(field);
    for (final text in ['-5', '8x', '1,2,3', '500.001', '9999']) {
      await tester.enterText(field, text);
      expect((value(), shown(tester)), (80000, '80'), reason: text);
    }
  });

  testWidgets('an emptied field shows the old number again', (tester) async {
    final value = await open(tester, 80000);
    await tester.tap(field);
    await tester.enterText(field, '');
    expect(value(), 80000);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(shown(tester), '80');
  });

  testWidgets('stays empty where that is allowed', (tester) async {
    final value = await open(tester, 80000, canClear: true);
    await tester.tap(field);
    await tester.enterText(field, '');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect((value(), shown(tester)), (null, ''));
    await tester.tap(plus);
    await tester.pump();
    expect(value(), 2500);
  });

  testWidgets('a number that is too small counts as none', (tester) async {
    final value = await open(tester, 35000, canClear: true, min: 5000);
    await tester.tap(field);
    await tester.enterText(field, '3');
    await tester.pump();
    expect((value(), shown(tester)), (null, '3'), reason: 'still typing');
    await tester.enterText(field, '30');
    await tester.pump();
    expect((value(), shown(tester)), (30000, '30'));
    await tester.enterText(field, '0');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect((value(), shown(tester)), (null, ''));
  });

  testWidgets('the keyboard on a small phone keeps the field open', (
    tester,
  ) async {
    final value = await open(tester, 80000);
    tester.view.physicalSize = smallPhone;
    await tester.pumpAndSettle();
    await tester.tap(field);
    await tester.pump();
    // The page now has too little room and moves its title.
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);
    tester.testTextInput.enterText('70');
    await tester.pumpAndSettle();
    expect(value(), 70000);
    expect(field.hitTestable(), findsOneWidget);
  });

  testWidgets('90 can be typed as a rest although 9 minutes are too many', (
    tester,
  ) async {
    setPhone(tester);
    await startApp(tester);
    var rest = 120;
    await openPage(
      tester,
      StatefulBuilder(
        builder: (context, setState) => AppPage(
          title: 'Rest',
          children: [
            NumberStepper(
              label: 'Rest',
              kind: const NumberKind.clock(),
              step: 15,
              max: 300,
              value: rest,
              onChanged: (next) => setState(() => rest = next),
            ),
          ],
        ),
      ),
    );
    await tester.tap(field);
    await tester.enterText(field, '9');
    expect((rest, shown(tester)), (120, '9'), reason: 'too much, not taken');
    await tester.enterText(field, '90');
    expect((rest, shown(tester)), (90, '90'));
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect((rest, shown(tester)), (90, '1:30'));

    await tester.tap(field);
    await tester.enterText(field, '9');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect((rest, shown(tester)), (90, '1:30'), reason: 'the old one again');
  });
}
