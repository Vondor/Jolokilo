// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/settings.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/fit_text.dart';
import 'ai_texts.dart';

/// The ready questions, and what each can't be answered without.
enum _Question {
  tooMuch(AiPart.workouts),
  stuck(AiPart.workouts),
  betterPlan(AiPart.plans),
  worksBest(AiPart.workouts);

  const _Question(this.needs);

  final AiPart needs;

  String text(AppLocalizations texts) => switch (this) {
    tooMuch => texts.aiTooMuch,
    stuck => texts.aiStuck,
    betterPlan => texts.aiBetterPlan,
    worksBest => texts.aiWorksBest,
  };
}

/// Picture 5.2: what to ask. Open it only while AI is on.
///
/// No button leads here yet, because nothing can take a question over yet.
/// M6.2 opens this page with an [onAsk]; "Paste AI answer" comes with M6.3.
class AskPage extends StatefulWidget {
  const AskPage({required this.onAsk, super.key});

  /// Gets the question in the user's words. It may use only what
  /// `settings.aiSees` allows, and shows the user what leaves the phone before
  /// it does.
  final void Function(String question) onAsk;

  @override
  State<AskPage> createState() => _AskPageState();
}

class _AskPageState extends State<AskPage> {
  static const _longest = 500;

  final _own = TextEditingController();

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  Future<void> _ask(_Question question) async {
    final texts = AppLocalizations.of(context);
    final settings = context.settings;
    if (!settings.aiSees.contains(question.needs)) {
      final yes = await askFirst(
        context,
        title: question.needs.letSee(texts),
        text: texts.aiNeeds(question.needs.sees(texts)),
        yes: texts.aiTurnOn,
        no: texts.aiNotNow,
      );
      if (!yes || !mounted) return;
      unawaited(
        saveAi(context, (it) => it.letAiSee(question.needs, allowed: true)),
      );
    }
    widget.onAsk(question.text(texts));
  }

  Future<void> _change() async {
    await AppRoute.ai.open<void>(context);
    // Turned off there: then nothing about AI may stay open.
    if (mounted && !context.settings.aiOn) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return AppPage(
      title: texts.aiTitle,
      bottom: [_gets(context)],
      children: [
        FitText(texts.aiWhatToKnow, style: context.text.lead),
        for (final question in _Question.values)
          AppButton.secondary(
            question.text(texts),
            size: AppButtonSize.large,
            startAligned: true,
            onPressed: () => _ask(question),
          ),
        AppTextField(
          label: texts.aiOwnQuestion,
          controller: _own,
          hint: texts.aiTypeHere,
          maxLength: _longest,
          textInputAction: TextInputAction.done,
        ),
        ListenableBuilder(
          listenable: _own,
          builder: (context, _) {
            final question = _own.text.trim();
            return question.isEmpty
                ? const SizedBox.shrink()
                : AppButton.primary(
                    texts.aiAskThis,
                    onPressed: () => widget.onAsk(question),
                  );
          },
        ),
      ],
    );
  }

  Widget _gets(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final sees = context.settings.aiSees;
    final hidden = [
      for (final part in AiPart.values)
        if (!sees.contains(part)) part,
    ];
    final what = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        FitText(
          sees.isEmpty
              ? texts.aiGetsNothing
              : texts.aiGets(aiList(sees, texts)),
          style: context.text.label,
        ),
        if (hidden.isNotEmpty)
          FitText(
            texts.aiGetsNot(aiList(hidden, texts)),
            style: context.text.sub,
          ),
      ],
    );
    final change = AppButton.quiet(
      texts.aiChange,
      accent: true,
      wide: false,
      onPressed: _change,
    );
    return AppBox(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      children: [
        if (MediaQuery.textScalerOf(context).scale(16) > 16 * 1.4) ...[
          what,
          Align(alignment: AlignmentDirectional.centerStart, child: change),
        ] else
          Row(
            spacing: 12,
            children: [
              Expanded(child: what),
              change,
            ],
          ),
      ],
    );
  }
}
