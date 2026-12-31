// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/home/home_queries.dart';
import '../../data/workouts/workout_service.dart';
import '../../domain/model/moment.dart';
import '../../domain/model/records.dart';
import '../../domain/plans/plan_library.dart';
import '../../domain/workout/workout_view.dart';
import '../../l10n/formats.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import '../../widgets/fit_text.dart';
import '../backup/backup_warning.dart';
import '../history/history_texts.dart';
import '../muscles/today.dart';
import '../workout/parts/workout_texts.dart';
import '../workout/start_workout.dart';

/// Picture 1.3 (dark: 8.1), with the way to the past workouts of N17 and the
/// unfinished workout of N20 (both provisional).
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final AppLifecycleListener _phone;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    _phone = AppLifecycleListener(onResume: _onResume);
  }

  /// Meanwhile the notification may have stored a set, and "today" may have
  /// become "yesterday".
  void _onResume() {
    setState(() {});
    unawaited(
      context.services.database.noticeOutsideChanges().onError<Object>(
        reportToConsole,
      ),
    );
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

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

  Future<void> _finish(String workoutId) async {
    final outcome = await context.services.workouts.finish(workoutId);
    if (outcome != FinishOutcome.saved || !mounted) return;
    await AppRoute.workoutDone.open<void>(context, argument: workoutId);
  }

  @override
  Widget build(BuildContext context) =>
      Today(builder: (context, _) => _home(context));

  Widget _home(BuildContext context) => Stored(
    read: (services) => readHome(services.database),
    onError: (context) => AppPage(
      title: AppLocalizations.of(context).tabsTrain,
      back: false,
      children: [
        Text(
          AppLocalizations.of(context).homeCantLoad,
          style: context.text.bodyMuted,
        ),
      ],
    ),
    builder: (context, content) => ListenableBuilder(
      listenable: context.services.backup,
      builder: (context, _) => _page(context, content),
    ),
  );

  Widget _page(BuildContext context, HomeContent? content) {
    final texts = AppLocalizations.of(context);
    return AppPage(
      title: texts.tabsTrain,
      back: false,
      actions: [
        AppIconButton(
          AppIcons.folder,
          label: texts.homePlans,
          onPressed: () => AppRoute.plans.open<void>(context),
        ),
      ],
      bottom: [
        // So that the message with "Undo" does not lie on the last row.
        if (hasLargeText(context))
          SizedBox(height: MediaQuery.textScalerOf(context).scale(110)),
      ],
      children: content == null ? const [] : _content(context, content),
    );
  }

  List<Widget> _content(BuildContext context, HomeContent content) {
    final texts = AppLocalizations.of(context);
    final now = context.services.now();
    final unfinished = content.unfinished;
    final newest = content.newestPast;
    final others = content.next?.others ?? const [];
    final cardio = AppRow(
      title: texts.cardioTitle,
      sub: texts.homeCardioSub,
      icon: AppIcons.run,
      last: true,
      onTap: () => AppRoute.cardio.open<void>(context),
    );
    return [
      if (unfinished != null) ...[
        _Unfinished(
          unfinished,
          now: now,
          onContinue: () => AppRoute.workout.open<void>(
            context,
            argument: unfinished.workout.id,
          ),
          onFinish: () => _once(() => _finish(unfinished.workout.id)),
        ),
        Text(
          unfinished.setsDone == 0
              ? texts.workoutFinishOnlyWarmups
              : texts.homeSavedEitherWay(unfinished.setsDone),
          textAlign: TextAlign.center,
          style: context.text.bodyMuted,
        ),
        cardio,
      ] else ...[
        ?BackupWarning.ifNeeded(
          context,
          putOffOn: content.reminderPutOffOn,
          passwordPutOffOn: content.passwordPutOffOn,
        ),
        if (content.next case final next?)
          _Next(next.plan, content)
        else
          _NoPlan(content.library),
        if (content.next != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Semantics(
              header: true,
              child: Text(
                texts.homePickAnother,
                style: context.text.sectionTitle,
              ),
            ),
          ),
        Column(
          children: [
            for (final line in others)
              AppRow(
                title: line.plan.name,
                sub: _sub(context, line, content.lastDone[line.plan.id], now),
                icon: AppIcons.train,
                onTap: () =>
                    AppRoute.plan.open<void>(context, argument: line.plan.id),
              ),
            cardio,
          ],
        ),
      ],
      if (newest != null)
        AppBox(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          children: [
            AppRow(
              title: texts.historyTitle,
              sub: texts.homePastLast(
                texts.nameOf(newest),
                dayWords(context, newest.when.day, now: now, on: true),
              ),
              icon: AppIcons.calendar,
              last: true,
              onTap: () => AppRoute.history.open<void>(context),
            ),
          ],
        ),
    ];
  }

  static String _sub(
    BuildContext context,
    PlanLine line,
    String? lastDone,
    Moment now,
  ) {
    final texts = AppLocalizations.of(context);
    if (line.exercises == 0) return texts.plansNoExercises;
    final sets = texts.commonSets(line.sets);
    return lastDone == null
        ? texts.homeNotDone(sets)
        : texts.homeLastDone(sets, dayWords(context, lastDone, now: now));
  }
}

/// The green box: a line, a large name, a line and what to do.
class _Card extends StatelessWidget {
  const _Card({
    required this.above,
    required this.name,
    required this.below,
    required this.buttons,
  });

  final String above;
  final String name;
  final String below;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) => AppBox.strong(
    builder: (context) => [
      FitText(
        above,
        style: context.text.body.copyWith(fontWeight: FontWeight.w500),
      ),
      Semantics(header: true, child: FitText(name, style: context.text.hero)),
      FitText(below, style: context.text.body),
      const SizedBox(height: 2),
      ...buttons,
    ],
  );
}

class _Next extends StatelessWidget {
  const _Next(this.line, this.content);

  final PlanLine line;
  final HomeContent content;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final minutes = content.minutes;
    final plan = line.plan;
    return _Card(
      above: switch (content.library.current) {
        final folder? => texts.homeNextIn(folder.name),
        null => texts.homeNewest,
      },
      name: plan.name,
      below: minutes == null
          ? texts.plansNoExercises
          : texts.homeContent(
              texts.commonExercises(line.exercises),
              texts.commonSets(line.sets),
              minutes,
            ),
      buttons: [
        if (minutes == null)
          AppButton.primary(
            texts.plansChange,
            size: AppButtonSize.large,
            onPressed: () =>
                AppRoute.changePlan.open<void>(context, argument: plan.id),
          )
        else
          AppButton.primary(
            texts.plansStart,
            size: AppButtonSize.large,
            onPressed: () => startWorkout(context, plan.id),
          ),
      ],
    );
  }
}

class _Unfinished extends StatelessWidget {
  const _Unfinished(
    this.view, {
    required this.now,
    required this.onContinue,
    required this.onFinish,
  });

  final WorkoutView view;
  final Moment now;
  final VoidCallback onContinue;
  final VoidCallback onFinish;

  /// "at 17:40", or "on Sunday at 17:40": by the clock of the place where the
  /// set was done.
  String _lastSet(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final last = [
      for (final it in view.exercises)
        for (final set in it.sets) set.set.logged,
    ].reduce((a, b) => b.utc.isAfter(a.utc) ? b : a);
    final time = Formats.time(
      context,
      last.utc.add(Duration(minutes: last.offsetMinutes)),
    );
    return last.day == now.day
        ? texts.homeAt(time)
        : texts.homeAtOnDay(
            dayWords(context, last.day, now: now, on: true),
            time,
          );
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return _Card(
      above: texts.homeNotFinished,
      name: view.workout.planName ?? texts.tabsTrain,
      below: view.setsDone == 0
          ? texts.workoutSetsDone(0, view.setsPlanned)
          : texts.homeSetsDone(
              view.setsDone,
              view.setsPlanned,
              _lastSet(context),
            ),
      buttons: [
        AppButton.primary(
          texts.homeContinue,
          size: AppButtonSize.large,
          onPressed: onContinue,
        ),
        AppButton.secondary(texts.homeFinishHere, onPressed: onFinish),
      ],
    );
  }
}

/// The current folder is empty, or every plan is in the archive or the bin.
class _NoPlan extends StatelessWidget {
  const _NoPlan(this.library);

  final PlanLibrary library;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final folder = library.current;
    return AppBox(
      gap: AppSizes.gap,
      children: [
        FitText(switch (folder) {
          null => texts.homeNoPlan,
          Folder(:final id, :final name) when library.archivedFrom(id) > 0 =>
            texts.homeFolderArchived(name),
          Folder(:final name) => texts.homeFolderEmpty(name),
        }, style: context.text.boxTitle),
        AppButton.primary(
          folder == null ? texts.plansNewPlan : texts.plansAddPlan,
          onPressed: () =>
              AppRoute.newPlan.open<void>(context, argument: folder?.id),
        ),
      ],
    );
  }
}
