// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/plans/plan_editor.dart';
import '../../data/plans/plan_goals.dart';
import '../../domain/exercises/known_exercise.dart';
import '../../domain/model/choices.dart';
import '../../domain/model/records.dart';
import '../../domain/plans/plan_content.dart';
import '../../domain/plans/set_goals.dart';
import '../../domain/workout/effort_rules.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import '../../widgets/fit_text.dart';
import '../../widgets/number_kind.dart';
import '../../widgets/number_stepper.dart';
import '../../widgets/tap_guard.dart';
import '../exercises/exercise_texts.dart';
import 'editor/add_exercises.dart';
import 'editor/set_goals_list.dart';
import 'list/plan_actions.dart';

/// The numbers on the page, in the units of the database.
typedef _Numbers = ({
  int sets,

  /// What each set asks for, from the first one on. There can be more than
  /// [sets]: whoever takes a set away and adds it again gets its numbers back.
  List<Effort> each,
  int rest,
  bool inAll,
});

extension on _Numbers {
  SetGoals get goals => SetGoals.each([...each.take(sets)]);

  bool isSameAs(_Numbers other) =>
      goals.isSameAs(other.goals) && rest == other.rest && inAll == other.inAll;
}

/// Picture 1.8. One entry is for all sets; "Different for each set" makes a
/// list of them instead. "Save" stores the numbers. So does going back, which then
/// offers "Undo", and leaving the app, for example for a call.
class PlanExercisePage extends StatefulWidget {
  const PlanExercisePage({super.key});

  @override
  State<PlanExercisePage> createState() => _PlanExercisePageState();
}

class _PlanExercisePageState extends State<PlanExercisePage> {
  late final AppLifecycleListener _app;
  late final PlanEditor _editor = context.planEditor;
  String? _id;
  var _failed = false;

  PlanExercise? _opened;
  late _Numbers _opening;
  late KnownExercise _exercise;
  late List<String> _otherPlans;
  late _Numbers _numbers;
  late _Numbers _storedNumbers;

  /// Whether the page has a goal for each set. Without it all of them are the
  /// same.
  late bool _isEach;

  /// The goals before they were made the same, and what they became.
  ({List<Effort> each, Effort became})? _wereDifferent;

  /// Every row this page has changed so far, as it was before.
  List<PlanRow> _before = const [];

  /// One after the other, so that the last numbers win.
  Future<bool> _storing = Future.value(true);
  var _leaving = false;

  @override
  void initState() {
    super.initState();
    _app = AppLifecycleListener(onHide: () => _store().ignore());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_id != null) return;
    _id = AppRoute.argumentOf<String>(context);
    _load().ignore();
  }

  @override
  void dispose() {
    _app.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await context.services.exerciseList;
      final found = await _editor.readExercise(_id!, list);
      // Not in the plan any more: the page stays empty, with its way back.
      if (!mounted || found == null) return;
      setState(() {
        _opened = found.it.planned;
        _exercise = found.it.exercise;
        _otherPlans = found.otherPlans;
        _numbers = _storedNumbers = _opening = _numbersOf(found.it);
        _isEach = found.it.goals.differ;
      });
    } catch (error, trace) {
      reportToConsole(error, trace);
      if (mounted) setState(() => _failed = true);
    }
  }

  static _Numbers _numbersOf(PlannedExercise it) => (
    sets: it.goals.sets,
    each: it.goals.each,
    rest: it.planned.restSeconds,
    inAll: it.planned.weightInAllPlans,
  );

  Future<bool> _store({bool offerUndo = false}) =>
      _storing = _storing.then((_) => _storeNow(offerUndo: offerUndo));

  Future<bool> _storeNow({required bool offerUndo}) async {
    final opened = _opened;
    if (opened == null || !mounted) return true;
    final numbers = _numbers;
    Future<void> change() async {
      if (numbers.isSameAs(_storedNumbers)) return;
      // An older "Undo" would take these numbers away as well.
      removeNotice(context);
      final goals = numbers.goals;
      _before = await _editor.changeExercise(
        PlanExercise(
          id: opened.id,
          planId: opened.planId,
          exerciseId: opened.exerciseId,
          position: opened.position,
          sets: goals.sets,
          target: goals.target,
          restSeconds: numbers.rest,
          weightInAllPlans: numbers.inAll,
        ),
        goals: goals,
        // What was stored on the way does not count, such as a higher weight
        // that was corrected after the call.
        startFrom: _before,
      );
      _storedNumbers = numbers;
    }

    if (!offerUndo) return changePlans(context, (_) => change());
    final text = AppLocalizations.of(context).plansExerciseChanged(_name);
    return changePlansWithUndo(context, (_) async {
      await change();
      // Also what was stored on the way, while the app was in the background.
      final before = _before;
      return (text, () => _editor.putBack(before));
    });
  }

  Future<void> _leave({required bool offerUndo}) async {
    if (_leaving) return;
    _leaving = true;
    try {
      final isStored = await _store(offerUndo: offerUndo);
      if (isStored && mounted && isStillOpen(context)) Navigator.pop(context);
    } finally {
      _leaving = false;
    }
  }

  Future<void> _remove() async {
    if (_leaving) return;
    _leaving = true;
    final text = AppLocalizations.of(context).plansExerciseRemoved(_name);
    try {
      // With the numbers on the page, in case it comes back.
      if (!await _store() || !mounted) return;
      final isDone = await changePlansWithUndo(
        context,
        (_) async => (text, await _editor.removeExercise(_id!)),
      );
      if (isDone && mounted && isStillOpen(context)) Navigator.pop(context);
    } finally {
      _leaving = false;
    }
  }

  String get _name => _exercise.nameIn(AppLocalizations.of(context).localeName);

  void _set({int? sets, List<Effort>? each, int? rest, bool? inAll}) {
    final goals = each ?? _numbers.each;
    final count = sets ?? _numbers.sets;
    setState(
      () => _numbers = (
        sets: count,
        each: [
          ...goals,
          // A new set goes on like the last one.
          for (var i = goals.length; i < count; i++) goals.last,
        ],
        rest: rest ?? _numbers.rest,
        inAll: inAll ?? _numbers.inAll,
      ),
    );
  }

  void _setAll(Effort goal) =>
      _set(each: [for (final _ in _numbers.each) goal]);

  void _setOne(int index, Effort goal) => _set(
    each: [for (final (i, it) in _numbers.each.indexed) i == index ? goal : it],
  );

  /// The goals that "Undo" brings back, as long as nobody typed something new.
  List<Effort>? get _bringsBack => switch (_wereDifferent) {
    (:final each, :final became)
        when !_isEach && _numbers.each.first.isSameAs(became) =>
      each,
    _ => null,
  };

  /// On: every set starts with the numbers of today. Off: all sets become like
  /// the heaviest one, which the page says; "Undo" or the switch itself brings
  /// the others back.
  void _setIsEach(bool isEach) {
    // What is below the switch now is something else.
    TapGuard.of(context)?.changed(alsoLater: false);
    final were = _bringsBack;
    _isEach = isEach;
    if (isEach) {
      _wereDifferent = null;
      return _set(each: were);
    }
    final goals = _numbers.goals;
    _wereDifferent = goals.differ
        ? (each: _numbers.each, became: goals.target)
        : null;
    _setAll(goals.target);
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return plansNotRead(context);
    final opened = _opened;
    if (opened == null) return const AppPage(title: '', children: []);
    final texts = AppLocalizations.of(context);
    final isChanged = !_numbers.isSameAs(_opening);
    return PopScope<Object?>(
      canPop: !isChanged && _storedNumbers.isSameAs(_opening),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave(offerUndo: isChanged).ignore();
      },
      child: AppPage(
        title: _name,
        actions: [
          AppIconButton(
            AppIcons.bin,
            label: texts.plansRemoveExercise,
            onPressed: _remove,
          ),
        ],
        footer: [
          AppButton.primary(
            texts.commonSave,
            onPressed: () => _leave(offerUndo: false),
          ),
        ],
        children: _content(texts),
      ),
    );
  }

  List<Widget> _content(AppLocalizations texts) => [
    NumberStepper(
      label: texts.plansSets,
      value: _numbers.sets,
      min: 1,
      max: 99,
      onChanged: (it) => _set(sets: it),
    ),
    // Here nothing above it changes, so it stays below the finger.
    AppBox(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      children: [
        AppSwitchRow(
          title: texts.plansEach,
          sub: _exercise.kind == ExerciseKind.weightAndReps
              ? texts.plansEachNote
              : texts.plansEachNoteAmount,
          on: _isEach,
          last: true,
          onChanged: _setIsEach,
        ),
        if (_bringsBack != null)
          Semantics(
            liveRegion: true,
            child: FitText(
              texts.plansAllSame(
                _numbers.sets,
                texts.effort(_numbers.each.first),
              ),
              style: context.text.body,
            ),
          ),
        if (_bringsBack != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AppButton.secondary(
              texts.commonUndo,
              onPressed: () => _setIsEach(true),
            ),
          ),
      ],
    ),
    if (_isEach)
      SetGoalsList(
        kind: _exercise.kind,
        goals: [..._numbers.each.take(_numbers.sets)],
        onChanged: _setOne,
      )
    else
      GoalSteppers(
        kind: _exercise.kind,
        goal: _numbers.each.first,
        onChanged: _setAll,
      ),
    NumberStepper(
      label: texts.plansRest,
      value: _numbers.rest,
      kind: const NumberKind.clock(),
      step: 15,
      max: 3600,
      unit: texts.plansMinutes,
      onChanged: (it) => _set(rest: it),
    ),
    ?_allPlans(texts),
  ];

  /// Only if there is a weight and another plan it could go into. Weights that
  /// differ from set to set stay in their plan (D-059).
  Widget? _allPlans(AppLocalizations texts) {
    if (_exercise.kind != ExerciseKind.weightAndReps || _otherPlans.isEmpty) {
      return null;
    }
    if (_numbers.goals.differ) {
      return Text(texts.plansOnlyHere, style: context.text.bodyMuted);
    }
    final plans = _otherPlans.map(texts.plansQuoted).join(', ');
    return AppBox(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      children: [
        AppSwitchRow(
          title: texts.plansInAll,
          sub: texts.plansAlsoIn(_name, plans),
          on: _numbers.inAll,
          last: true,
          onChanged: (it) => _set(inAll: it),
        ),
      ],
    );
  }
}
