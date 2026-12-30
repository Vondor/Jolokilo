// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/settings.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import '../../widgets/fit_text.dart';
import 'ai_texts.dart';

/// Picture 5.1: whether there is an AI at all, and what it may see.
///
/// While AI is off, the three switches are only a choice on this page: nothing
/// holds before "Turn on". While it is on, each switch holds at once.
class AiPage extends StatefulWidget {
  const AiPage({super.key});

  @override
  State<AiPage> createState() => _AiPageState();
}

class _AiPageState extends State<AiPage> {
  var _chosen = <AiPart>{};

  /// What the page showed when it was left, so that it does not change while
  /// it slides away.
  ({bool on, Set<AiPart> sees})? _left;

  /// The page closes first. Otherwise "Turn on" would become "Turn off" under
  /// the finger, and a second tap would undo the first.
  void _leaveWith(Set<AiPart>? sees) {
    if (_left != null) return;
    final settings = context.settings;
    _left = (
      on: settings.aiOn,
      sees: settings.aiOn ? settings.aiSees : _chosen,
    );
    unawaited(saveAi(context, (it) => it.setAi(sees)));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final settings = context.settings;
    final on = _left?.on ?? settings.aiOn;
    final sees = _left?.sees ?? (on ? settings.aiSees : _chosen);

    void change(AiPart part, bool allowed) {
      // Two switches can be tapped before the next picture: each starts from
      // what holds at its own tap, never from what was drawn last.
      if (on) {
        unawaited(saveAi(context, (it) => it.letAiSee(part, allowed: allowed)));
      } else {
        setState(
          () => _chosen = allowed
              ? {..._chosen, part}
              : _chosen.difference({part}),
        );
      }
    }

    return AppPage(
      title: texts.aiTitle,
      spread: true,
      footer: [
        if (on)
          AppButton.secondary(
            texts.aiTurnOff,
            onPressed: () => _leaveWith(null),
          )
        else ...[
          AppButton.primary(
            texts.aiTurnOn,
            onPressed: () => _leaveWith(_chosen),
          ),
          AppButton.secondary(
            texts.aiHide,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ],
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.gap,
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppIcon(
                AppIcons.chat,
                size: 72,
                color: context.colors.accent,
              ),
            ),
            Semantics(
              header: true,
              child: FitText(
                on ? texts.aiHeadlineOn : texts.aiHeadline,
                style: context.text.headline,
              ),
            ),
            FitText(texts.aiWhat, style: context.text.lead),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final part in AiPart.values)
                  AppSwitchRow(
                    title: part.title(texts),
                    sub: part.sees(texts),
                    on: sees.contains(part),
                    onChanged: (allowed) => change(part, allowed),
                    last: part == AiPart.values.last,
                  ),
              ],
            ),
            // Goes with M6.2, which can hand a question over.
            FitText(texts.aiNotYet, style: context.text.body),
          ],
        ),
      ],
    );
  }
}
