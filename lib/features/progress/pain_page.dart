// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/plans/plan_editor.dart';
import '../../data/progress/careful_store.dart';
import '../../domain/exercises/known_exercise.dart';
import '../../domain/model/choices.dart' show MuscleRole;
import '../../domain/progress/careful.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_choices.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import '../../widgets/fit_text.dart';
import '../exercises/message_page.dart';
import '../exercises/pick_exercise_page.dart';
import '../plans/list/plan_actions.dart';

extension CarefulStoreOfApp on AppServices {
  CarefulStore get careful => CarefulStore(database, now: now);
}

extension RegionTexts on AppLocalizations {
  /// "Lower back, Knee".
  String regionNames(List<BodyRegion> regions) => [
    for (final it in regions.isEmpty ? const [BodyRegion.other] : regions)
      painRegion(it.name),
  ].join(', ');
}

/// What the user wants after saying where it hurts.
sealed class _After {
  const _After();
}

final class _Swapped extends _After {
  const _Swapped();
}

/// Less weight at this place of a plan, or null if no plan has the exercise.
final class _LessWeight extends _After {
  const _LessWeight(this.place);
  final String? place;
}

/// Asks where it hurts in this exercise. [onAnswered] is called when the page
/// closes and the app is careful with the exercise. After "Keep it, with less
/// weight" the place in the plan opens: how much less only the user knows.
Future<void> openPain(
  BuildContext context,
  String exerciseId, {
  VoidCallback? onAnswered,
}) async {
  final app = Navigator.of(context).context;
  final services = context.services;
  final after = await AppRoute.pain.open<_After>(context, argument: exerciseId);
  if (!app.mounted) return;
  var isAnswered = after != null;
  if (!isAnswered) {
    try {
      isAnswered = (await services.careful.read(
        await services.exerciseList,
        exerciseId: exerciseId,
      )).hurts;
    } catch (error, trace) {
      reportToConsole(error, trace);
    }
  }
  if (isAnswered) onAnswered?.call();
  if (!app.mounted) return;
  switch (after) {
    case _LessWeight(:final place?):
      await AppRoute.planExercise.open<void>(app, argument: place);
    case _LessWeight():
      showNotice(app, AppLocalizations.of(app).painKeepNoPlan);
    case _Swapped() || null:
  }
}

/// Picture 4.6. Needs the id of the exercise, or null from the settings. What is
/// chosen counts at once. Plans change only after another yes.
class PainPage extends StatefulWidget {
  const PainPage({super.key});

  @override
  State<PainPage> createState() => _PainPageState();
}

class _PainPageState extends State<PainPage> {
  var _isBusy = false;

  @override
  Widget build(BuildContext context) {
    final id = AppRoute.argumentOf<String?>(context);
    return Stored(
      read: (services) async =>
          services.careful.read(await services.exerciseList, exerciseId: id),
      onError: (_) => const ExerciseMessagePage.cantLoad(),
      builder: _page,
    );
  }

  Widget _page(BuildContext context, CarefulView? view) {
    final texts = AppLocalizations.of(context);
    if (view == null) {
      return AppPage(title: texts.painTitle, children: const []);
    }
    final CarefulView(:regions, :exercise) = view;
    return AppPage(
      title: texts.painTitle,
      footer: [
        if (exercise != null && regions.isNotEmpty) ...[
          AppButton.primary(
            texts.painOthers,
            onPressed: () => _once(() => _swap(view, exercise)),
          ),
          AppButton.secondary(
            texts.painKeep,
            onPressed: () => _once(() => _keep(view, exercise)),
          ),
        ],
      ],
      children: [
        AppChips(
          children: [
            for (final it in BodyRegion.values)
              AppChip(
                texts.painRegion(it.name),
                chosen: regions.contains(it),
                onTap: () => _once(
                  () => _choose(it, exercise, isOn: !regions.contains(it)),
                ),
              ),
          ],
        ),
        if (regions.isNotEmpty)
          Semantics(
            liveRegion: true,
            container: true,
            child: AppBox(children: _careful(context, view)),
          ),
        Text(texts.painAdvice, style: context.text.body),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            AppIcon(AppIcons.info, color: context.colors.muted),
            Expanded(
              child: Text(texts.painDoctor, style: context.text.bodyMuted),
            ),
          ],
        ),
      ],
    );
  }

  static List<Widget> _careful(BuildContext context, CarefulView view) {
    final texts = AppLocalizations.of(context);
    final CarefulView(:regions, :exercises) = view;
    final isAll = regions.contains(BodyRegion.other);
    return [
      FitText(
        regions.length == 1
            ? texts.painCareful(regions.single.name)
            : texts.painCarefulMore(texts.regionNames(regions)),
        style: context.text.boxTitle,
      ),
      Text(
        isAll
            ? texts.painUntilAll
            : exercises.isEmpty
            ? texts.painUntilNone
            : texts.painUntil,
        style: context.text.body,
      ),
      if (!isAll && exercises.isNotEmpty)
        Text(
          [for (final it in exercises) it.nameIn(texts.localeName)].join(', '),
          style: context.text.rowTitle,
        ),
    ];
  }

  Future<void> _choose(
    BodyRegion region,
    KnownExercise? exercise, {
    required bool isOn,
  }) async {
    final services = context.services;
    await changePlans(context, (_) async {
      isOn
          ? await services.careful.careFor(region, exerciseId: exercise?.id)
          : await services.careful.fineAgain(
              region,
              await services.exerciseList,
            );
    });
  }

  /// Whoever goes on from here with this exercise has said that it hurts in it.
  Future<bool> _say(KnownExercise exercise) {
    final careful = context.services.careful;
    return changePlans(context, (_) => careful.hurts(exercise.id));
  }

  Future<void> _swap(CarefulView view, KnownExercise exercise) async {
    final services = context.services;
    final texts = AppLocalizations.of(context);
    if (!await _say(exercise) || !mounted) return;
    final other = await pickExercise(
      context,
      title: texts.painPickTitle,
      muscle: exercise.musclesWith(MuscleRole.main).firstOrNull,
      // Not left out: the app doesn't know what hurts, and what doesn't.
      comesLast: (it) =>
          it.id == exercise.id ||
          view.regions.any(
            (region) => region != BodyRegion.other && region.isUsedBy(it),
          ),
    );
    if (other == null || other.id == exercise.id || !mounted) return;
    String name(KnownExercise it) => it.nameIn(texts.localeName);
    if (view.places.isEmpty) {
      showNotice(context, texts.painSwapNoPlan(name(exercise)));
      return;
    }
    final isYes = await askFirst(
      context,
      title: texts.painSwapTitle,
      text: texts.painSwapText(
        name(other),
        name(exercise),
        {for (final it in view.places) it.planName}.join(', '),
      ),
      yes: texts.painSwap,
    );
    if (!isYes || !mounted) return;
    final app = Navigator.of(context).context;
    var isSwapped = false;
    await changePlans(context, (_) async {
      final undo = await PlanEditor(
        services.database,
        now: services.now,
      ).swapExercise([for (final it in view.places) it.id], other.id);
      isSwapped = undo != null;
      if (!app.mounted) return;
      if (undo == null) {
        showNotice(app, texts.tryPlanChanged);
      } else {
        showNotice(
          app,
          texts.painSwapped(name(other)),
          onUndo: () => changePlans(app, (_) => undo()),
        );
      }
    });
    if (isSwapped && mounted && isStillOpen(context)) {
      Navigator.pop<_After>(context, const _Swapped());
    }
  }

  Future<void> _keep(CarefulView view, KnownExercise exercise) async {
    final texts = AppLocalizations.of(context);
    if (!await _say(exercise) || !mounted) return;
    var place = view.places.firstOrNull?.id;
    if (view.places.length > 1) {
      place = await showAppSheet<String>(
        context,
        title: texts.painWhichPlan,
        children: (context) => [
          for (final it in view.places)
            AppRow(
              title: it.planName,
              last: it == view.places.last,
              onTap: () => Navigator.pop(context, it.id),
            ),
          AppButton.quiet(
            texts.commonCancel,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      );
      if (place == null || !mounted) return;
    }
    if (isStillOpen(context)) {
      Navigator.pop<_After>(context, _LessWeight(place));
    }
  }

  Future<void> _once(Future<void> Function() action) async {
    if (_isBusy) return;
    _isBusy = true;
    try {
      await action();
    } finally {
      _isBusy = false;
    }
  }
}
