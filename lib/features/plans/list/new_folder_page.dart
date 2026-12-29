// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_row.dart';
import 'name_page.dart';
import 'plan_actions.dart';

/// N2, provisional. Closes with the id of the new folder.
class NewFolderPage extends StatefulWidget {
  const NewFolderPage({super.key});

  @override
  State<NewFolderPage> createState() => _NewFolderPageState();
}

class _NewFolderPageState extends State<NewFolderPage> {
  var _current = false;

  Future<void> _save(BuildContext context, String name) async {
    String? id;
    await changePlans(
      context,
      (store) async => id = await store.addFolder(name, current: _current),
    );
    if (id != null && context.mounted) Navigator.pop(context, id);
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return NamePage(
      title: texts.plansNewFolder,
      button: texts.plansMakeFolder,
      onSave: _save,
      extra: AppSwitchRow(
        title: texts.plansTrainThis,
        sub: texts.plansTrainThisSwitchNote,
        on: _current,
        onChanged: (on) => setState(() => _current = on),
        height: 48,
        last: true,
      ),
    );
  }
}
