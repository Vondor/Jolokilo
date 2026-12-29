// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../l10n/generated/app_localizations.dart';

import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import 'app_page.dart';

/// Holds the place of a page until its step is done. No button leads to such a
/// page; only the tabs show it. This file goes when the last one is filled.
class NotReadyPage extends StatelessWidget {
  const NotReadyPage({this.title = '', this.back = true, super.key});

  final String title;
  final bool back;

  @override
  Widget build(BuildContext context) => AppPage(
    title: title,
    back: back,
    children: [
      Text(
        AppLocalizations.of(context).commonNotReady,
        style: context.text.lead,
      ),
    ],
  );
}
