// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/workouts/workout_service.dart';
import '../../domain/workout/workout_view.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_choices.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/fit_text.dart';
import 'parts/effort_entry.dart';
import 'parts/workout_texts.dart';
import 'workout_done_page.dart';

/// "Change the numbers": lets the user enter the next set of [exercise] and
/// logs it. Null if the user went back.
Future<LogOutcome?> enterSet(BuildContext context, ExerciseView exercise) =>
    AppRoute.changeSet.open<LogOutcome>(context, argument: _Next(exercise));

/// Lets the user correct or remove a saved set, during a workout or long
/// after it. Offers to undo a removal.
Future<void> correctSet(
  BuildContext context,
  ExerciseView exercise,
  SetView set,
) async {
  // The page may be closed by the time the user undoes it.
  final app = Navigator.of(context).context;
  final service = context.services.workouts;
  final answer = await AppRoute.changeSet.open<_Corrected>(
    context,
    argument: _Saved(exercise, set),
  );
  if (answer == null || !app.mounted) return;
  final texts = AppLocalizations.of(app);
  switch (answer) {
    case _Corrected.saved:
      break;
    case _Corrected.gone:
      showNotice(app, texts.workoutChanged);
    case _Corrected.removed:
      showNotice(
        app,
        texts.workoutSetRemoved(texts.setName(set)),
        onUndo: () async {
          try {
            await service.restoreSet(set.set.id);
          } catch (error, trace) {
            reportToConsole(error, trace);
            if (app.mounted) showNotice(app, texts.workoutNotSaved);
          }
        },
      );
  }
}

enum _Corrected { saved, removed, gone }

sealed class _Request {
  const _Request(this.exercise);
  final ExerciseView exercise;
}

final class _Next extends _Request {
  const _Next(super.exercise);
}

final class _Saved extends _Request {
  const _Saved(super.exercise, this.set);
  final SetView set;
}

/// Pictures 2.2 and N10. Open it with [enterSet] or [correctSet].
class ChangeSetPage extends StatelessWidget {
  const ChangeSetPage({super.key});

  @override
  Widget build(BuildContext context) =>
      switch (AppRoute.argumentOf<Object>(context)) {
        final _Request request => _SetForm(request),
        _ => workoutCantLoad(context),
      };
}

class _SetForm extends StatefulWidget {
  const _SetForm(this.request);

  final _Request request;

  @override
  State<_SetForm> createState() => _SetFormState();
}

class _SetFormState extends State<_SetForm> {
  /// Longer notes would not fit below the set.
  static const _noteLength = 200;

  late final _entry = EffortEntry(
    widget.request.exercise.exercise.kind,
    _saved?.set.done ?? widget.request.exercise.next.numbers,
  );
  late var _warmupByUser = _saved?.set.warmupByUser;
  late var _note = _saved?.set.note;
  var _saving = false;

  SetView? get _saved => switch (widget.request) {
    _Saved(:final set) => set,
    _ => null,
  };

  /// What the mark says before the user touches it.
  bool get _wasWarmup => _saved?.isWarmup ?? false;
  bool get _isWarmup => _warmupByUser ?? _wasWarmup;

  @override
  void initState() {
    super.initState();
    // If the app leaves this page by itself, they are not lost.
    if (widget.request case _Next(:final exercise)) {
      final services = context.services;
      _entry.addListener(
        () => services.typedNumbers = (
          exercise.exercise.id,
          exercise.next.place,
          _entry.numbers,
        ),
      );
    }
  }

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  void _toggleWarmup() => setState(() {
    final next = !_isWarmup;
    // Back to where it was: then the user has said nothing new.
    _warmupByUser = next == _wasWarmup ? _saved?.set.warmupByUser : next;
  });

  /// Closes the page with the answer of [action], which runs only once however
  /// often the button is tapped.
  Future<void> _close(Future<Object> Function(WorkoutService) action) async {
    if (_saving) return;
    _saving = true;
    try {
      final answer = await action(context.services.workouts);
      // The user may have gone back meanwhile.
      if (mounted && ModalRoute.isCurrentOf(context) != false) {
        Navigator.pop(context, answer);
      }
    } catch (error, trace) {
      reportToConsole(error, trace);
      _saving = false;
      if (mounted) {
        showNotice(context, AppLocalizations.of(context).workoutNotSaved);
      }
    }
  }

  void _save() => _close((service) async {
    final entry = SetEntry(
      _entry.numbers,
      warmupByUser: _warmupByUser,
      note: _note,
    );
    return switch (widget.request) {
      _Next(:final exercise) => await service.log(
        exercise.exercise.id,
        place: exercise.next.place,
        entry: entry,
      ),
      _Saved(:final set) =>
        await service.change(set.set.id, entry) == null
            ? _Corrected.gone
            : _Corrected.saved,
    };
  });

  void _remove() => _close(
    (service) async => await service.removeSet(_saved!.set.id)
        ? _Corrected.removed
        : _Corrected.gone,
  );

  Future<void> _writeNote() async {
    if (_saving) return;
    final note = await showAppSheet<String>(
      context,
      title: AppLocalizations.of(context).workoutNote,
      children: (context) => [_NoteField(_note ?? '')],
    );
    if (note == null || !mounted) return;
    setState(() => _note = note.trim().isEmpty ? null : note.trim());
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final request = widget.request;
    final saved = _saved;
    final name = request.exercise.exercise.exerciseName;
    final goal = request.exercise.ownGoalOf(
      saved == null ? request.exercise.next.number : saved.number,
    );
    return ListenableBuilder(
      listenable: _entry,
      builder: (context, _) {
        final hint = saved == null
            ? texts.hintAbout(_entry.numbers.reps)
            : null;
        return AppPage(
          title: saved == null
              ? texts.workoutSet(request.exercise.next.number)
              : texts.setName(saved),
          sub: saved == null ? name : texts.workoutSetSaved(name),
          actions: [
            if (saved != null)
              if (hasLargeText(context))
                AppIconButton(
                  AppIcons.bin,
                  label: texts.workoutRemove,
                  onPressed: _remove,
                )
              else
                AppButton.quiet(
                  texts.workoutRemove,
                  icon: AppIcons.bin,
                  danger: true,
                  wide: false,
                  onPressed: _remove,
                ),
          ],
          spread: true,
          footer: [
            AppButton.primary(
              saved == null ? texts.workoutSaveSet : texts.workoutSaveChange,
              size: AppButtonSize.huge,
              onPressed: _entry.isReady ? _save : null,
            ),
          ],
          children: [
            if (goal != null)
              FitText(
                texts.workoutGoal(texts.effortUnbroken(goal)),
                style: context.text.bodyMuted,
              ),
            ...effortFields(_entry),
            if (hint case (final title, final text))
              AppBox(
                gap: 2,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                children: [
                  FitText(title, style: context.text.label),
                  FitText(text, style: context.text.sub),
                ],
              ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                AppChips(
                  children: [
                    AppChip(
                      texts.workoutWasWarmup,
                      chosen: _isWarmup,
                      onTap: _toggleWarmup,
                    ),
                    AppChip(
                      _note == null
                          ? texts.workoutAddNote
                          : texts.workoutChangeNote,
                      onTap: _writeNote,
                    ),
                  ],
                ),
                if (_note case final note?)
                  FitText(note, style: context.text.bodyMuted),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// Closes its sheet with the text, which may be empty.
class _NoteField extends StatefulWidget {
  const _NoteField(this.note);

  final String note;

  @override
  State<_NoteField> createState() => _NoteFieldState();
}

class _NoteFieldState extends State<_NoteField> {
  late final _text = TextEditingController(text: widget.note);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _done() => Navigator.pop(context, _text.text);

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.gap,
      children: [
        AppTextField(
          label: texts.workoutNote,
          showLabel: false,
          controller: _text,
          autofocus: true,
          maxLength: _SetFormState._noteLength,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _done(),
        ),
        AppButton.primary(texts.commonDone, onPressed: _done),
      ],
    );
  }
}
