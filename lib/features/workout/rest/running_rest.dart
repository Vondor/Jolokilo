// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../app/services.dart';
import '../../../app/settings.dart';
import '../../../app/stored.dart';
import '../../../app/theme.dart';
import '../../../domain/model/records.dart';
import '../../../domain/workout/times.dart';
import '../../../domain/workout/workout_view.dart';
import '../../../l10n/formats.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_messages.dart';

// Android starts this one by its name. Nothing in the app calls it, so without
// this line it would not be in the finished app.
export 'rest_buttons.dart' show restButtons;

/// Called once for every rest that starts with a set logged in the app. It is
/// already stored then, and [RestKeeper] takes care of the signal.
void onRestStarted(BuildContext context, RunningRest rest) =>
    AppRoute.rest.open<void>(context, argument: rest.workoutId).ignore();

/// The line of the rest in the workout: what is left, a tap opens 2.3. If the
/// user switched off that the rest starts by itself, a button to start it.
class RestLine extends StatelessWidget {
  const RestLine(this.view, {super.key});

  final WorkoutView view;

  /// Whether there is anything to show.
  static bool isFor(BuildContext context, WorkoutView view) =>
      view.rest != null ||
      !context.settings.restStarts && _setBefore(view) != null;

  /// The newest set, if a rest can follow it.
  static LoggedSet? _setBefore(WorkoutView view) {
    if (view.upNext == null) return null;
    LoggedSet? newest;
    WorkoutExercise? exercise;
    for (final it in view.exercises) {
      for (final SetView(:set) in it.sets) {
        if (newest == null || !set.logged.utc.isBefore(newest.logged.utc)) {
          newest = set;
          exercise = it.exercise;
        }
      }
    }
    return exercise?.planned?.restSeconds == 0 ? null : newest;
  }

  Future<void> _start(BuildContext context, LoggedSet set) async {
    try {
      final rest = await context.services.workouts.startRest(set.id);
      if (rest != null && context.mounted) onRestStarted(context, rest);
    } catch (error, trace) {
      reportToConsole(error, trace);
      if (!context.mounted) return;
      showNotice(context, AppLocalizations.of(context).workoutNotSaved);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (view.rest case final rest?) {
      return Semantics(
        button: true,
        child: InkWell(
          onTap: () => onRestStarted(context, rest),
          borderRadius: BorderRadius.circular(AppSizes.buttonRadius),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: double.infinity,
              minHeight: AppSizes.touch,
            ),
            child: Center(
              heightFactor: 1,
              child: RunningRestLine(rest, key: ValueKey(rest.setId)),
            ),
          ),
        ),
      );
    }
    return AppButton.quiet(
      AppLocalizations.of(context).restByHand,
      accent: true,
      onPressed: () => _start(context, _setBefore(view)!),
    );
  }
}

/// What is left of the rest, second by second, from its stored end.
class RunningRestLine extends StatefulWidget {
  const RunningRestLine(this.rest, {super.key});

  final RunningRest rest;

  @override
  State<RunningRestLine> createState() => _RunningRestLineState();
}

class _RunningRestLineState extends State<RunningRestLine> {
  late final Timer _seconds;

  @override
  void initState() {
    super.initState();
    _seconds = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _seconds.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final left = widget.rest.left(context.services.now().utc);
    if (left == Duration.zero) {
      return Text(
        texts.workoutRestOver,
        textAlign: TextAlign.center,
        style: context.text.sectionTitle,
      );
    }
    // A second that has begun still counts, so that it ends with 0:01.
    final seconds = (left.inMilliseconds / 1000).ceil();
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      children: [
        Text(texts.workoutRest, style: context.text.bodyMuted),
        Text(
          Formats.of(context).clock(seconds),
          style: context.text.boxTitle.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
