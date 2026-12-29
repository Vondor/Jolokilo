// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../app/theme.dart';
import '../../data/exercises/exercise_library.dart';
import '../../domain/exercises/exercise_search.dart';
import '../../domain/exercises/known_exercise.dart';
import '../../domain/exercises/muscle_choice.dart';
import '../../domain/model/choices.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../pictures/body_key.dart';
import '../../pictures/body_picture.dart';
import '../../pictures/muscle.dart';
import '../../pictures/trained_marks.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_choices.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_text_field.dart';
import 'exercise_texts.dart';
import 'message_page.dart';

/// Given to the page to make a new exercise, with what the user has typed into
/// the search.
final class NewOwnExercise {
  const NewOwnExercise({this.name = ''});

  final String name;
}

/// Picture 1.10. Needs a [NewOwnExercise], or the id of an own exercise to
/// change it. Answers with the id once it is saved, or [movedToBin].
class OwnExercisePage extends StatefulWidget {
  const OwnExercisePage({super.key});

  /// No id looks like this.
  static const movedToBin = 'moved to the bin';

  @override
  State<OwnExercisePage> createState() => _OwnExercisePageState();
}

enum _State { loading, failed, gone, ready }

class _OwnExercisePageState extends State<OwnExercisePage> {
  final _name = TextEditingController();
  final _nameFocus = FocusNode();
  static const _maxLetters = 60;
  final _musclesKey = GlobalKey();

  /// Null for a new exercise.
  String? _id;
  var _state = _State.loading;

  /// For the hint that a name exists.
  List<KnownExercise> _others = const [];
  Map<TrainedMuscle, MuscleRole> _muscles = {};
  var _kind = ExerciseKind.weightAndReps;
  bool _kindIsFixed = false;

  /// What was there before the user did anything.
  var _before = (
    name: '',
    muscles: const <TrainedMuscle, MuscleRole>{},
    kind: ExerciseKind.weightAndReps,
  );

  bool _nameMissing = false;
  bool _muscleMissing = false;
  bool _saving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_state != _State.loading) return;
    switch (ModalRoute.settingsOf(context)?.arguments) {
      case final String id:
        _id = id;
      case NewOwnExercise(:final name):
        // The search has no limit, and a formatter only sees what is typed.
        _name.text = name.characters.take(_maxLetters).string.trim();
    }
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final services = context.services;
    final id = _id;
    try {
      final all = await services.database.knownExercises(
        await services.exerciseList,
      );
      final fixed = id != null && await services.database.isInUse(id);
      if (!mounted) return;
      final old = all.where((it) => it.id == id && it.isOwn).firstOrNull;
      setState(() {
        _others = [
          for (final it in all)
            if (it.id != id) it,
        ];
        if (old != null) {
          _name.text = old.nameIn('');
          _muscles = Map.of(old.muscles);
          _kind = old.kind;
          _kindIsFixed = fixed;
        }
        _before = (name: _name.text, muscles: Map.of(_muscles), kind: _kind);
        _state = id != null && old == null ? _State.gone : _State.ready;
      });
    } catch (error, trace) {
      _report(error, trace);
      if (mounted) setState(() => _state = _State.failed);
    }
  }

  static void _report(Object error, StackTrace trace) =>
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: trace),
      );

  void _tap(Muscle muscle) => setState(() {
    final trained = trainedMuscleOf(muscle);
    final role = roleAfterTap(_muscles[trained]);
    if (role == null) {
      _muscles.remove(trained);
    } else {
      _muscles[trained] = role;
    }
    if (_hasMain) _muscleMissing = false;
  });

  bool get _hasMain => _muscles.containsValue(MuscleRole.main);

  bool get _isChanged =>
      _state == _State.ready &&
      (_name.text.trim() != _before.name.trim() ||
          !mapEquals(_muscles, _before.muscles) ||
          _kind != _before.kind);

  Future<void> _leave() async {
    final texts = AppLocalizations.of(context);
    final isSure = await askFirst(
      context,
      title: texts.exercisesLeaveTitle,
      text: texts.exercisesLeaveText,
      yes: texts.exercisesLeaveYes,
      no: texts.exercisesLeaveNo,
      danger: true,
    );
    if (isSure && mounted) Navigator.pop(context);
  }

  Future<void> _save() async {
    final texts = AppLocalizations.of(context);
    final name = _name.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    setState(() {
      _nameMissing = name.isEmpty;
      _muscleMissing = !_hasMain;
    });
    if (_nameMissing) return _nameFocus.requestFocus();
    if (_muscleMissing) {
      return Scrollable.ensureVisible(_musclesKey.currentContext!);
    }

    setState(() => _saving = true);
    try {
      final double = _others
          .expand((it) => {it.nameIn(texts.localeName), ...it.names.values})
          .where((other) => isSameName(other, name))
          .firstOrNull;
      if (double != null &&
          !await askFirst(
            context,
            title: texts.exercisesSameName(double),
            text: texts.exercisesSameNameText,
            yes: texts.exercisesSaveAnyway,
            no: texts.exercisesChangeName,
          )) {
        _nameFocus.requestFocus();
        return;
      }
      if (!mounted) return;
      final database = context.services.database;
      var id = _id;
      if (id == null) {
        id = await database.addOwnExercise(
          name: name,
          kind: _kind,
          muscles: _muscles,
        );
      } else {
        await database.changeOwnExercise(
          id,
          name: name,
          kind: _kind,
          muscles: _muscles,
        );
      }
      if (mounted) Navigator.pop(context, id);
    } catch (error, trace) {
      _report(error, trace);
      if (mounted) showNotice(context, texts.exercisesNotSaved);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _moveToBin() async {
    if (_saving) return;
    final app = Navigator.of(context).context;
    final texts = AppLocalizations.of(context);
    final services = context.services;
    final id = _id!;
    setState(() => _saving = true);
    try {
      await services.database.binOwnExercise(id, now: services.now().utc);
      if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
        Navigator.pop(context, OwnExercisePage.movedToBin);
      }
      if (!app.mounted) return;
      showNotice(
        app,
        texts.plansInBin(_before.name),
        onUndo: () => unawaited(
          services.database.restoreOwnExercise(id).onError<Object>((
            error,
            trace,
          ) {
            _report(error, trace);
            if (app.mounted) showNotice(app, texts.exercisesNotSaved);
          }),
        ),
      );
    } catch (error, trace) {
      _report(error, trace);
      if (app.mounted) showNotice(app, texts.exercisesNotSaved);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => switch (_state) {
    _State.failed => const ExerciseMessagePage.cantLoad(),
    _State.gone => const ExerciseMessagePage.gone(),
    _State.loading || _State.ready => ListenableBuilder(
      listenable: _name,
      builder: (context, page) => PopScope<Object?>(
        // The page closes by itself once it is stored.
        canPop: !_isChanged && !_saving,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && !_saving) unawaited(_leave());
        },
        child: page!,
      ),
      child: _page(context),
    ),
  };

  Widget _page(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return AppPage(
      title: texts.exercisesOwnPageTitle,
      gap: 11,
      footer: [
        AppButton.primary(
          texts.exercisesSave,
          onPressed: _state == _State.ready && !_saving ? _save : null,
        ),
      ],
      children: [
        AppTextField(
          label: texts.exercisesName,
          controller: _name,
          focusNode: _nameFocus,
          maxLength: _maxLetters,
          textInputAction: TextInputAction.done,
          error: _nameMissing ? texts.exercisesNameMissing : null,
          onChanged: (_) {
            if (_nameMissing) setState(() => _nameMissing = false);
          },
        ),
        Text(
          texts.exercisesTapMuscles,
          key: _musclesKey,
          style: context.text.label,
        ),
        if (_muscleMissing)
          Semantics(
            liveRegion: true,
            child: Text(
              texts.exercisesMuscleMissing,
              style: context.text.sub.copyWith(color: context.colors.warning),
            ),
          ),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 250),
            child: BodyPicture(marks: marksOf(_muscles), onMuscleTap: _tap),
          ),
        ),
        const BodyKey(marks: MuscleMark.usedKey),
        Text(
          texts.exercisesTapHint,
          style: context.text.sub,
          textAlign: TextAlign.center,
        ),
        Text(texts.exercisesYouEnter, style: context.text.label),
        AppChips(
          children: [
            for (final kind in ExerciseKind.values)
              if (!_kindIsFixed || kind == _kind)
                AppChip(
                  texts.exerciseKind(kind),
                  chosen: kind == _kind,
                  onTap: _kindIsFixed
                      ? null
                      : () => setState(() => _kind = kind),
                ),
          ],
        ),
        if (_kindIsFixed)
          Text(texts.exercisesKindFixed, style: context.text.sub),
        if (_id != null && _state == _State.ready) ...[
          const SizedBox(height: 16),
          AppButton.secondary(
            texts.plansToBin,
            icon: AppIcons.bin,
            danger: true,
            onPressed: _saving ? null : _moveToBin,
          ),
          Text(
            texts.exercisesBinNote,
            textAlign: TextAlign.center,
            style: context.text.sub,
          ),
        ],
      ],
    );
  }
}
