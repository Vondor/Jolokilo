// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/bin/bin_store.dart';
import '../../domain/bin/bin_content.dart';
import '../../domain/body/body_measure.dart';
import '../../domain/cardio/cardio_activity.dart';
import '../../domain/model/moment.dart';
import '../../domain/model/records.dart';
import '../../l10n/formats.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import '../../widgets/tap_guard.dart';
import '../body/body_texts.dart';
import '../history/history_texts.dart';
import '../plans/list/plan_actions.dart';
import '../workout/parts/workout_texts.dart';

/// Picture 6.6: what was deleted, the newest first.
class BinPage extends StatelessWidget {
  const BinPage({super.key});

  @override
  Widget build(BuildContext context) => const _BinList();
}

/// The whole bin, or the removed sets of one workout.
class _BinList extends StatefulWidget {
  const _BinList({this.setsOf});

  /// The id of the workout.
  final String? setsOf;

  @override
  State<_BinList> createState() => _BinListState();
}

class _BinListState extends State<_BinList> {
  var _busy = false;

  BinStore get _store =>
      BinStore(context.services.database, now: context.services.now);

  /// One thing at a time. If it can't be stored the user is told.
  Future<void> _once(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    final app = Navigator.of(context).context;
    try {
      await action();
    } catch (error, trace) {
      reportToConsole(error, trace);
      if (app.mounted) _sayFailed(app);
    } finally {
      _busy = false;
    }
  }

  static void _sayFailed(BuildContext app) =>
      showNotice(app, AppLocalizations.of(app).plansNotSaved);

  Future<void> _bringBack(BinThing thing, {required bool isLast}) => _once(
    () async {
      final app = Navigator.of(context).context;
      final texts = AppLocalizations.of(context);
      final (what, _) = _wordsOf(context, thing);
      // The next row moves to where the finger is.
      final taps = TapGuard.of(context);
      final back = await _store.bringBack(thing);
      taps?.changed();
      if (back == null || !app.mounted) return;
      showNotice(
        app,
        switch (thing) {
          // Back in the archive, whatever its folder.
          BinPlan(plan: Plan(archived: null, :final name, folderId: _?)) =>
            back.folder == null
                ? texts.binBackAlone(what)
                : texts.plansBackIn(name, back.folder!.name),
          _ => texts.binBack(what),
        },
        onUndo: () => unawaited(
          back.undo().onError<Object>((error, trace) {
            reportToConsole(error, trace);
            if (app.mounted) _sayFailed(app);
          }),
        ),
      );
      if (isLast && widget.setsOf != null && mounted && isStillOpen(context)) {
        Navigator.pop(context);
      }
    },
  );

  Future<void> _empty(BinContent content) => _once(() async {
    final texts = AppLocalizations.of(context);
    final store = _store;
    final isSure = await askFirst(
      context,
      title: texts.binEmptyTitle,
      text: texts.binEmptyText(content.canGo),
      yes: texts.binEmptyYes,
      danger: true,
    );
    if (!isSure || !mounted) return;
    // Its "Undo" could no longer do what it says.
    removeNotice(context);
    await store.empty(content);
  });

  @override
  Widget build(BuildContext context) => Stored(
    read: (services) => BinStore(services.database, now: services.now).read(),
    onError: (context) {
      final texts = AppLocalizations.of(context);
      return AppPage(
        title: texts.binTitle,
        children: [Text(texts.binNotRead, style: context.text.bodyMuted)],
      );
    },
    builder: widget.setsOf == null ? _everything : _sets,
  );

  Widget _everything(BuildContext context, BinContent? content) {
    final texts = AppLocalizations.of(context);
    if (content == null || content.things.isEmpty) {
      return AppPage(
        title: texts.binTitle,
        children: [
          if (content != null) Text(texts.binEmpty, style: context.text.lead),
        ],
      );
    }
    final lines = content.lines;
    return _page(
      title: texts.binTitle,
      note: texts.binNote,
      count: lines.length,
      row: (index) => switch (lines[index]) {
        [final one] => _row(one),
        final several => _several([...several.cast<BinSet>()]),
      },
      footer: [
        if (content.canGo > 0)
          AppButton.secondary(
            texts.binEmptyNow,
            danger: true,
            onPressed: () => unawaited(_empty(content)),
          ),
      ],
    );
  }

  Widget _sets(BuildContext context, BinContent? content) {
    final texts = AppLocalizations.of(context);
    final sets = [
      for (final it in content?.things ?? const <BinThing>[])
        if (it is BinSet && it.workout.id == widget.setsOf) it,
    ];
    if (sets.isEmpty) {
      return AppPage(title: texts.binSetsTitle, children: const []);
    }
    final workout = sets.first.workout;
    return _page(
      title: texts.binSetsTitle,
      sub: texts.binDated(
        workout.planName ?? texts.tabsTrain,
        _date(context, workout.started),
      ),
      count: sets.length,
      row: (index) => _row(sets[index], isLast: sets.length == 1),
    );
  }

  Widget _page({
    required String title,
    required int count,
    required Widget Function(int index) row,
    String? sub,
    String? note,
    List<Widget> footer = const [],
  }) => AppPage.list(
    title: title,
    sub: sub,
    footer: footer,
    slivers: [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(AppSizes.page, 6, AppSizes.page, 16),
        sliver: SliverList.separated(
          // With the note on top and the room for the message below.
          itemCount: count + 2,
          separatorBuilder: (_, _) => const SizedBox(height: AppSizes.gap),
          itemBuilder: (context, index) => switch (index) {
            0 =>
              note == null
                  ? const SizedBox.shrink()
                  : Text(note, style: context.text.bodyMuted),
            _ when index == count + 1 => const NoticeRoom(),
            _ => row(index - 1),
          },
        ),
      ),
    ],
  );

  Widget _row(BinThing thing, {bool isLast = false}) {
    final texts = AppLocalizations.of(context);
    final (title, ownSub) = _wordsOf(context, thing);
    // On the page of one workout its day is on top.
    final sub = widget.setsOf == null ? ownSub : texts.binGone(thing.daysLeft);
    void bringBack() => unawaited(_bringBack(thing, isLast: isLast));
    return AppRow(
      key: ValueKey(thing.key),
      title: title,
      sub: sub,
      height: 74,
      value: Semantics(
        label: texts.binBringBackSpoken(title),
        button: true,
        excludeSemantics: true,
        onTap: bringBack,
        child: AppButton.quiet(
          texts.plansBringBack,
          accent: true,
          wide: false,
          onPressed: bringBack,
        ),
      ),
    );
  }

  /// Several sets removed from one workout are one line, which opens them.
  Widget _several(List<BinSet> sets) {
    final texts = AppLocalizations.of(context);
    final workout = sets.first.workout;
    final days = [for (final it in sets) it.daysLeft]..sort();
    final gone = days.first == days.last
        ? texts.binGone(days.first)
        : texts.binGoneBetween(days.first, days.last);
    return AppRow(
      key: ValueKey('sets of ${workout.id}'),
      title: texts.binSets(sets.length, _date(context, workout.started)),
      sub: texts.binNamed(workout.planName ?? texts.tabsTrain, gone),
      height: 74,
      onTap: () =>
          unawaited(openPlanPage<void>(context, _BinList(setsOf: workout.id))),
    );
  }

  static String _date(BuildContext context, Moment moment) =>
      dayOf(context, moment, now: context.services.now());

  /// What it is, and the small line with its days.
  static (String, String) _wordsOf(BuildContext context, BinThing thing) {
    final texts = AppLocalizations.of(context);
    final gone = texts.binGone(thing.daysLeft);
    return switch (thing) {
      BinFolder(:final folder, :final plans) => (
        texts.binFolder(folder.name),
        plans.isEmpty ? gone : texts.binWithPlans(plans.length, gone),
      ),
      BinPlan(:final plan) => (texts.binPlan(plan.name), gone),
      BinExercise(:final exercise, :final stillIn) => (
        texts.binExercise(exercise.ownName!),
        stillIn.isEmpty
            ? gone
            : texts.binStays(
                [for (final name in stillIn) texts.binQuoted(name)].join(', '),
              ),
      ),
      BinWorkout(:final workout) => (
        texts.binWorkout(_date(context, workout.started)),
        switch (workout.planName) {
          final name? => texts.binNamed(name, gone),
          null => gone,
        },
      ),
      BinSet(:final set, :final exercise, :final workout) => (
        texts.binSet(exercise.exerciseName, texts.effortUnbroken(set.done)),
        texts.binSetFrom(_date(context, workout.started), gone),
      ),
      BinCardio(:final entry) => (
        texts.binDated(
          texts.cardioName(CardioActivity.of(entry.activity)),
          _date(context, entry.when),
        ),
        gone,
      ),
      BinMeasurement(:final entry, :final measure) => (
        texts.binDated(switch (measure) {
          BodyMeasure.weight => texts.bodyWeightNamed(
            texts.bodyWeightOf(entry.value, Formats.of(context)),
          ),
        }, _date(context, entry.when)),
        gone,
      ),
    };
  }
}
