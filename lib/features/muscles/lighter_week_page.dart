// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/muscles/current_split.dart';
import '../../data/plans/plan_store.dart' show Undo;
import '../../domain/model/choices.dart' hide Stored;
import '../../domain/model/day.dart';
import '../../domain/progress/too_much.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import '../exercises/exercise_texts.dart';
import '../plans/list/plan_actions.dart';
import '../workout/parts/workout_texts.dart';
import 'today.dart';
import 'too_much_box.dart';

/// What a lighter week for one muscle means, and the yes to it. The plans stay
/// as they are: the user stops earlier.
class LighterWeekPage extends StatefulWidget {
  const LighterWeekPage(this.muscle, {super.key});

  final TrainedMuscle muscle;

  @override
  State<LighterWeekPage> createState() => _LighterWeekPageState();
}

typedef _Read = ({List<LighterExercise> exercises, LighterWeek? on});

class _LighterWeekPageState extends State<LighterWeekPage> {
  /// While something is stored and the page closes, it stays as it was.
  var _leaving = false;
  _Read? _shown;

  Future<_Read> _read(AppServices services) async => (
    exercises: lighterWeekIn(
      (await services.database.currentSplit(await services.exerciseList)).plans,
      widget.muscle,
    ),
    on: await services.tooMuch.lighterWeek(),
  );

  Future<void> _leave(Future<Undo> Function() change, String text) async {
    if (_leaving) return;
    _leaving = true;
    var isDone = false;
    try {
      isDone = await changePlansWithUndo(
        context,
        (_) async => (text, await change()),
      );
      if (isDone && mounted && isStillOpen(context)) Navigator.pop(context);
    } finally {
      if (!isDone) _leaving = false;
    }
  }

  @override
  Widget build(BuildContext context) => Today(
    builder: (context, now) => Stored(
      read: _read,
      onError: plansNotRead,
      builder: (context, read) {
        if (!_leaving) _shown = read;
        final shown = _shown;
        if (shown == null) return const AppPage(title: '', children: []);
        final texts = AppLocalizations.of(context);
        final on = switch (shown.on) {
          final on?
              when on.muscle == widget.muscle &&
                  daysSince(on.lastDay, today: now.day) <= 0 =>
            on,
          _ => null,
        };
        final lastDay = dateOf(
          context,
          on?.lastDay ?? dayAfter(now.day, lighterWeekDays - 1),
          now: now,
        );
        return AppPage(
          title: texts.toomuchWeek,
          sub: texts.trainedMuscle(widget.muscle),
          gap: 12,
          bottom: [
            if (on == null)
              AppButton.primary(
                texts.toomuchStart,
                onPressed: () => _leave(
                  () => context.services.tooMuch.answer(
                    widget.muscle,
                    answerLighterWeek,
                  ),
                  texts.toomuchStarted(lastDay),
                ),
              )
            else
              AppButton.secondary(
                texts.toomuchEnd,
                onPressed: () => _leave(
                  () => context.services.tooMuch.endEarly(on),
                  texts.toomuchEnded,
                ),
              ),
          ],
          children: [
            Text(texts.toomuchHow(lastDay), style: context.text.lead),
            if (shown.exercises.isEmpty)
              Text(texts.toomuchNoPlan, style: context.text.bodyMuted)
            else
              Column(
                children: [
                  for (final it in shown.exercises)
                    AppRow(
                      title: it.exercise.nameIn(texts.localeName),
                      sub: it.plan.name,
                      value: Text(
                        it.sets == it.lighterSets
                            ? texts.commonSets(it.sets)
                            : texts.toomuchSets(it.lighterSets, it.sets),
                        style: context.text.rowTitle,
                      ),
                      last: it == shown.exercises.last,
                    ),
                ],
              ),
            Text(texts.toomuchPlansStay, style: context.text.bodyMuted),
            Text(texts.toomuchNoProof, style: context.text.bodyMuted),
          ],
        );
      },
    ),
  );
}
