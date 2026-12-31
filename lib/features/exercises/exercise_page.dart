// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/services.dart';
import '../../app/theme.dart';
import '../../data/exercises/exercise_library.dart';
import '../../domain/exercises/exercise_warning.dart';
import '../../domain/exercises/known_exercise.dart';
import '../../domain/exercises/results.dart';
import '../../domain/model/choices.dart';
import '../../l10n/formats.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../pictures/body_key.dart';
import '../../pictures/body_picture.dart';
import '../../pictures/exercise_picture.dart';
import '../../pictures/muscle.dart';
import '../../pictures/trained_marks.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import '../../widgets/fit_text.dart';
import 'exercise_texts.dart';
import 'message_page.dart';
import 'own_exercise_page.dart';

/// Given to the page instead of the id while the user is choosing exercises.
/// The page then answers true to take the exercise and false to leave it out.
final class ExerciseToPick {
  const ExerciseToPick(this.id, {required this.isPicked});

  final String id;
  final bool isPicked;
}

/// Picture 2.6. Needs the id of the exercise, or an [ExerciseToPick].
class ExercisePage extends StatefulWidget {
  const ExercisePage({super.key});

  @override
  State<ExercisePage> createState() => _ExercisePageState();
}

enum _State { loading, failed, gone, ready }

class _ExercisePageState extends State<ExercisePage> {
  late final StreamSubscription<void> _changes;
  late String _id;
  ExerciseToPick? _toPick;

  var _state = _State.loading;
  KnownExercise? _exercise;

  /// The names of the basic movement it is a kind of.
  KnownExercise? _basic;
  ResultsSoFar? _results;

  @override
  void initState() {
    super.initState();
    _changes = context.services.database.changes.listen((_) => _load());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_state != _State.loading) return;
    final argument = AppRoute.argumentOf<Object>(context);
    if (argument is ExerciseToPick) _toPick = argument;
    _id = _toPick?.id ?? argument as String;
    _load();
  }

  @override
  void dispose() {
    _changes.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final services = context.services;
    final database = services.database;
    try {
      final list = await services.exerciseList;
      final exercise = await database.knownExercise(_id, list);
      final basicId = exercise?.variationOf;
      final basic = basicId == null
          ? null
          : await database.knownExercise(basicId, list);
      final results = resultsSoFar(await database.doneSets(_id));
      if (!mounted) return;
      setState(() {
        _exercise = exercise;
        _basic = basic;
        _results = results;
        _state = exercise == null ? _State.gone : _State.ready;
      });
    } catch (error, trace) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: trace),
      );
      if (mounted) setState(() => _state = _State.failed);
    }
  }

  Future<void> _change(KnownExercise exercise) async {
    final answer = await AppRoute.ownExercise.open<String>(
      context,
      argument: exercise.id,
    );
    // There is nothing to explain or to take any more.
    if (answer == OwnExercisePage.movedToBin && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => switch (_state) {
    _State.loading => const AppPage(title: '', children: []),
    _State.failed => const ExerciseMessagePage.cantLoad(),
    _State.gone => const ExerciseMessagePage.gone(),
    _State.ready => _page(context, _exercise!),
  };

  Widget _page(BuildContext context, KnownExercise exercise) {
    final texts = AppLocalizations.of(context);
    final toPick = _toPick;
    final marks = marksOf(exercise.muscles);
    final notOnPicture = exercise.muscles.keys.where((it) => !it.isCounted);
    final name = exercise.nameIn(texts.localeName);
    final (sureTitle, sureText) = _howSure(texts, exercise);
    return AppPage(
      title: name,
      gap: 10,
      footer: [
        if (toPick != null && toPick.isPicked)
          AppButton.secondary(
            texts.exercisesLeaveOut,
            onPressed: () => Navigator.pop(context, false),
          )
        else if (toPick != null)
          AppButton.primary(
            texts.exercisesTake,
            onPressed: () => Navigator.pop(context, true),
          ),
        if (exercise.isOwn)
          AppButton.secondary(
            texts.exercisesChange,
            onPressed: () => _change(exercise),
          ),
      ],
      children: [
        // Before the pictures, so that nobody has to scroll to it.
        if (ExerciseWarning.of(exercise.id) case final warning?)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              AppIcon(AppIcons.info, color: context.colors.muted),
              Expanded(
                child: FitText(
                  texts.exerciseWarning(warning),
                  style: context.text.body,
                ),
              ),
            ],
          ),
        // Only the exercise's own drawing: that of a similar one would show a
        // wrong grip or machine.
        if (ExercisePicture.hasMovement(exercise.id))
          ExercisePicture(exercise: exercise.id, name: name, muscles: marks),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 250),
            child: BodyPicture(marks: marks),
          ),
        ),
        const BodyKey(marks: MuscleMark.usedKey),
        if (notOnPicture.isNotEmpty)
          Text(
            texts.exercisesNotOnPicture(texts.muscleList(notOnPicture)),
            style: context.text.sub,
            textAlign: TextAlign.center,
          ),
        AppBox(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          children: [
            Text(sureTitle, style: context.text.sectionTitle),
            Text(sureText, style: context.text.bodyMuted),
          ],
        ),
        if (_results case final results?) _soFar(context, results),
      ],
    );
  }

  (String, String) _howSure(AppLocalizations texts, KnownExercise exercise) {
    final main = exercise.musclesWith(MuscleRole.main);
    return switch (exercise.checkState) {
      null => (texts.exercisesOwnTitle, texts.exercisesOwnText),
      CheckState.checked => (
        texts.exercisesSureLikely,
        texts.exercisesSureLikelyText(main.length, texts.musclesAnd(main)),
      ),
      CheckState.guess when _basic != null => (
        texts.exercisesSureGuess,
        texts.exercisesSureGuessText(_basic!.nameIn(texts.localeName)),
      ),
      CheckState.guess || CheckState.notChecked => (
        texts.exercisesSureNotChecked,
        texts.exercisesSureNotCheckedText,
      ),
    };
  }

  /// Leads to the chart.
  Widget _soFar(BuildContext context, ResultsSoFar results) {
    final texts = AppLocalizations.of(context);
    final formats = Formats.of(context);
    final day = DateTime.parse(results.latestStarted.day);
    return AppRow(
      title: texts.exercisesSoFar,
      sub: [
        texts.exercisesBest(texts.effort(results.best)),
        texts.exercisesLatest(
          day.year == DateTime.parse(context.services.now().day).year
              ? formats.day(day)
              : formats.dayAndYear(day),
          texts.effort(results.latest),
        ),
      ].join('\n'),
      last: true,
      onTap: () => unawaited(
        AppRoute.exerciseProgress.open<void>(context, argument: _id),
      ),
    );
  }
}
