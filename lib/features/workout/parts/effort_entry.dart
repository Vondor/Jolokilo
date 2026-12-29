// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../domain/model/choices.dart';
import '../../../domain/model/records.dart';
import '../../../domain/workout/effort_rules.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/fit_text.dart';
import '../../../widgets/number_kind.dart';
import '../../../widgets/number_stepper.dart';

/// One number of a set.
enum EffortPart {
  weight,
  reps,
  seconds;

  static List<EffortPart> of(ExerciseKind kind) => switch (kind) {
    ExerciseKind.weightAndReps => const [weight, reps],
    ExerciseKind.reps => const [reps],
    ExerciseKind.seconds => const [seconds],
  };

  int? from(Effort effort) => switch (this) {
    weight => effort.weightGrams,
    reps => effort.reps,
    seconds => effort.seconds,
  };

  Effort put(Effort effort, int? value) => Effort(
    weightGrams: this == weight ? value : effort.weightGrams,
    reps: this == reps ? value : effort.reps,
    seconds: this == seconds ? value : effort.seconds,
  );
}

/// The numbers the user enters for one set. A page makes it, shows it with
/// [EffortFields] and disposes it.
class EffortEntry extends ChangeNotifier {
  EffortEntry(this.kind, Effort start) : _numbers = start;

  final ExerciseKind kind;
  Effort _numbers;
  final _focus = <EffortPart, FocusNode>{};

  /// Empty numbers whose field was opened.
  final _opened = <EffortPart>{};

  Effort get numbers => _numbers;

  /// Whether the user has entered a number, so these are more than a proposal.
  bool get isTouched => _isTouched;
  var _isTouched = false;

  /// Whether the numbers can be stored as they are.
  bool get isReady => _numbers.isWholeSetOf(kind);

  /// The first number that still has to be entered.
  EffortPart? get missing => isReady
      ? null
      : EffortPart.of(kind).firstWhere(
          (it) => (it.from(_numbers) ?? 0) == 0 && !_isFine(it),
          orElse: () => EffortPart.of(kind).last,
        );

  /// No kilos are a weight, too.
  bool _isFine(EffortPart part) =>
      part == EffortPart.weight && _numbers.weightGrams != null;

  void put(EffortPart part, int? value) {
    if (value != part.from(_numbers)) _isTouched = true;
    _numbers = part.put(_numbers, value);
    if (value == null) _opened.add(part);
    notifyListeners();
  }

  /// Opens the keyboard for this number.
  void enter(EffortPart part) {
    _opened.add(part);
    notifyListeners();
    focusOf(part).requestFocus();
  }

  FocusNode focusOf(EffortPart part) => _focus[part] ??= FocusNode();

  bool isOpen(EffortPart part) =>
      part.from(_numbers) != null || _opened.contains(part);

  @override
  void dispose() {
    for (final node in _focus.values) {
      node.dispose();
    }
    super.dispose();
  }
}

/// One field for each number of [entry]: minus, the number, plus. A number
/// that nobody knows yet is a place to tap.
List<Widget> effortFields(EffortEntry entry) => [
  for (final part in EffortPart.of(entry.kind))
    _EffortField(entry, part, key: ValueKey((entry, part))),
];

class _EffortField extends StatelessWidget {
  const _EffortField(this.entry, this.part, {super.key});

  final EffortEntry entry;
  final EffortPart part;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: entry,
    builder: (context, _) {
      final texts = AppLocalizations.of(context);
      final (label, tap) = switch (part) {
        EffortPart.weight => (texts.workoutWeight, texts.workoutTapWeight),
        EffortPart.reps => (texts.workoutReps, texts.workoutTapReps),
        EffortPart.seconds => (texts.workoutSeconds, texts.workoutTapSeconds),
      };
      if (!entry.isOpen(part)) {
        return _EmptyNumber(label, tap, onTap: () => entry.enter(part));
      }
      return NumberStepper(
        label: label,
        value: part.from(entry.numbers),
        onChanged: (value) => entry.put(part, value),
        onCleared: () => entry.put(part, null),
        focusNode: entry.focusOf(part),
        kind: part == EffortPart.weight
            ? const NumberKind.decimal(3)
            : const NumberKind.whole(),
        step: switch (part) {
          EffortPart.weight => 2500,
          EffortPart.reps => 1,
          EffortPart.seconds => 5,
        },
        max: part == EffortPart.weight ? 999000 : 9999,
        unit: part == EffortPart.weight ? 'kg' : null,
      );
    },
  );
}

/// The dashed box of N9.
class _EmptyNumber extends StatelessWidget {
  const _EmptyNumber(this.label, this.text, {required this.onTap});

  final String label;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    spacing: 4,
    children: [
      FitText(
        label,
        textAlign: TextAlign.center,
        style: context.text.label.copyWith(color: context.colors.muted),
      ),
      CustomPaint(
        foregroundPainter: _Dashes(context.colors.muted),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppSizes.buttonRadius),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 68),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Center(
                  heightFactor: 1,
                  child: FitText(
                    text,
                    textAlign: TextAlign.center,
                    style: context.text.buttonLarge,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

class _Dashes extends CustomPainter {
  const _Dashes(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppSizes.border;
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(AppSizes.border / 2),
          const Radius.circular(AppSizes.buttonRadius),
        ),
      );
    for (final metric in outline.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 10) {
        canvas.drawPath(metric.extractPath(at, at + 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => old.color != color;
}
