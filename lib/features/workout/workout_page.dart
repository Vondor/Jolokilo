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
import '../../domain/workout/effort_rules.dart';
import '../../domain/workout/warmups.dart';
import '../../domain/workout/workout_view.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../pictures/body_picture.dart';
import '../../pictures/exercise_picture.dart';
import '../../pictures/trained_marks.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/fit_text.dart';
import '../exercises/exercise_texts.dart';
import 'change_set_page.dart';
import 'parts/effort_entry.dart';
import 'parts/sets_table.dart';
import 'parts/workout_texts.dart';
import 'rest/running_rest.dart';
import 'which_exercise_page.dart';
import 'workout_done_page.dart';

/// Pictures 2.1 and 2.5, N9, N11, N13 and N14: one exercise at a time.
///
/// Everything it shows comes from the database, so nothing is lost when the
/// user leaves or Android ends the app. Nothing here decides a rule; those are
/// in `docs/WORKOUT_RULES.md`.
class WorkoutPage extends StatefulWidget {
  const WorkoutPage({super.key});

  @override
  State<WorkoutPage> createState() => _WorkoutPageState();
}

class _WorkoutPageState extends State<WorkoutPage> {
  /// After a set is saved the same button already stands for the next one, or
  /// for the next exercise. Taps on the buttons at the bottom don't count
  /// until this time has passed without one. Our own choice: longer than any
  /// double tap, shorter than any set.
  static const _calm = Duration(seconds: 1);

  late final AppServices _services = context.services;
  late final StreamSubscription<void> _changes;
  late final AppLifecycleListener _phone;
  String? _id;

  WorkoutView? _view;
  var _failed = false;
  var _asked = 0;

  /// Something is being saved, or a page or question is open.
  var _busy = false;
  Timer? _calming;
  var _left = false;

  /// The exercise for which the user wants a set more than planned.
  String? _oneMoreFor;

  EffortEntry? _entry;
  (String, int)? _entryFor;

  @override
  void initState() {
    super.initState();
    _changes = _services.database.changes.listen((_) => unawaited(_read()));
    // The notification may have saved a set meanwhile.
    _phone = AppLifecycleListener(onResume: () => unawaited(_read()));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_id != null) return;
    _id = AppRoute.argumentOf<String>(context);
    unawaited(_read());
  }

  @override
  void dispose() {
    unawaited(_changes.cancel());
    _phone.dispose();
    _calming?.cancel();
    _entry?.dispose();
    super.dispose();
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
    if (view == null || view.workout.ended != null) return _leave(view);
    final open = view.open!;
    final before = _view?.open;
    if (before != null &&
        (before.exercise.id != open.exercise.id ||
            before.next.place != open.next.place)) {
      _calmDown();
    }
    final entryFor = (open.exercise.id, open.next.place);
    if (_entryFor != entryFor) {
      final old = _entry;
      // The page still shows it until it is built again.
      if (old != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
      }
      _entry = EffortEntry(open.exercise.kind, open.next.numbers);
      _entryFor = entryFor;
    }
    setState(() {
      _failed = false;
      _view = view;
    });
  }

  /// The workout is over: shows what was done, or goes back if nothing was. A
  /// page or question on top is closed by the user first, then [_do] reads
  /// again.
  void _leave(WorkoutView? view) {
    if (_left || ModalRoute.of(context)?.isCurrent != true) return;
    _left = true;
    if (view == null || view.workout.deletion != null) {
      Navigator.pop(context);
    } else {
      unawaited(
        Navigator.pushReplacementNamed(
          context,
          AppRoute.workoutDone.name,
          arguments: view.workout.id,
        ),
      );
    }
  }

  void _calmDown() {
    _calming?.cancel();
    _calming = Timer(_calm, () {});
  }

  /// Does one thing at a time. What is tapped meanwhile is dropped.
  Future<void> _do(Future<void> Function() action) async {
    if (_busy || _left) return;
    _busy = true;
    try {
      await action();
      if (mounted) await _read();
    } catch (error, trace) {
      reportToConsole(error, trace);
      if (mounted) {
        showNotice(context, AppLocalizations.of(context).workoutNotSaved);
      }
    } finally {
      _busy = false;
    }
  }

  /// For the buttons at the bottom, see [_calm].
  void _press(Future<void> Function() action) {
    if (_calming?.isActive ?? false) return _calmDown();
    unawaited(_do(action));
  }

  Future<void> _log(ExerciseView exercise, Effort numbers) async => _logged(
    await _services.workouts.log(
      exercise.exercise.id,
      place: exercise.next.place,
      entry: SetEntry(numbers),
    ),
  );

  void _logged(LogOutcome? outcome) {
    if (!mounted) return;
    final texts = AppLocalizations.of(context);
    switch (outcome) {
      case null:
        break;
      case SetStored(:final rest):
        _oneMoreFor = null;
        if (rest != null) onRestStarted(context, rest);
      case SetWasThere(:final stored):
        _oneMoreFor = null;
        showNotice(
          context,
          stored.deletion == null
              ? texts.workoutWasSaved(texts.effort(stored.done))
              : texts.workoutChanged,
        );
      case WorkoutIsOver():
        showNotice(context, texts.workoutIsOver);
    }
  }

  Future<void> _goTo(String? workoutExerciseId) async {
    if (workoutExerciseId == null) return;
    _oneMoreFor = null;
    await _services.workouts.openExercise(workoutExerciseId);
  }

  /// The cross and the phone's own back button.
  Future<void> _end(WorkoutView view) async {
    if (!view.isEmpty && !view.isDone) {
      final texts = AppLocalizations.of(context);
      final yes = await showAppSheet<bool>(
        context,
        title: texts.workoutFinishNow,
        children: (context) => [
          Text(
            view.setsDone == 0
                ? texts.workoutFinishOnlyWarmups
                : texts.workoutFinishText(view.setsDone, view.setsPlanned),
            style: context.text.bodyMuted,
          ),
          AppButton.primary(
            texts.workoutFinish,
            onPressed: () => Navigator.pop(context, true),
          ),
          AppButton.secondary(
            texts.workoutKeepTraining,
            onPressed: () => Navigator.pop(context, false),
          ),
        ],
      );
      if (yes != true) return;
    }
    await _finish();
  }

  Future<void> _finish() async => _services.workouts.finish(_id!);

  @override
  Widget build(BuildContext context) {
    final view = _view;
    if (view == null) {
      return _failed
          ? workoutCantLoad(context)
          : const AppPage(title: '', back: false, children: []);
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_do(() => _end(view)));
      },
      child: ListenableBuilder(
        listenable: _entry!,
        builder: (context, _) => _page(context, view, view.open!),
      ),
    );
  }

  Widget _page(BuildContext context, WorkoutView view, ExerciseView open) {
    final texts = AppLocalizations.of(context);
    final exercise = open.exercise;
    final id = exercise.exerciseId;
    final lastTime = open.lastTime;
    final showsNext = !open.isDone || _oneMoreFor == exercise.id;
    // The first time, or if a number is missing, the user enters them here.
    final enters =
        showsNext &&
        (!open.next.isReady || lastTime == null && open.sets.isEmpty);
    final rest = view.rest;
    final notes = [
      for (final set in lastTime?.allSets ?? const <LoggedSet>[])
        if (set.note case final note?)
          (
            set.countsAsWarmup
                ? texts.workoutWarmup
                : texts.workoutSet(lastTime!.sets.indexOf(set) + 1),
            note,
          ),
    ];

    return AppPage(
      title: exercise.exerciseName,
      sub: texts.workoutExerciseOf(
        view.workout.planName ?? texts.tabsTrain,
        view.exercises.indexOf(open) + 1,
        view.exercises.length,
      ),
      back: false,
      gap: 12,
      actions: [
        AppIconButton(
          AppIcons.close,
          label: texts.workoutEnd,
          onPressed: () => _do(() => _end(view)),
        ),
      ],
      footer: [
        if (rest != null) RunningRestLine(rest, key: ValueKey(rest.setId)),
        ..._buttons(context, view, open, showsNext: showsNext, enters: enters),
        // Then the buttons scroll, and the message with "Undo" lies on the end
        // of the page.
        if (hasLargeText(context))
          SizedBox(height: MediaQuery.textScalerOf(context).scale(90)),
      ],
      bottom: [
        if (enters) ...[
          ...effortFields(_entry!),
          if (open.sets.isEmpty && lastTime == null)
            FitText(
              texts.workoutNextTimeYouSee,
              textAlign: TextAlign.center,
              style: context.text.sub,
            ),
        ],
        Row(
          children: [
            if (id != null)
              Expanded(
                child: AppButton.quiet(
                  texts.workoutInfo,
                  onPressed: () => _do(
                    () => AppRoute.exercise.open<void>(context, argument: id),
                  ),
                ),
              ),
            Expanded(
              child: AppButton.quiet(
                showsNext
                    ? texts.workoutNextExercise
                    : texts.workoutOtherExercise,
                onPressed: () => _do(
                  () async =>
                      _goTo(await WhichExercisePage.open(context, view)),
                ),
              ),
            ),
          ],
        ),
      ],
      children: [
        _Picture(open),
        if (open.setsDone == 0 && (lastTime?.warmups.isNotEmpty ?? false))
          _Box(texts.workoutWarmup, [
            texts.workoutWarmupText(
              texts.efforts(lastTime!.warmups.map((it) => it.done)),
            ),
          ]),
        if (open.sets.isEmpty)
          _firstSet(context, open)
        else ...[
          SetsTable(
            open,
            showsNext: showsNext,
            now: _services.now(),
            onTap: (set) => _do(() => correctSet(context, open, set)),
          ),
          FitText(
            texts.workoutTapToCorrect,
            textAlign: TextAlign.center,
            style: context.text.sub,
          ),
        ],
        if (notes.isNotEmpty)
          _Box(texts.workoutNotesLastTime, [
            for (final (set, note) in notes) texts.workoutNoteOf(set, note),
          ]),
      ],
    );
  }

  /// The line of 2.5 before anything was done today.
  Widget _firstSet(BuildContext context, ExerciseView open) {
    final texts = AppLocalizations.of(context);
    final lastTime = open.lastTime;
    final number = open.next.number;
    final planned = open.setsPlanned;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 4,
      children: [
        FitText(
          planned == null
              ? texts.workoutSet(number)
              : texts.workoutSetOf(number, planned),
          style: context.text.pageTitle,
        ),
        FitText(
          lastTime == null
              ? texts.workoutFirstTime
              : texts.exercisesLatest(
                  dayOf(
                    context,
                    lastTime.workout.started,
                    now: _services.now(),
                  ),
                  texts.effort(lastTime.sets.first.done),
                ),
          style: context.text.bodyMuted,
        ),
      ],
    );
  }

  List<Widget> _buttons(
    BuildContext context,
    WorkoutView view,
    ExerciseView open, {
    required bool showsNext,
    required bool enters,
  }) {
    final texts = AppLocalizations.of(context);
    Widget main(String label, Future<void> Function() action) =>
        AppButton.primary(
          label,
          size: AppButtonSize.huge,
          onPressed: () => _press(action),
        );

    if (!showsNext) {
      final next = view.after(open);
      return [
        if (next == null)
          main(texts.workoutFinish, _finish)
        else
          main(
            texts.workoutNext(next.exercise.exerciseName),
            () => _goTo(next.exercise.id),
          ),
        AppButton.secondary(
          texts.workoutOneMoreSet,
          onPressed: () => _press(() async {
            _calmDown();
            setState(() => _oneMoreFor = open.exercise.id);
          }),
        ),
      ];
    }
    if (enters) {
      final entry = _entry!;
      final numbers = entry.numbers;
      return [
        switch (entry.missing) {
          null => main(
            texts.workoutSaveThis(texts.effortUnbroken(numbers)),
            () => _log(open, numbers),
          ),
          final part => AppButton.primary(
            switch (part) {
              EffortPart.weight => texts.workoutEnterWeight,
              EffortPart.reps => texts.workoutEnterReps,
              EffortPart.seconds => texts.workoutEnterSeconds,
            },
            size: AppButtonSize.huge,
            onPressed: () => entry.enter(part),
          ),
        },
      ];
    }
    final next = open.next;
    final numbers = texts.effortUnbroken(next.numbers);
    // What the plan says is only "the same again" if it was just done.
    final isSame =
        next.from == NumbersFrom.lastTime ||
        open.sets.any((it) => it.set.done.isSameAs(next.numbers));
    return [
      main(
        isSame
            ? texts.workoutSameAgain(numbers)
            : texts.workoutSaveThis(numbers),
        () => _log(open, next.numbers),
      ),
      AppButton.secondary(
        texts.workoutChangeNumbers,
        onPressed: () =>
            _press(() async => _logged(await enterSet(context, open))),
      ),
    ];
  }
}

/// The movement, or the muscles as long as nobody has drawn it. The muscles
/// stay small here: the exercise info has the large picture with its key.
class _Picture extends StatelessWidget {
  const _Picture(this.open);

  final ExerciseView open;

  @override
  Widget build(BuildContext context) {
    final marks = marksOf({for (final it in open.muscles) it.muscle: it.role});
    final id = open.exercise.exerciseId;
    if (ExercisePicture.hasMovement(id)) {
      return ExercisePicture(
        exercise: id,
        name: open.exercise.exerciseName,
        muscles: marks,
      );
    }
    return Center(
      child: SizedBox(height: 168, child: BodyPicture(marks: marks)),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box(this.title, this.lines);

  final String title;
  final List<String> lines;

  @override
  Widget build(BuildContext context) => AppBox(
    gap: 2,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    children: [
      FitText(title, style: context.text.label),
      for (final line in lines) FitText(line, style: context.text.bodyMuted),
    ],
  );
}
