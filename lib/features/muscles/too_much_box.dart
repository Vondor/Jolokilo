// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../app/theme.dart';
import '../../data/progress/too_much_store.dart';
import '../../domain/progress/questions.dart';
import '../../domain/progress/too_much.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/fit_text.dart';
import '../exercises/exercise_texts.dart';
import '../plans/list/plan_actions.dart';
import '../workout/parts/workout_texts.dart';
import 'lighter_week_page.dart';
import 'muscle_texts.dart';

extension TooMuchStoreOfApp on AppServices {
  TooMuchStore get tooMuch => TooMuchStore(database, now: now);
}

/// Picture 3.6: a hint, and never more than one.
class TooMuchBox extends StatefulWidget {
  const TooMuchBox(this.hint, {super.key});

  final TooMuch hint;

  @override
  State<TooMuchBox> createState() => _TooMuchBoxState();
}

class _TooMuchBoxState extends State<TooMuchBox> {
  var _busy = false;

  /// A second tap while the answer is stored does nothing.
  Future<void> _isFine() async {
    if (_busy) return;
    _busy = true;
    try {
      final app = Navigator.of(context).context;
      final texts = AppLocalizations.of(context);
      final store = context.services.tooMuch;
      await changePlans(context, (_) async {
        final undo = await store.answer(widget.hint.muscle, answerFine);
        if (!app.mounted) return;
        showNotice(
          app,
          texts.toomuchFineDone(texts.trainedMuscle(widget.hint.muscle)),
          onUndo: () => changePlans(app, (_) => undo()),
        );
      });
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final TooMuch(:muscle, :sets, :exercise, :weeks) = widget.hint;
    return AppBox(
      children: [
        FitText(
          texts.toomuchTitle(
            texts.localeName == 'en'
                ? texts.muscleList([muscle], inSentence: true)
                : texts.trainedMuscle(muscle),
          ),
          style: context.text.boxTitle,
        ),
        FitText(
          texts.toomuchWhy(
            texts.setsOf(sets),
            exercise.nameIn(texts.localeName),
            weeks,
          ),
          style: context.text.body,
        ),
        AppButton.primary(
          texts.toomuchTry,
          onPressed: () =>
              openPlanPage<void>(context, LighterWeekPage(muscle)).ignore(),
        ),
        AppButton.secondary(texts.tryFine, onPressed: _isFine),
        // Below the buttons, so that they are in sight without scrolling.
        FitText(texts.toomuchHint, style: context.text.bodyMuted),
      ],
    );
  }
}

/// While a lighter week is on.
class LighterWeekBox extends StatelessWidget {
  const LighterWeekBox(this.week, {super.key});

  final LighterWeek week;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return AppBox(
      children: [
        FitText(
          texts.toomuchOn(texts.trainedMuscle(week.muscle)),
          style: context.text.boxTitle,
        ),
        FitText(
          texts.toomuchOnText(
            dateOf(context, week.lastDay, now: context.services.now()),
          ),
          style: context.text.body,
        ),
        AppButton.secondary(
          texts.toomuchWhatToDo,
          onPressed: () => openPlanPage<void>(
            context,
            LighterWeekPage(week.muscle),
          ).ignore(),
        ),
      ],
    );
  }
}
