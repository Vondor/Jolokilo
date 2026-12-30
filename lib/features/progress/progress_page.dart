// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_choices.dart';
import '../../widgets/app_page.dart';
import '../body/body_data_page.dart';

/// Pictures 4.1 and 4.7: the tab with its two halves. "Exercises" is filled by
/// M5.2; until then the tab opens with the half that works.
class ProgressPage extends StatefulWidget {
  const ProgressPage({super.key});

  @override
  State<ProgressPage> createState() => _ProgressPageState();
}

class _ProgressPageState extends State<ProgressPage> {
  var _isBody = true;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final choice = AppSegments(
      choices: {false: texts.bodyExercises, true: texts.bodyMine},
      chosen: _isBody,
      onChosen: (it) => setState(() => _isBody = it),
    );
    if (_isBody) return BodyDataPage(choice: choice);
    return AppPage(
      title: texts.tabsProgress,
      back: false,
      children: [
        choice,
        Text(texts.commonNotReady, style: context.text.lead),
      ],
    );
  }
}
