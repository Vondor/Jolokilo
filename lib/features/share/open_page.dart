// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/exercises/exercise_list.dart';
import '../../data/share/share_file.dart';
import '../../data/share/share_store.dart';
import '../../domain/share/shared_plans.dart';
import '../../l10n/formats.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import '../../widgets/fit_text.dart';
import '../plans/goal_texts.dart';
import '../plans/list/plan_actions.dart';
import 'share_texts.dart';

/// Shows what the file at [address] brings, or why it is not taken. Nothing is
/// stored before "Add to my plans". Without a picture; the look is that of a
/// plan.
class OpenPage extends StatefulWidget {
  const OpenPage(this.address, {super.key});

  final String address;

  @override
  State<OpenPage> createState() => _OpenPageState();
}

/// What the page knows: null while it reads.
sealed class _Found {}

final class _Refused extends _Found {
  _Refused(this.problem);

  /// Null if the file could not be read at all.
  final ShareProblem? problem;
}

final class _Plans extends _Found {
  _Plans(this.plans, this.list, this.name, this.newExercises);

  final SharedPlans plans;
  final ExerciseList list;

  /// The one it will get.
  final String name;
  final Set<OwnShared> newExercises;
}

class _OpenPageState extends State<OpenPage> {
  late final AppServices _services = context.services;
  late final _store = ShareStore(_services.database, now: _services.now);
  late final StreamSubscription<void> _changes;
  _Found? _found;
  var _asked = 0;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    // Another plan may get the same name meanwhile.
    _changes = _services.database.changes.listen((_) {
      if (_found case _Plans(:final plans) when !_busy) {
        unawaited(_look(plans).catchError(reportToConsole));
      }
    });
    unawaited(_read());
  }

  @override
  void dispose() {
    unawaited(_changes.cancel());
    super.dispose();
  }

  Future<void> _read() async {
    ShareProblem? problem;
    try {
      final content = await _services.sharedFiles.read(
        widget.address,
        most: ShareLimits.bytes,
      );
      if (content != null) {
        return await _look(readShared(content, kinds: await _store.kinds()));
      }
    } on ShareException catch (error, trace) {
      reportToConsole(error, trace);
      problem = error.problem;
    } catch (error, trace) {
      reportToConsole(error, trace);
    }
    if (mounted) setState(() => _found = _Refused(problem));
  }

  Future<void> _look(SharedPlans plans) async {
    final number = ++_asked;
    final (:name, :newExercises) = await _store.look(plans);
    final list = await _services.exerciseList;
    if (!mounted || number != _asked) return;
    setState(() => _found = _Plans(plans, list, name, newExercises.toSet()));
  }

  /// A second tap must not store it twice. What was open before, for example a
  /// workout, is there again afterwards.
  Future<void> _add(SharedPlans plans) async {
    if (_busy) return;
    setState(() => _busy = true);
    final texts = AppLocalizations.of(context);
    final isDone = await changePlansWithUndo(context, (_) async {
      final (:undo, :name, :current) = await _store.add(plans);
      return (
        current ? texts.plansNowTraining(name) : texts.shareAdded(name),
        undo,
      );
    });
    if (!mounted) return;
    if (isDone && isStillOpen(context)) return Navigator.pop(context);
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return switch (_found) {
      null => AppPage(
        title: texts.shareOpenTitle,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(texts.shareReading, style: context.text.lead),
          ),
        ],
      ),
      _Refused(:final problem) => AppPage(
        title: texts.shareOpenTitle,
        footer: [
          AppButton.primary(
            texts.commonDone,
            onPressed: () => Navigator.maybePop(context),
          ),
        ],
        children: [
          Semantics(
            container: true,
            liveRegion: true,
            child: AppBox(
              children: [
                Text(
                  texts.shareRefused,
                  style: context.text.sectionTitle.copyWith(
                    color: context.colors.warning,
                  ),
                ),
                FitText(texts.whyNotTaken(problem), style: context.text.body),
              ],
            ),
          ),
        ],
      ),
      final _Plans found => _page(context, found),
    };
  }

  Widget _page(BuildContext context, _Plans found) {
    final texts = AppLocalizations.of(context);
    final plans = found.plans;
    final name = plans.folder ?? plans.plans.single.name;
    // One line after the other: a file can have a thousand exercises.
    final lines = <Widget Function(BuildContext context)>[
      for (final plan in plans.plans) ...[
        if (plans.folder != null) (context) => _planLine(context, plan),
        for (final (index, it) in plan.exercises.indexed)
          (context) => _exerciseLine(
            context,
            found,
            it,
            last: index == plan.exercises.length - 1,
          ),
      ],
    ];
    return AppPage.list(
      title: texts.shareOpenTitle,
      footer: [
        AppButton.primary(
          texts.shareAdd,
          onPressed: _busy ? null : () => _add(plans),
        ),
      ],
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSizes.page,
            6,
            AppSizes.page,
            8,
          ),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.gap,
              children: [
                Semantics(
                  header: true,
                  child: FitText(
                    name,
                    style: context.text.tabTitle.copyWith(height: 1.15),
                  ),
                ),
                Text(texts.shareOnlyAdds, style: context.text.lead),
                if (found.name != name)
                  FitText(
                    texts.shareTaken(name, found.name),
                    style: context.text.body,
                  ),
                Text(
                  plans.hasWeights
                      ? texts.shareWithWeights
                      : texts.shareWithoutWeights,
                  style: context.text.body,
                ),
                if (found.newExercises.length case final count when count > 0)
                  Text(texts.shareNew(count), style: context.text.body),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSizes.page,
            0,
            AppSizes.page,
            16,
          ),
          sliver: SliverList.builder(
            itemCount: lines.length,
            itemBuilder: (context, index) => lines[index](context),
          ),
        ),
      ],
    );
  }

  Widget _planLine(BuildContext context, SharedPlan plan) {
    final texts = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Semantics(
            header: true,
            child: FitText(plan.name, style: context.text.boxTitle),
          ),
          Text(texts.sharedPlanContent(plan), style: context.text.sub),
        ],
      ),
    );
  }

  Widget _exerciseLine(
    BuildContext context,
    _Plans found,
    SharedExercise it, {
    required bool last,
  }) {
    final texts = AppLocalizations.of(context);
    final exercise = it.exercise;
    final isNew = found.newExercises.contains(exercise);
    return AppRow(
      title: switch (exercise) {
        OwnShared(:final name) => name,
        ListedShared(:final key) =>
          found.list.byKey[key]?.nameIn(texts.localeName) ?? key,
      },
      sub: texts.goals(it.goals),
      subSpoken: texts.goalsSpoken(it.goals),
      value: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          if (isNew) AppTag(texts.shareNewTag, strong: true),
          AppTag(texts.plansRestTag(Formats.of(context).clock(it.restSeconds))),
        ],
      ),
      last: last,
    );
  }
}
