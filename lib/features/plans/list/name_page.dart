// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_page.dart';
import '../../../widgets/app_text_field.dart';

/// A page that asks for the name of a folder or plan (N2, N5).
class NamePage extends StatefulWidget {
  const NamePage({
    required this.title,
    required this.button,
    required this.onSave,
    this.name = '',
    this.extra,
    super.key,
  });

  /// Letters a name can have. Long enough for "Whole body, at home without
  /// machines, winter".
  static const maxLength = 60;

  final String title;
  final String button;

  /// What is in the field at first.
  final String name;

  /// Between the field and the button.
  final Widget? extra;

  /// Stores the name, which is never blank, and closes the page.
  final Future<void> Function(BuildContext context, String name) onSave;

  @override
  State<NamePage> createState() => _NamePageState();
}

class _NamePageState extends State<NamePage> {
  late final _name = TextEditingController(text: widget.name);
  var _isMissing = false;
  var _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    // A second tap must not make a second folder.
    if (_saving) return;
    final name = _name.text.trim();
    setState(() => _isMissing = name.isEmpty);
    if (_isMissing) return;
    _saving = true;
    try {
      await widget.onSave(context, name);
    } finally {
      _saving = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return AppPage(
      title: widget.title,
      gap: 16,
      children: [
        AppTextField(
          label: texts.plansName,
          controller: _name,
          autofocus: true,
          maxLength: NamePage.maxLength,
          textInputAction: TextInputAction.done,
          error: _isMissing ? texts.plansNameMissing : null,
          onChanged: (_) {
            if (_isMissing) setState(() => _isMissing = false);
          },
          onSubmitted: (_) => _save(),
        ),
        ?widget.extra,
        AppButton.primary(widget.button, onPressed: _save),
      ],
    );
  }
}
