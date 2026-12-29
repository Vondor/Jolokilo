// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../../app/services.dart';
import '../../../app/theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_icon.dart';
import '../../../widgets/app_messages.dart';

/// Pictures N15 and N16, both provisional: asks once in the life of the app
/// for each of the two permissions, at the first rest that needs it. After a no
/// everything works on as long as the screen is on; the app says that once, in
/// other words for each: without the first there is no signal at all.
///
/// Returns whether it asked anything.
Future<bool> askForRestSignal(BuildContext context) async {
  final services = context.services;
  final signal = services.restSignal;
  if (signal == null) return false;

  /// True only the first time. Stored before the question, so that it can't
  /// come twice.
  Future<bool> isFirst(String question) async {
    if (await services.database.read.setting(question) != null) return false;
    await services.database.write((it) => it.setSetting(question, true));
    return context.mounted;
  }

  var now = await signal.permissions();
  var asked = false;
  if (!now.notifications) {
    if (!context.mounted || !await isFirst(_askedForSignal)) return false;
    asked = true;
    if (now.canAsk && context.mounted) {
      final texts = AppLocalizations.of(context);
      final yes = await _ask(
        context,
        title: texts.restAskSignal,
        text: texts.restAskSignalText,
        yes: texts.restAskSignalYes,
        no: texts.restAskSignalNo,
      );
      if (yes) await signal.askForNotifications();
    }
  }
  now = await signal.permissions();
  if (now.notifications && !now.exact) {
    if (await isFirst(_askedForExactTime) && context.mounted) {
      asked = true;
      final texts = AppLocalizations.of(context);
      final yes = await _ask(
        context,
        title: texts.restAskOnTime,
        text: texts.restAskOnTimeText,
        how: texts.restAskOnTimeHow,
        yes: texts.restAskOnTimeYes,
        no: texts.restAskOnTimeNo,
      );
      if (yes) await signal.askForExactTime();
    }
  }
  if (!asked) return false;
  now = await signal.permissions();
  if (context.mounted && !(now.notifications && now.exact)) {
    final texts = AppLocalizations.of(context);
    showNotice(
      context,
      now.notifications ? texts.restKeepScreenOn : texts.restOnlyOnScreen,
    );
  }
  return true;
}

const _askedForSignal = 'asked_for_rest_signal';
const _askedForExactTime = 'asked_for_exact_rest';

/// A tap beside the question and the back button mean no.
Future<bool> _ask(
  BuildContext context, {
  required String title,
  required String text,
  required String yes,
  required String no,
  String? how,
}) async =>
    await showAppSheet<bool>(
      context,
      icon: AppIcons.bell,
      title: title,
      children: (context) => [
        Text(text, style: context.text.lead),
        if (how != null) Text(how, style: context.text.bodyMuted),
        AppButton.primary(yes, onPressed: () => Navigator.pop(context, true)),
        AppButton.secondary(no, onPressed: () => Navigator.pop(context, false)),
      ],
    ) ??
    false;
