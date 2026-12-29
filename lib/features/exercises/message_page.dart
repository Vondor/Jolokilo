// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_page.dart';

/// Shown instead of a page about an exercise that can't be shown.
class ExerciseMessagePage extends StatelessWidget {
  /// The exercise does not exist any more.
  const ExerciseMessagePage.gone({super.key}) : isGone = true;

  /// Reading the exercises failed.
  const ExerciseMessagePage.cantLoad({super.key}) : isGone = false;

  final bool isGone;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return AppPage(
      title: isGone ? texts.exercisesGone : texts.exercisesCantLoad,
      children: [
        Text(
          isGone ? texts.exercisesGoneText : texts.exercisesCantLoadText,
          style: context.text.lead,
        ),
      ],
    );
  }
}
