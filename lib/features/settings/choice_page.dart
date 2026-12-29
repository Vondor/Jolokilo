// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';

/// A page to choose one thing, as in 7.3. The choice holds at once.
class ChoicePage<T> extends StatelessWidget {
  const ChoicePage({
    required this.title,
    required this.choices,
    required this.chosen,
    required this.save,
    this.note,
    super.key,
  });

  final String title;
  final Map<T, String> choices;
  final T chosen;
  final Future<void> Function(T choice) save;
  final String? note;

  Future<void> _choose(BuildContext context, T choice) async {
    try {
      await save(choice);
    } on Exception {
      if (!context.mounted) return;
      showNotice(context, AppLocalizations.of(context).settingsNotSaved);
    }
  }

  @override
  Widget build(BuildContext context) => AppPage(
    title: title,
    children: [
      AppChoiceList(
        choices: choices,
        chosen: chosen,
        onChosen: (choice) => _choose(context, choice),
      ),
      if (note case final note?) Text(note, style: context.text.bodyMuted),
    ],
  );
}
