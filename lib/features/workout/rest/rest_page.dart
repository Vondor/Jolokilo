// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../app/services.dart';
import '../../../app/stored.dart';
import '../../../app/theme.dart';
import '../../../domain/model/records.dart';
import '../../../domain/workout/effort_rules.dart';
import '../../../domain/workout/times.dart';
import '../../../domain/workout/workout_view.dart';
import '../../../l10n/formats.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_messages.dart';
import '../../../widgets/app_page.dart';
import '../../../widgets/fit_text.dart';
import '../parts/workout_texts.dart';
import '../workout_done_page.dart';
import 'rest_questions.dart';
import 'rest_texts.dart';

/// Picture 2.3. Opens by itself with every rest and closes when there is none
/// any more, for example because the notification has logged the next set and
/// nothing is left. Going back leaves the rest running.
class RestPage extends StatefulWidget {
  const RestPage({super.key});

  @override
  State<RestPage> createState() => _RestPageState();
}

class _RestPageState extends State<RestPage> {
  late final AppServices _services = context.services;
  late final StreamSubscription<void> _changes;
  late final Timer _seconds;
  String? _id;
  WorkoutView? _view;
  var _asked = 0;
  var _busy = false;
  var _left = false;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    _changes = _services.database.changes.listen((_) => unawaited(_read()));
    _seconds = Timer.periodic(
      const Duration(milliseconds: 250),
      (_) => setState(() {}),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_id != null) return;
    _id = AppRoute.argumentOf<String>(context);
    unawaited(_open());
  }

  @override
  void dispose() {
    unawaited(_changes.cancel());
    _seconds.cancel();
    super.dispose();
  }

  Future<void> _open() async {
    await _read();
    if (!mounted || _left || _failed) return;
    try {
      // The rest may be gone when the user is done with the questions.
      if (await askForRestSignal(context)) await _read();
    } catch (error, trace) {
      reportToConsole(error, trace);
    }
  }

  Future<void> _read() async {
    final number = ++_asked;
    final WorkoutView? view;
    try {
      view = await _services.workouts.workout(_id!);
    } catch (error, trace) {
      reportToConsole(error, trace);
      if (mounted && number == _asked) setState(() => _failed = true);
      return;
    }
    // An older answer must not cover a newer one.
    if (!mounted || number != _asked) return;
    if (view == null && _view == null) return setState(() => _failed = true);
    if (view?.rest == null) return _leave();
    setState(() {
      _failed = false;
      _view = view;
    });
  }

  /// A question on top is closed by the user first, then [_open] reads again.
  void _leave() {
    if (_left || ModalRoute.of(context)?.isCurrent != true) return;
    _left = true;
    Navigator.pop(context);
  }

  /// Does one thing at a time. What is tapped meanwhile is dropped.
  Future<void> _do(Future<void> Function() action) async {
    if (_busy || _left) return;
    _busy = true;
    try {
      await action();
    } catch (error, trace) {
      reportToConsole(error, trace);
      if (mounted) {
        showNotice(context, AppLocalizations.of(context).workoutNotSaved);
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> _startNext(ExerciseView? next) => _do(() async {
    if (next != null && next.exercise.id != _view?.open?.exercise.id) {
      await _services.workouts.openExercise(next.exercise.id);
    }
    await _services.workouts.endRest(_id!);
  });

  @override
  Widget build(BuildContext context) {
    if (_failed && _view == null) return workoutCantLoad(context);
    // The dark look stays dark: no green page in a dark room (N15).
    final isLight = Theme.of(context).brightness == Brightness.light;
    final page = Builder(builder: _page);
    return isLight ? Theme(data: AppTheme.timer, child: page) : page;
  }

  Widget _page(BuildContext context) {
    final view = _view;
    final rest = view?.rest;
    if (rest == null) {
      return const AppPage(title: '', back: false, children: []);
    }
    final texts = AppLocalizations.of(context);
    final phone = MediaQuery.of(context);
    final height = phone.size.height;
    // On a very small phone the ring gets what the texts and buttons leave, so
    // that the numbers of the next set are seen without scrolling.
    final isShort = height < 600;
    final space = height * (isShort ? 0.02 : 0.07);
    final ring = isShort
        ? (height - phone.padding.vertical - 364).clamp(120.0, height * 0.36)
        : min(290.0, height * 0.36);
    final left = rest.left(_services.now().utc);
    final isOver = left == Duration.zero;
    final next = view!.upNext;

    // White on green in the light look, as in the picture.
    final isGreen = context.colors == AppColors.timer;
    Widget change(String label, Duration by, {bool isOn = true}) {
      final onPressed = isOn
          ? () => _do(() async => _services.workouts.changeRest(_id!, by))
          : null;
      return Expanded(
        child: isGreen
            ? AppButton.inverse(label, onPressed: onPressed)
            : AppButton.secondary(label, onPressed: onPressed),
      );
    }

    return AppPage(
      gap: 6,
      footer: [
        Row(
          spacing: 12,
          children: [
            change(texts.restLess, -restStep, isOn: !isOver),
            change(texts.restMore, restStep),
          ],
        ),
        AppButton.primary(
          texts.restStartNext,
          size: AppButtonSize.large,
          onPressed: () => _startNext(next),
        ),
        // Then the buttons scroll, and the note lies on the end of the page.
        if (hasLargeText(context))
          SizedBox(height: MediaQuery.textScalerOf(context).scale(90)),
      ],
      children: [
        SizedBox(height: isShort ? 0 : 16),
        Semantics(
          header: true,
          namesRoute: true,
          liveRegion: isOver,
          child: FitText(
            isOver ? texts.restIsOver : texts.workoutRest,
            textAlign: TextAlign.center,
            style: context.text.pageTitle,
          ),
        ),
        SizedBox(height: space),
        Center(
          child: SizedBox.square(
            dimension: ring,
            child: _Ring(rest, left: left, isSmall: ring < 200),
          ),
        ),
        SizedBox(height: space),
        if (next != null) ...[
          FitText(
            texts.restNext(
              texts.restSetName(
                next,
                inFull: next.exercise.id != view.open?.exercise.id,
              ),
            ),
            textAlign: TextAlign.center,
            style: context.text.lead,
          ),
          if (next.next.isReady)
            FitText(
              texts.effortUnbroken(next.next.numbers),
              textAlign: TextAlign.center,
              style: context.text.result,
            ),
          // Only where the large numbers are not the goal.
          if (next.ownGoalOf(next.next.number) case final goal?
              when !next.next.isReady || !goal.isSameAs(next.next.numbers))
            FitText(
              texts.workoutGoal(texts.effortUnbroken(goal)),
              textAlign: TextAlign.center,
              style: context.text.lead,
            ),
        ],
      ],
    );
  }
}

/// What is left, as a ring and as a time.
class _Ring extends StatelessWidget {
  const _Ring(this.rest, {required this.left, required this.isSmall});

  final RunningRest rest;
  final Duration left;
  final bool isSmall;

  @override
  Widget build(BuildContext context) {
    // A second that has begun still counts, so that it ends with 0:01.
    final seconds = (left.inMilliseconds / 1000).ceil();
    final length = rest.length.inMilliseconds;
    return Semantics(
      label: AppLocalizations.of(context).restLeft(seconds ~/ 60, seconds % 60),
      excludeSemantics: true,
      child: CustomPaint(
        painter: _RingPainter(
          part: length <= 0 ? 0 : left.inMilliseconds / length,
          track: context.colors.line,
          rest: context.colors.accent,
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: isSmall ? 24 : 40),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              Formats.of(context).clock(seconds),
              // As large as the ring allows already.
              textScaler: TextScaler.noScaling,
              style: context.text.countdown,
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.part,
    required this.track,
    required this.rest,
  });

  /// Between 0 and 1.
  final double part;
  final Color track;
  final Color rest;

  static const _width = 18.0;

  @override
  void paint(Canvas canvas, Size size) {
    final ring = (Offset.zero & size).deflate(_width / 2);
    final brush = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _width
      ..strokeCap = StrokeCap.round;
    canvas.drawOval(ring, brush..color = track);
    if (part > 0) {
      canvas.drawArc(ring, -pi / 2, 2 * pi * part, false, brush..color = rest);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      part != old.part || track != old.track || rest != old.rest;
}
