// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/services.dart';
import '../../app/theme.dart';
import '../../data/exercises/exercise_library.dart';
import '../../domain/exercises/exercise_search.dart';
import '../../domain/exercises/known_exercise.dart';
import '../../domain/exercises/muscle_choice.dart';
import '../../domain/model/choices.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_choices.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import '../../widgets/app_text_field.dart';
import 'exercise_page.dart';
import 'exercise_texts.dart';
import 'message_page.dart';
import 'own_exercise_page.dart';

/// Lets the user choose exercises, for example for a plan, and gives them in
/// the order they were chosen; an empty list if there are none.
///
/// [onChoose] hears of every choice at once, so that the caller can store it
/// before Android ends the app; `chosen` is false when one is taken back.
/// With [muscle] the list starts with the exercises that mainly train it.
///
/// This and [pickExercise] are the only ways to open the page.
Future<List<KnownExercise>> pickExercises(
  BuildContext context, {
  String? title,
  TrainedMuscle? muscle,
  OnChoose? onChoose,
}) => _pick(
  context,
  _PickRequest(
    title: title,
    onlyOne: false,
    muscle: muscle,
    onChoose: onChoose,
  ),
);

typedef OnChoose = void Function(
  KnownExercise exercise, {
  required bool chosen,
});

/// Lets the user choose one exercise, for example another one during a
/// workout. Null if the user went back. With [muscle] the list starts with the
/// exercises that mainly train it. Those that [comesLast] says are at its end.
Future<KnownExercise?> pickExercise(
  BuildContext context, {
  String? title,
  TrainedMuscle? muscle,
  bool Function(KnownExercise exercise)? comesLast,
}) async => (await _pick(
  context,
  _PickRequest(
    title: title,
    onlyOne: true,
    muscle: muscle,
    comesLast: comesLast,
  ),
)).firstOrNull;

Future<List<KnownExercise>> _pick(
  BuildContext context,
  _PickRequest request,
) async =>
    await AppRoute.pickExercise.open<List<KnownExercise>>(
      context,
      argument: request,
    ) ??
    const [];

final class _PickRequest {
  const _PickRequest({
    required this.title,
    required this.onlyOne,
    this.muscle,
    this.comesLast,
    this.onChoose,
  });

  /// "Add exercise" if left out.
  final String? title;
  final bool onlyOne;
  final TrainedMuscle? muscle;
  final bool Function(KnownExercise exercise)? comesLast;
  final OnChoose? onChoose;
}

/// Picture 1.9. Open it with [pickExercises] or [pickExercise].
class PickExercisePage extends StatefulWidget {
  const PickExercisePage({super.key});

  @override
  State<PickExercisePage> createState() => _PickExercisePageState();
}

class _PickExercisePageState extends State<PickExercisePage> {
  final _typed = TextEditingController();
  late final StreamSubscription<void> _changes;
  late _PickRequest _request;
  String? _language;

  List<KnownExercise>? _exercises;
  ExerciseSearch? _search;
  bool _failed = false;

  BodyPartGroup? _group;

  /// Only this one muscle of [_group].
  TrainedMuscle? _muscle;

  List<KnownExercise> _shown = const [];

  /// Ids in the order they were chosen.
  final _picked = <String>[];

  /// Own ones that went to the bin while they were chosen. "Undo" brings them
  /// back, and the choice with them.
  final _pickedInBin = <String>[];

  @override
  void initState() {
    super.initState();
    _changes = context.services.database.changes.listen((_) => _load());
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final argument = ModalRoute.settingsOf(context)?.arguments;
    _request = argument is _PickRequest
        ? argument
        : const _PickRequest(title: null, onlyOne: false);
    final language = AppLocalizations.of(context).localeName;
    if (_language == null) {
      // Only when it opens: from then on the user chooses.
      _muscle = _request.muscle;
      _group = BodyPartGroup.values
          .where((it) => it.muscles.contains(_muscle))
          .firstOrNull;
    }
    if (language != _language) {
      _language = language;
      _prepareSearch();
    }
  }

  @override
  void dispose() {
    _changes.cancel();
    _typed.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final services = context.services;
    try {
      final exercises = await services.database.knownExercises(
        await services.exerciseList,
      );
      if (!mounted) return;
      final ids = {for (final it in exercises) it.id};
      final gone = _picked.where((it) => !ids.contains(it)).toList();
      final back = _pickedInBin.where(ids.contains).toList();
      for (final id in gone) {
        _choose(id, chosen: false);
      }
      setState(() {
        _exercises = exercises;
        _failed = false;
        _prepareSearch();
        _pickedInBin
          ..addAll(gone)
          ..removeWhere(ids.contains);
      });
      for (final id in back) {
        _choose(id, chosen: true);
      }
    } catch (error, trace) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: trace),
      );
      if (mounted) setState(() => _failed = true);
    }
  }

  void _prepareSearch() {
    final exercises = _exercises;
    if (exercises == null) return;
    _search = ExerciseSearch(exercises, language: _language!);
    _find();
  }

  void _find() {
    final muscles = _muscle != null
        ? {_muscle!}
        : _group?.muscles.toSet() ?? const <TrainedMuscle>{};
    _shown = [
      for (final it in _search?.find(_typed.text) ?? const <KnownExercise>[])
        if (muscles.isEmpty ||
            it.musclesWith(MuscleRole.main).any(muscles.contains))
          it,
    ];
    if (_request.comesLast case final comesLast?) {
      _shown = [
        ..._shown.where((it) => !comesLast(it)),
        ..._shown.where(comesLast),
      ];
    }
  }

  void _filter(BodyPartGroup? group, [TrainedMuscle? muscle]) => setState(() {
    _group = group;
    _muscle = muscle;
    _find();
  });

  Future<void> _open(KnownExercise exercise) async {
    final isPicked = _picked.contains(exercise.id);
    final answer = await AppRoute.exercise.open<bool>(
      context,
      argument: ExerciseToPick(exercise.id, isPicked: isPicked),
    );
    if (answer == null || !mounted) return;
    _choose(exercise.id, chosen: answer);
  }

  Future<void> _addOwn() async {
    final id = await AppRoute.ownExercise.open<String>(
      context,
      argument: NewOwnExercise(name: _typed.text.trim()),
    );
    if (id == null || !mounted) return;
    await _load();
    if (!mounted) return;
    // What was typed found nothing; the way back to the list is free again.
    _typed.clear();
    _filter(null);
    _choose(id, chosen: true);
  }

  void _choose(String id, {required bool chosen}) {
    setState(() {
      _picked.remove(id);
      if (chosen) _picked.add(id);
    });
    final exercise = _exercises!.where((it) => it.id == id).firstOrNull;
    if (exercise != null) _request.onChoose?.call(exercise, chosen: chosen);
    if (chosen && _request.onlyOne) _finish();
  }

  void _finish() {
    final byId = {for (final it in _exercises!) it.id: it};
    Navigator.pop(context, [for (final id in _picked) ?byId[id]]);
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return const ExerciseMessagePage.cantLoad();
    final texts = AppLocalizations.of(context);
    final buttons = [
      if (_picked.isNotEmpty)
        AppButton.primary(
          texts.exercisesDoneChoosing(_picked.length),
          onPressed: _finish,
        ),
      AppButton.secondary(texts.exercisesMissing, onPressed: _addOwn),
    ];
    // With large text the buttons at the bottom come after the whole list, and
    // that is hundreds of rows long.
    final largeText = MediaQuery.textScalerOf(context).scale(16) > 16 * 1.4;

    // Going back keeps what was chosen: nobody taps "Take" to lose it again.
    return PopScope<Object?>(
      canPop: _picked.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _finish();
      },
      child: AppPage.list(
        title: _request.title ?? texts.exercisesPickTitle,
        footer: largeText ? const [] : buttons,
        slivers: [
          SliverPadding(
            key: const ValueKey('search'),
            padding: const EdgeInsets.fromLTRB(
              AppSizes.page,
              6,
              AppSizes.page,
              4,
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSizes.gap,
                children: [
                  AppTextField.search(
                    label: texts.exercisesSearch,
                    hint: texts.exercisesSearchHint,
                    controller: _typed,
                    onChanged: (_) => setState(_find),
                  ),
                  _filters(texts),
                  if (largeText) ...buttons,
                  if (_shown.any((it) => !it.isOwn))
                    Text(texts.exercisesTagExplained, style: context.text.sub),
                ],
              ),
            ),
          ),
          SliverPadding(
            key: const ValueKey('list'),
            padding: const EdgeInsets.fromLTRB(
              AppSizes.page,
              0,
              AppSizes.page,
              16,
            ),
            sliver: _exercises != null && _shown.isEmpty
                ? SliverToBoxAdapter(child: _nothingFound(texts))
                : SliverList.builder(
                    itemCount: _shown.length,
                    itemBuilder: (context, index) => _row(texts, index),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _filters(AppLocalizations texts) {
    final group = _group;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        AppChips(
          children: [
            for (final it in BodyPartGroup.values)
              AppChip(
                texts.bodyPart(it),
                chosen: it == group,
                onTap: () => _filter(it == group ? null : it),
              ),
          ],
        ),
        if (group != null && group.muscles.length > 1) ...[
          const Divider(),
          AppChips(
            children: [
              for (final muscle in group.muscles)
                AppChip(
                  muscle == TrainedMuscle.abs
                      ? texts.exercisesOnlyAbs
                      : texts.trainedMuscle(muscle),
                  chosen: muscle == _muscle,
                  onTap: () =>
                      _filter(group, muscle == _muscle ? null : muscle),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _row(AppLocalizations texts, int index) {
    final exercise = _shown[index];
    final tag = texts.exerciseTag(exercise.checkState);
    return AppRow(
      title: exercise.nameIn(_language!),
      sub: texts.muscleList([
        ...exercise.musclesWith(MuscleRole.main),
        ...exercise.musclesWith(MuscleRole.helping),
      ]),
      value: tag == null ? null : AppTag(tag),
      trailing: _picked.contains(exercise.id)
          ? Semantics(
              label: texts.exercisesChosen,
              child: AppIcon(AppIcons.check, color: context.colors.accent),
            )
          : AppIcon(AppIcons.next, size: 20, color: context.colors.muted),
      last: index == _shown.length - 1,
      onTap: () => _open(exercise),
    );
  }

  Widget _nothingFound(AppLocalizations texts) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Text(texts.exercisesNothingFound, style: context.text.boxTitle),
          Text(texts.exercisesNothingFoundText, style: context.text.bodyMuted),
          if (_group != null)
            AppButton.quiet(
              texts.exercisesAllMuscles,
              accent: true,
              onPressed: () => _filter(null),
            ),
        ],
      ),
    ),
  );
}
