// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/workouts/workout_service.dart';
import '../../domain/model/records.dart';
import '../../domain/workout/workout_view.dart';
import '../../l10n/formats.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/fit_text.dart';
import '../workout/change_set_page.dart';
import '../workout/parts/workout_texts.dart';
import '../workout/workout_done_page.dart';

/// One past workout with every set, each of which can be corrected or removed:
/// N19, provisional.
class PastWorkoutPage extends StatefulWidget {
  const PastWorkoutPage({super.key});

  @override
  State<PastWorkoutPage> createState() => _PastWorkoutPageState();
}

class _PastWorkoutPageState extends State<PastWorkoutPage> {
  /// A page is open or something is being saved.
  var _busy = false;

  Future<void> _once(Future<void> Function() action) async {
    if (_busy) return;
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

  /// [correctSet] offers to undo a removal; here a correction gets the same.
  Future<void> _correct(ExerciseView exercise, SetView set) async {
    final app = Navigator.of(context).context;
    final service = context.services.workouts;
    final before = set.set;
    await correctSet(context, exercise, set);
    final view = await service.workout(exercise.exercise.workoutId);
    final after = [
      for (final it in view?.exercises ?? const <ExerciseView>[])
        for (final set in it.sets) set.set,
    ].where((it) => it.id == before.id).firstOrNull;
    if (after == null || _isSame(before, after) || !app.mounted) return;
    final texts = AppLocalizations.of(app);
    showNotice(
      app,
      texts.historyChanged(texts.setName(set)),
      onUndo: () =>
          _undo(app, () => service.change(before.id, SetEntry.of(before))),
    );
  }

  static bool _isSame(LoggedSet a, LoggedSet b) =>
      a.done.weightGrams == b.done.weightGrams &&
      a.done.reps == b.done.reps &&
      a.done.seconds == b.done.seconds &&
      a.warmupByUser == b.warmupByUser &&
      a.note == b.note;

  Future<void> _remove(Workout workout) async {
    final app = Navigator.of(context).context;
    final services = context.services;
    final texts = AppLocalizations.of(context);
    final text = texts.historyInBin(
      workout.planName ?? texts.tabsTrain,
      dayOf(context, workout.started, now: services.now()),
    );
    await services.workouts.remove(workout.id);
    if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
      Navigator.pop(context);
    }
    if (!app.mounted) return;
    showNotice(
      app,
      text,
      onUndo: () => _undo(app, () => services.workouts.restore(workout.id)),
    );
  }

  /// The page may be closed by the time the user undoes something.
  static Future<void> _undo(
    BuildContext app,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (error, trace) {
      reportToConsole(error, trace);
      if (app.mounted) {
        showNotice(app, AppLocalizations.of(app).workoutNotSaved);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = AppRoute.argumentOf<String>(context);
    return Stored(
      read: (services) async => (await services.workouts.workout(id))!,
      onError: workoutCantLoad,
      builder: (context, view) => view == null
          ? const AppPage(title: '', children: [])
          : _page(context, view),
    );
  }

  Widget _page(BuildContext context, WorkoutView view) {
    final texts = AppLocalizations.of(context);
    final now = context.services.now();
    final workout = view.workout;
    final weekday = Formats.of(context)
        .weekday(DateTime.parse(workout.started.day));
    final day = dayOf(context, workout.started, now: now);
    final minutes = view.minutes(now.utc);
    final done = [...view.exercises.where((it) => it.sets.isNotEmpty)];
    return AppPage(
      title: workout.planName ?? texts.tabsTrain,
      sub: minutes == null
          ? texts.historyDate(weekday, day)
          : texts.historyDay(weekday, day, minutes),
      gap: 12,
      bottom: [
        AppButton.secondary(
          texts.plansToBin,
          icon: AppIcons.bin,
          danger: true,
          onPressed: () => unawaited(_once(() => _remove(workout))),
        ),
        Text(
          texts.historyBinNote,
          textAlign: TextAlign.center,
          style: context.text.sub,
        ),
        // So that the message with "Undo" does not lie on the last button.
        if (hasLargeText(context))
          SizedBox(height: MediaQuery.textScalerOf(context).scale(110)),
      ],
      children: [
        Text(
          done.isEmpty ? texts.historyNoSets : texts.historyTapToCorrect,
          style: context.text.bodyMuted,
        ),
        for (final it in done)
          _Exercise(
            it,
            onTap: (set) => unawaited(_once(() => _correct(it, set))),
          ),
      ],
    );
  }
}

class _Exercise extends StatelessWidget {
  const _Exercise(this.exercise, {required this.onTap});

  final ExerciseView exercise;
  final ValueChanged<SetView> onTap;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Semantics(
          header: true,
          child: FitText(
            exercise.exercise.exerciseName,
            style: context.text.rowTitle,
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) => Wrap(
            spacing: _gap,
            runSpacing: _gap,
            children: [
              for (final set in exercise.sets)
                _SetButton(
                  set,
                  // Four in a row, as long as their numbers are short.
                  minWidth: (constraints.maxWidth - 3 * _gap) / 4,
                  onTap: () => onTap(set),
                ),
            ],
          ),
        ),
        for (final set in exercise.sets)
          if (set.set.note case final note?)
            FitText(
              texts.workoutNoteOf(texts.setName(set), note),
              style: context.text.sub,
            ),
      ],
    );
  }

  static const _gap = 6.0;
}

class _SetButton extends StatelessWidget {
  const _SetButton(this.set, {required this.minWidth, required this.onTap});

  final SetView set;
  final double minWidth;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final radius = BorderRadius.circular(12);
    final style = context.text.small;
    final done = texts.effortShort(set.set.done);
    return Semantics(
      button: true,
      label: '${texts.setName(set)}, $done',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: context.colors.background,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: context.colors.line, width: AppSizes.border),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: minWidth,
              minHeight: AppSizes.touch,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(done, style: style.copyWith(color: context.colors.ink)),
                  if (set.isWarmup) Text(texts.workoutWarmup, style: style),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
