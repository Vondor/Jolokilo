// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/app.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/app/settings.dart';
import 'package:jolokilo/app/theme.dart';
import 'package:jolokilo/widgets/tap_guard.dart';
import 'package:material_ui/material_ui.dart';

import 'services.dart';

/// The size of the approved pictures.
const pictureSize = Size(390, 844);

/// A small phone, for the test with the largest text.
const smallPhone = Size(360, 640);

const languages = ['de', 'en', 'pl'];

/// `flutter test --dart-define=large=true --update-goldens` also draws every
/// screen with the largest text, into `build/large/`, to look at.
const _drawLarge = bool.fromEnvironment('large');

/// The tests every screen needs. For the example `testLooks('plans', ...)`:
///
/// - The screen looks as in `test/screens/plans_light.png` and
///   `plans_dark.png`, and it changes from one to the other while it is open.
/// - Text can be read (4.5 to 1), buttons are at least 48 × 48 and have a
///   spoken name.
/// - With the largest text on a small phone, in all three languages, light and
///   dark, nothing is cut off and every button can be reached.
///
/// Write the pictures after a wanted change with
/// `flutter test --update-goldens <file>` and look at them beside the approved
/// ones.
///
/// [page] is opened on top of the tabs, so that it has its way back; leave it
/// out for the tabs themselves. [prepare] does what is needed to get to the
/// state in question, for example a tap that opens a question. A page that shows
/// stored data gets it with [services], see `openServices`.
///
/// [muscleTaps] is for a page with a body picture that can be tapped. Many
/// muscles are smaller than 48 × 48, so the picture takes the nearest one, and
/// the size of what can be tapped is not checked.
void testLooks(
  String name, {
  Widget Function()? page,
  Object? argument,
  Size size = pictureSize,
  Future<AppServices> Function(WidgetTester tester)? services,
  Future<void> Function(WidgetTester tester)? prepare,
  bool muscleTaps = false,
}) {
  Future<void> open(WidgetTester tester) async {
    await startApp(tester, services: await services?.call(tester));
    if (page != null) await openPage(tester, page(), argument: argument);
    await prepare?.call(tester);
    await lookAt(tester);
  }

  testWidgets('$name: light, then dark while it is open', (tester) async {
    setPhone(tester, size: size);
    await open(tester);
    for (final (look, brightness) in [
      ('light', Brightness.light),
      ('dark', Brightness.dark),
    ]) {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      final app = tester.element(
        find.byType(Scaffold, skipOffstage: false).first,
      );
      expect(Theme.of(app).brightness, brightness);
      await expectLater(
        find.byType(MaterialApp),
        _picture('test/screens/${name}_$look.png'),
      );
      await expectReadable(tester);
      if (!muscleTaps) {
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      }
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    }
  });

  for (final language in languages) {
    for (final brightness in Brightness.values) {
      final look = brightness.name;
      testWidgets('$name: largest text on a small phone, $language, $look', (
        tester,
      ) async {
        setPhone(
          tester,
          size: smallPhone,
          language: language,
          textScale: 2,
          brightness: brightness,
        );
        await open(tester);
        if (_drawLarge) {
          await expectLater(
            find.byType(MaterialApp),
            _picture('build/large/${name}_${language}_$look.png'),
          );
        }
        await expectReadable(tester);
        expectNothingCutOff(tester);
        await expectEverythingInReach(tester);
      });
    }
  }
}

/// The path starts at the project, wherever the test file is.
Matcher _picture(String path) => matchesGoldenFile(File(path).absolute.uri);

/// Pretends to be a phone with these settings until the test ends.
void setPhone(
  WidgetTester tester, {
  Size size = pictureSize,
  String language = 'en',
  double textScale = 1,
  Brightness brightness = Brightness.light,
}) {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  tester.platformDispatcher
    ..localesTestValue = [Locale(language)]
    ..textScaleFactorTestValue = textScale
    ..platformBrightnessTestValue = brightness;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
}

/// Starts the whole app as `main` does, by default with nothing chosen yet and
/// without a database.
Future<AppSettings> startApp(
  WidgetTester tester, {
  SettingsStore? store,
  AppServices? services,
}) async {
  final settings = await AppSettings.load(store ?? MemorySettingsStore());
  // A second start in one test really starts again: first the old app ends.
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    JolokiloApp(services: services ?? noServices(), settings: settings),
  );
  await tester.pumpAndSettle();
  return settings;
}

/// Opens a page on top of what is there, as `AppRoute.open` does.
Future<void> openPage(
  WidgetTester tester,
  Widget page, {
  Object? argument,
}) async {
  tester
      .state<NavigatorState>(find.byType(Navigator).first)
      .push(
        MaterialPageRoute<void>(
          settings: RouteSettings(arguments: argument),
          builder: (_) => page,
        ),
      )
      .ignore();
  await lookAt(tester);
}

/// Waits as somebody who looks at the page before the next tap. Quicker taps
/// can be ignored, see `TapGuard`.
Future<void> lookAt(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.pump(TapGuard.samePlace);
}

/// The colour behind the open page.
Color pageColour(WidgetTester tester) =>
    tester.element(find.byType(Scaffold).last).colors.background;

/// Every text differs from what is painted behind it by at least 4.5 to 1.
///
/// Flutter's own `textContrastGuideline` takes both colours from the picture
/// and mistakes the soft edges of thin letters for their colour. Here the
/// colour of the text is the one it is painted with, and the background is the
/// most common colour in its place.
Future<void> expectReadable(WidgetTester tester) async {
  final view = tester.binding.renderViews.first;
  final (pixels, width) = (await tester.runAsync(() async {
    final image = await (view.debugLayer! as OffsetLayer).toImage(
      view.paintBounds,
    );
    final data = (await image.toByteData())!;
    final width = image.width;
    image.dispose();
    return (data, width);
  }))!;
  final screen = Offset.zero & tester.view.physicalSize;

  final texts = find.byWidgetPredicate(
    (w) => w is RichText || w is EditableText,
  );
  for (final element in texts.evaluate()) {
    if (ModalRoute.of(element)?.isCurrent == false) continue;
    final (text, box) = switch (element.widget) {
      RichText(:final text) => (text, element.renderObject! as RenderBox),
      _ => () {
        final editable =
            (element as StatefulElement).state as EditableTextState;
        return (editable.renderEditable.text!, editable.renderEditable);
      }(),
    };
    final shown = text.toPlainText();
    final place = (box.localToGlobal(Offset.zero) & box.size).intersect(screen);
    if (shown.trim().isEmpty || place.width < 1 || place.height < 1) continue;
    // Something else, such as a short message, may lie on top.
    final hit = tester.hitTestOnBinding(place.center);
    if (!hit.path.any((entry) => entry.target == box)) continue;

    final counts = <int, int>{};
    for (var y = place.top.floor(); y < place.bottom.floor(); y++) {
      for (var x = place.left.floor(); x < place.right.floor(); x++) {
        final pixel = pixels.getUint32((y * width + x) * 4);
        counts[pixel] = (counts[pixel] ?? 0) + 1;
      }
    }
    final most = counts.entries.reduce((a, b) => a.value >= b.value ? a : b);
    final behind = Color(0xFF000000 | most.key >> 8);
    final colour = Color.alphaBlend(text.style!.color!, behind);
    final (a, b) = (behind.computeLuminance(), colour.computeLuminance());
    final contrast =
        (a > b ? a + 0.05 : b + 0.05) / (a > b ? b + 0.05 : a + 0.05);
    expect(
      contrast,
      greaterThanOrEqualTo(4.5),
      reason: '$shown: $colour on $behind',
    );
  }
}

double _widestWord(RenderParagraph text) {
  final shown = text.text.toPlainText();
  if (!shown.contains('\u200b')) {
    return text.getMinIntrinsicWidth(double.infinity);
  }
  // A line may break there, but Flutter does not count with it.
  final painter = TextPainter(
    text: TextSpan(
      text: shown.replaceAll('\u200b', ' '),
      style: text.text.style,
    ),
    textDirection: text.textDirection,
    textScaler: text.textScaler,
    locale: text.locale,
  )..layout();
  final width = painter.minIntrinsicWidth;
  painter.dispose();
  return width;
}

/// No text ends in the middle, breaks inside a word or leaves the screen.
/// Content that does not fit its place already fails a test by itself.
void expectNothingCutOff(WidgetTester tester) {
  final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;
  for (final element in find.byType(RichText).evaluate()) {
    final text = element.renderObject! as RenderParagraph;
    final shown = text.text.toPlainText();
    expect(text.didExceedMaxLines, isFalse, reason: 'cut off: $shown');
    expect(
      _widestWord(text),
      lessThanOrEqualTo(text.size.width + 0.5),
      reason: 'breaks inside a word (use FitText): $shown',
    );
    final left = text.localToGlobal(Offset.zero).dx;
    expect(left, greaterThanOrEqualTo(0), reason: 'outside: $shown');
    expect(
      left + text.size.width,
      lessThanOrEqualTo(width + 0.5),
      reason: 'outside: $shown',
    );
  }
}

/// Everything that can be tapped or typed into is on the screen or can be
/// scrolled there.
Future<void> expectEverythingInReach(WidgetTester tester) async {
  final targets = find.byWidgetPredicate(
    (widget) =>
        widget is InkResponse && widget.onTap != null || widget is EditableText,
  );
  for (var i = 0; i < targets.evaluate().length; i++) {
    // By itself, not by its number: a long list builds other rows on the way.
    final element = targets.evaluate().elementAt(i);
    final target = find.byElementPredicate((it) => it == element);
    // A page below a question or sheet waits until that is closed.
    if (ModalRoute.of(element)?.isCurrent == false) continue;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    expect(target.hitTestable(), findsOneWidget, reason: 'out of reach');
  }
}
