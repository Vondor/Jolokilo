// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../platform/backup/nextcloud_path.dart';
import '../../widgets/app_text_field.dart';
import 'backup_texts.dart';

/// What is in a [NextcloudFolderField], and what it means.
final class FolderTyped {
  /// Begins with the folder that is [known], if there is one.
  FolderTyped(this._known, {required this.server})
    : field = TextEditingController(
        text: typedFor(_known ?? nextcloudFolderName),
      );

  final String? _known;
  final TextEditingController field;

  /// The one that is typed or in use: its address is no folder.
  final String? Function() server;

  PathProblem? get problem {
    try {
      nextcloudPath(field.text, server: server());
      return null;
    } on PathException catch (error) {
      return error.problem;
    }
  }

  /// Where the backups go then; null if there is a [problem]. What nobody
  /// changed stays as it is, whatever its name.
  String? get path {
    if (_known case final known? when field.text == typedFor(known)) {
      return known;
    }
    return problem == null ? nextcloudPath(field.text) : null;
  }

  void dispose() => field.dispose();
}

/// Inside which folder of theirs somebody wants the one of this app. Nobody has
/// to fill it in.
class NextcloudFolderField extends StatelessWidget {
  const NextcloudFolderField(
    this.typed, {
    required this.onChanged,
    required this.onSubmitted,
    required this.label,
    required this.help,
    this.autofocus = false,
    super.key,
  });

  final FolderTyped typed;
  final VoidCallback onChanged;
  final VoidCallback onSubmitted;
  final bool autofocus;

  final String label;

  /// The line below it.
  final String help;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final problem = typed.problem;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Semantics(
          liveRegion: problem != null,
          child: AppTextField(
            label: label,
            controller: typed.field,
            error: problem == null ? null : texts.whyNoPath(problem),
            autofocus: autofocus,
            textInputAction: TextInputAction.go,
            onChanged: (_) => onChanged(),
            onSubmitted: (_) => onSubmitted(),
          ),
        ),
        Text(help, style: context.text.bodyMuted),
      ],
    );
  }
}
