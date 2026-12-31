// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/services.dart';
import '../../app/stored.dart';
import '../../data/plans/plan_editor.dart';
import '../../data/plans/plan_goals.dart';
import '../../domain/exercises/known_exercise.dart';
import '../../domain/model/choices.dart';
import '../../domain/model/records.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import '../../widgets/number_kind.dart';
import '../../widgets/number_stepper.dart';
import 'editor/add_exercises.dart';
import 'list/plan_actions.dart';

/// The numbers on the page, in the units of the database.
typedef _Numbers = ({
  int sets,
  int? grams,
  int? reps,
  int? seconds,
  int rest,
  bool inAll,
});

/// Picture 1.8. "Save" stores the numbers. So does going back, which then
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
  late KnownExercise _exercise;
  late List<String> _otherPlans;
  late _Numbers _numbers;
  late _Numbers _storedNumbers;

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
        _numbers = _storedNumbers = _numbersOf(found.it.planned);
      });
    } catch (error, trace) {
      reportToConsole(error, trace);
      if (mounted) setState(() => _failed = true);
    }
  }

  static _Numbers _numbersOf(PlanExercise it) => (
    sets: it.sets,
    grams: it.target.weightGrams,
    reps: it.target.reps,
    seconds: it.target.seconds,
    rest: it.restSeconds,
    inAll: it.weightInAllPlans,
  );

  Future<bool> _store({bool offerUndo = false}) =>
      _storing = _storing.then((_) => _storeNow(offerUndo: offerUndo));

  Future<bool> _storeNow({required bool offerUndo}) async {
    final opened = _opened;
    if (opened == null || !mounted) return true;
    final numbers = _numbers;
    Future<void> change() async {
      if (numbers == _storedNumbers) return;
      // An older "Undo" would take these numbers away as well.
      removeNotice(context);
      _before = await _editor.changeExercise(
        PlanExercise(
          id: opened.id,
          planId: opened.planId,
          exerciseId: opened.exerciseId,
          position: opened.position,
          sets: numbers.sets,
          target: Effort(
            weightGrams: numbers.grams,
            reps: numbers.reps,
            seconds: numbers.seconds,
          ),
          restSeconds: numbers.rest,
          weightInAllPlans: numbers.inAll,
        ),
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

  void _set({
    int? sets,
    int? Function()? grams,
    int? reps,
    int? seconds,
    int? rest,
    bool? inAll,
  }) => setState(
    () => _numbers = (
      sets: sets ?? _numbers.sets,
      grams: grams == null ? _numbers.grams : grams(),
      reps: reps ?? _numbers.reps,
      seconds: seconds ?? _numbers.seconds,
      rest: rest ?? _numbers.rest,
      inAll: inAll ?? _numbers.inAll,
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (_failed) return plansNotRead(context);
    final opened = _opened;
    if (opened == null) return const AppPage(title: '', children: []);
    final texts = AppLocalizations.of(context);
    final old = _numbersOf(opened);
    final isChanged = _numbers != old;
    return PopScope<Object?>(
      canPop: !isChanged && _storedNumbers == old,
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
        children: [..._steppers(texts), ?_allPlans(texts)],
      ),
    );
  }

  List<Widget> _steppers(AppLocalizations texts) => [
    NumberStepper(
      label: texts.plansSets,
      value: _numbers.sets,
      min: 1,
      max: 99,
      onChanged: (it) => _set(sets: it),
    ),
    if (_exercise.kind == ExerciseKind.weightAndReps)
      NumberStepper(
        label: texts.plansWeight,
        value: _numbers.grams,
        kind: const NumberKind.decimal(3),
        step: 2500,
        max: 999000,
        unit: texts.plansKilos,
        onChanged: (it) => _set(grams: () => it),
        onCleared: () => _set(grams: () => null),
      ),
    if (_exercise.kind == ExerciseKind.seconds)
      NumberStepper(
        label: texts.plansSeconds,
        value: _numbers.seconds,
        step: 5,
        min: 1,
        max: 9999,
        onChanged: (it) => _set(seconds: it),
      )
    else
      NumberStepper(
        label: texts.plansReps,
        value: _numbers.reps,
        min: 1,
        max: 999,
        onChanged: (it) => _set(reps: it),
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
  ];

  /// Only if there is a weight and another plan it could go into.
  Widget? _allPlans(AppLocalizations texts) {
    if (_exercise.kind != ExerciseKind.weightAndReps || _otherPlans.isEmpty) {
      return null;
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
