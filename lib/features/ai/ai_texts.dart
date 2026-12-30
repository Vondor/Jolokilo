// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/settings.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_messages.dart';

extension AiPartTexts on AiPart {
  /// As one of three switches.
  String title(AppLocalizations texts) => switch (this) {
    AiPart.plans => texts.aiPlans,
    AiPart.workouts => texts.aiWorkouts,
    AiPart.body => texts.aiBody,
  };

  /// What an AI sees if this is on.
  String sees(AppLocalizations texts) => switch (this) {
    AiPart.plans => texts.aiPlansSees,
    AiPart.workouts => texts.aiWorkoutsSees,
    AiPart.body => texts.aiBodySees,
  };

  String letSee(AppLocalizations texts) => switch (this) {
    AiPart.plans => texts.aiLetSeePlans,
    AiPart.workouts => texts.aiLetSeeWorkouts,
    AiPart.body => texts.aiLetSeeBody,
  };

  String _inList(AppLocalizations texts) => switch (this) {
    AiPart.plans => texts.aiListPlans,
    AiPart.workouts => texts.aiListWorkouts,
    AiPart.body => texts.aiListBody,
  };
}

String aiList(Iterable<AiPart> parts, AppLocalizations texts) =>
    parts.map((it) => it._inList(texts)).join(', ');

/// For the row in the settings.
String aiState(AppSettings settings, AppLocalizations texts) => !settings.aiOn
    ? texts.aiOff
    : settings.aiSees.isEmpty
    ? texts.aiOnNothing
    : texts.aiOn(aiList(settings.aiSees, texts));

/// Says so if the choice could not be stored, also when the page that made it
/// has closed since.
Future<void> saveAi(
  BuildContext context,
  Future<void> Function(AppSettings settings) change,
) async {
  final app = Navigator.of(context).context;
  try {
    await change(context.settings);
  } on Exception {
    if (!app.mounted) return;
    showNotice(app, AppLocalizations.of(app).settingsNotSaved);
  }
}
