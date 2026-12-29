// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Takes away the character before the cursor, or what is marked.
const erase = '<';

/// Presses one key after the other, as on a phone. `enterText` gives a field
/// its whole text in one go and opens the keyboard again each time, so it does
/// not notice a field that is replaced, emptied or closed after a key.
Future<void> press(WidgetTester tester, String keys) async {
  for (final key in keys.split('')) {
    final open = find.byWidgetPredicate(
      (it) => it is EditableText && it.focusNode.hasFocus,
    );
    expect(open, findsOneWidget, reason: 'the keyboard is closed before $key');
    expect(tester.testTextInput.isVisible, isTrue);
    final old = tester.widget<EditableText>(open).controller.value;
    final marked = old.selection.isValid
        ? old.selection
        : TextSelection.collapsed(offset: old.text.length);
    final start = key == erase && marked.isCollapsed && marked.start > 0
        ? marked.start - 1
        : marked.start;
    final added = key == erase ? '' : key;
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: old.text.replaceRange(start, marked.end, added),
        selection: TextSelection.collapsed(offset: start + added.length),
      ),
    );
    await tester.pumpAndSettle();
  }
}

/// What stands in the field that is open.
String typed(WidgetTester tester) => tester
    .widget<EditableText>(
      find.byWidgetPredicate(
        (it) => it is EditableText && it.focusNode.hasFocus,
      ),
    )
    .controller
    .text;
