// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:ui' show clampDouble;

import 'package:intl/intl.dart' show toBeginningOfSentenceCase;
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/muscles/current_split.dart';
import '../../data/muscles/limits_store.dart';
import '../../data/muscles/trained_workouts.dart';
import '../../data/progress/too_much_store.dart';
import '../../domain/model/choices.dart' hide Stored;
import '../../domain/model/moment.dart';
import '../../domain/model/records.dart';
import '../../domain/muscles/muscle_balance.dart';
import '../../domain/muscles/planned_sets.dart';
import '../../domain/muscles/set_limits.dart';
import '../../domain/muscles/trained_sets.dart';
import '../../domain/plans/plan_content.dart';
import '../../domain/progress/too_much.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../pictures/body_key.dart';
import '../../pictures/body_picture.dart';
import '../../pictures/muscle.dart';
import '../../pictures/trained_marks.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_choices.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import '../../widgets/fit_text.dart';
import '../exercises/exercise_texts.dart';
import '../plans/editor/add_exercises.dart';
import '../plans/list/plan_actions.dart';
import '../workout/parts/workout_texts.dart';
import 'muscle_page.dart';
import 'muscle_texts.dart';
import 'often_page.dart';
import 'today.dart';
import 'too_much_box.dart';

/// Pictures 3.1 (dark: 8.3), 3.3 and 3.6: what the plans of the current folder train
/// in a week, and what was really trained lately.
class MusclesPage extends StatefulWidget {
  const MusclesPage({super.key});

  @override
  State<MusclesPage> createState() => _MusclesPageState();
}

/// What both halves of the page need, read together.
typedef _Read = ({
  CurrentSplit split,
  List<TrainedWorkout> workouts,
  bool hasTrained,
  MuscleLimits limits,
  TooMuchFacts tooMuch,
});

class _MusclesPageState extends State<MusclesPage> {
  var _showsTrained = false;
  var _period = TrainedPeriod.sevenDays;

  static Future<_Read> _read(AppServices services) async {
    final database = services.database;
    final list = await services.exerciseList;
    final workouts = await database.trainedWorkouts(
      list,
      now: services.now(),
      weeks: weeksForTooMuch,
    );
    final limits = await database.muscleLimits();
    return (
      split: await database.currentSplit(list),
      workouts: workouts,
      hasTrained: await database.hasTrained(),
      limits: limits,
      tooMuch: await services.tooMuch.read(
        list,
        workouts: workouts,
        limits: limits,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Today(
    builder: (context, now) => Stored(
      read: _read,
      onError: (context) => _page(context, [
        Text(
          AppLocalizations.of(context).musclesNotRead,
          style: context.text.bodyMuted,
        ),
      ]),
      builder: (context, stored) => _page(context, [
        AppSegments(
          choices: {
            false: AppLocalizations.of(context).musclesPlanned,
            true: AppLocalizations.of(context).musclesTrained,
          },
          chosen: _showsTrained,
          onChosen: (it) => setState(() => _showsTrained = it),
        ),
        if (stored != null)
          ..._showsTrained
              ? _trained(context, stored, now)
              : _planned(context, stored),
      ]),
    ),
  );

  Widget _page(BuildContext context, List<Widget> children) => AppPage(
    title: AppLocalizations.of(context).tabsMuscles,
    back: false,
    gap: 12,
    // So that the message with "Undo" does not lie on the last lines.
    bottom: [if (hasLargeText(context)) const NoticeRoom()],
    children: children,
  );

  List<Widget> _planned(BuildContext context, _Read stored) {
    final folder = stored.split.folder;
    final plans = stored.split.plans;
    if (folder == null) return [_NoFolder(stored.split.hasPlans)];
    if (plans.isEmpty) return [_NoPlan(folder)];
    final balance = plannedBalance(folder, plans);
    return [
      ..._picture(context, balance, stored.limits, width: 304),
      _Result(balance, stored.limits, plans),
      _Counted(folder, [for (final it in plans) it.plan]),
      ..._notChecked(context, balance),
    ];
  }

  List<Widget> _trained(BuildContext context, _Read stored, Moment now) {
    final balance = trainedBalance(stored.workouts, period: _period, now: now);
    final hint = stored.tooMuch.hint(now);
    final lighterWeek = stored.tooMuch.lighterWeek(now);
    final texts = AppLocalizations.of(context);
    final periods = Center(
      child: AppChips(
        children: [
          for (final it in TrainedPeriod.values)
            AppChip(
              texts.musclesLastDays(it.days),
              chosen: it == _period,
              onTap: () => setState(() => _period = it),
            ),
        ],
      ),
    );
    return [
      // As in picture 3.6, a hint has the place directly below the body.
      if (hint == null) periods,
      ..._picture(
        context,
        balance,
        stored.limits,
        width: hint == null ? 322 : _widthBesideHint(context),
        maybeTooMuch: hint?.muscle,
        onTap: (it) => openPlanPage<void>(
          context,
          MusclePage(trainedMuscleOf(it), _period),
        ).ignore(),
      ),
      if (lighterWeek != null) LighterWeekBox(lighterWeek),
      if (hint != null) ...[
        TooMuchBox(hint),
        periods,
      ] else
        _trainedNote(context, stored, balance, now),
      ..._notChecked(context, balance),
    ];
  }

  /// So that both buttons of the hint are in sight without scrolling, also in
  /// German and Polish on a phone as high as the pictures. The bars of the
  /// phone take some of the height; the muscles must stay easy to tell apart.
  static double _widthBesideHint(BuildContext context) {
    final it = MediaQuery.of(context);
    final missing = 844 - (it.size.height - it.padding.vertical);
    return clampDouble(240 - missing * 0.86, 200, 272);
  }

  Widget _trainedNote(
    BuildContext context,
    _Read stored,
    MuscleBalance balance,
    Moment now,
  ) {
    final texts = AppLocalizations.of(context);
    if (!stored.hasTrained) {
      return _Note(
        title: texts.musclesNeverTrained,
        text: texts.musclesNeverTrainedText,
      );
    }
    if (balance.isEmpty && balance.hasSets) {
      return _Note(
        title: texts.musclesOthersOnly(_period.days),
        text: texts.musclesOthersOnlyText,
      );
    }
    if (balance.isEmpty) {
      return _Note(
        title: texts.musclesPause(_period.days),
        text: texts.musclesPauseText,
      );
    }
    final every = switch (_period) {
      TrainedPeriod.sevenDays => texts.musclesEverySet,
      TrainedPeriod.fourteenDays => texts.musclesEverySetPerWeek,
    };
    final less = switch (stored.split.folder) {
      null => null,
      final folder => texts.doneLess(
        timesOfPlans(
          folder,
          stored.split.plans,
          stored.workouts,
          period: _period,
          now: now,
        ),
        _period,
      ),
    };
    if (less case (final title, final line)) {
      return _Note(title: title, line: line, text: every);
    }
    final missing = balance.withLevel(MuscleLevel.nothing, stored.limits);
    return _Note(
      title: missing.isEmpty
          ? texts.musclesAllDone
          : texts.musclesNotTrained(
              texts.musclesAnd(missing, inSentence: true),
            ),
      text: every,
    );
  }

  List<Widget> _picture(
    BuildContext context,
    MuscleBalance balance,
    MuscleLimits limits, {
    required double width,
    TrainedMuscle? maybeTooMuch,
    ValueChanged<Muscle>? onTap,
  }) => [
    Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width),
        child: BodyPicture(
          marks: {
            ...balanceMarks(balance, limits),
            if (maybeTooMuch != null)
              Muscle.values.byName(maybeTooMuch.name): MuscleMark.maybeTooMuch,
          },
          onMuscleTap: onTap,
        ),
      ),
    ),
    BodyKey(
      marks: maybeTooMuch == null
          ? MuscleMark.trainedKey
          : const [MuscleMark.maybeTooMuch],
      style: context.text.tab.copyWith(color: context.colors.ink),
    ),
  ];

  List<Widget> _notChecked(BuildContext context, MuscleBalance balance) => [
    if (balance.notChecked.isNotEmpty)
      Text(
        AppLocalizations.of(context).notCheckedOnes(balance.notChecked),
        style: context.text.sub,
      ),
  ];
}

/// A box that says one thing, with one button for what to do next.
class _Note extends StatelessWidget {
  const _Note({
    required this.title,
    this.line,
    this.text,
    this.button,
    this.onPressed,
  });

  final String title;

  /// Belongs to the title, above [text].
  final String? line;
  final String? text;
  final String? button;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => AppBox(
    children: [
      FitText(title, style: context.text.boxTitle),
      if (line case final line?) FitText(line, style: context.text.body),
      if (text case final text?) Text(text, style: context.text.bodyMuted),
      if (button case final button?)
        AppButton.primary(button, onPressed: onPressed),
    ],
  );
}

class _NoFolder extends StatelessWidget {
  const _NoFolder(this.hasPlans);

  final bool hasPlans;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return hasPlans
        ? _Note(
            title: texts.musclesNoFolder,
            text: texts.musclesNoFolderText,
            button: texts.homePlans,
            onPressed: () => AppRoute.plans.open<void>(context),
          )
        : _Note(
            title: texts.plansNone,
            text: texts.musclesNoPlanText,
            button: texts.plansNewPlan,
            onPressed: () => AppRoute.newPlan.open<void>(context),
          );
  }
}

class _NoPlan extends StatelessWidget {
  const _NoPlan(this.folder);

  final Folder folder;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return _Note(
      title: texts.musclesFolderEmpty(folder.name),
      text: texts.musclesNoPlanText,
      button: texts.plansAddPlan,
      onPressed: () =>
          AppRoute.newPlan.open<void>(context, argument: folder.id),
    );
  }
}

/// What the picture shows, in words, and how to close a gap.
class _Result extends StatelessWidget {
  const _Result(this.balance, this.limits, this.plans);

  final MuscleBalance balance;
  final MuscleLimits limits;
  final List<PlanContent> plans;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    if (balance.isEmpty) {
      final filled = plans.where((it) => it.exercises.isNotEmpty);
      return filled.isNotEmpty &&
              filled.every((it) => it.plan.timesPerWeek == 0)
          ? _Note(title: texts.musclesNoneTrained, text: texts.musclesAllAtZero)
          : _Note(
              title: texts.musclesNoneTrained,
              text: texts.musclesNoneText,
              button: texts.musclesShowExercises,
              onPressed: () => _showExercises(context, null),
            );
    }
    final missing = balance.withLevel(MuscleLevel.nothing, limits);
    if (missing.isNotEmpty) {
      return _Note(
        title: texts.musclesNotTrained(
          texts.musclesAnd(missing, inSentence: true),
        ),
        text: texts.musclesCloseGap,
        button: texts.musclesShowExercises,
        onPressed: () => _showExercises(context, missing.first),
      );
    }
    final little = balance.withLevel(MuscleLevel.little, limits);
    return _Note(
      title: texts.musclesAllTrained,
      text: little.isEmpty
          ? null
          : texts.musclesOnlyLittle(texts.musclesAnd(little, inSentence: true)),
    );
  }

  /// Every exercise that is chosen there goes into a plan at once, so the plan
  /// has to be known before.
  Future<void> _showExercises(
    BuildContext context,
    TrainedMuscle? muscle,
  ) async {
    final texts = AppLocalizations.of(context);
    final planId = plans.length == 1
        ? plans.single.plan.id
        : await showAppSheet<String>(
            context,
            title: texts.musclesWhichPlan,
            children: (context) => [
              for (final PlanContent(:plan) in plans)
                AppRow(
                  title: plan.name,
                  sub: toBeginningOfSentenceCase(
                    texts.musclesAWeek(texts.musclesTimes(plan.timesPerWeek)),
                    texts.localeName,
                  ),
                  trailing: const SizedBox.shrink(),
                  last: plan == plans.last.plan,
                  onTap: () => Navigator.pop(context, plan.id),
                ),
              AppButton.quiet(
                texts.commonCancel,
                onPressed: () => Navigator.pop(context),
              ),
            ],
          );
    if (planId == null || !context.mounted) return;
    await addExercises(context, planId, muscle: muscle);
  }
}

/// "Counted: each plan twice a week" and the way to change it.
class _Counted extends StatelessWidget {
  const _Counted(this.folder, this.plans);

  final Folder folder;
  final List<Plan> plans;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final text = FitText(
      texts.countedTimes(plans),
      style: context.text.bodyMuted.copyWith(fontWeight: FontWeight.w500),
    );
    final button = Semantics(
      container: true,
      button: true,
      label: texts.musclesChangeSpoken,
      onTap: () => _change(context),
      excludeSemantics: true,
      child: AppButton.quiet(
        texts.musclesChange,
        accent: true,
        wide: false,
        onPressed: () => _change(context),
      ),
    );
    return hasLargeText(context)
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [text, button],
          )
        : Row(
            spacing: 8,
            children: [
              Expanded(child: text),
              button,
            ],
          );
  }

  void _change(BuildContext context) {
    // An older "Undo" would change the numbers behind the page that shows them.
    removeNotice(context);
    openPlanPage<void>(context, OftenPage(folder, plans)).ignore();
  }
}
