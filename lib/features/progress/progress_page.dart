// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_choices.dart';
import '../body/body_data_page.dart';
import 'all_exercises_page.dart';

/// Pictures 4.1 and 4.7: the tab with its two halves.
class ProgressPage extends StatefulWidget {
  const ProgressPage({super.key});

  @override
  State<ProgressPage> createState() => _ProgressPageState();
}

class _ProgressPageState extends State<ProgressPage> {
  var _isBody = false;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final choice = AppSegments(
      choices: {false: texts.bodyExercises, true: texts.bodyMine},
      chosen: _isBody,
      onChosen: (it) => setState(() => _isBody = it),
    );
    return _isBody
        ? BodyDataPage(choice: choice)
        : AllExercisesPage(choice: choice);
  }
}
