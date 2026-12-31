// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/share/share_file.dart';
import '../../data/share/share_store.dart';
import '../../domain/share/shared_plans.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import '../../widgets/fit_text.dart';
import '../plans/list/plan_actions.dart';
import 'share_texts.dart';

/// Says what a file for friends holds and what it never does, before Android's
/// share window opens. Without a picture; the look is that of "My data".
class SharePage extends StatefulWidget {
  const SharePage.plan(this.id, {super.key}) : isFolder = false;

  const SharePage.folder(this.id, {super.key}) : isFolder = true;

  final String id;
  final bool isFolder;

  @override
  State<SharePage> createState() => _SharePageState();
}

class _SharePageState extends State<SharePage> {
  /// Off each time: how much somebody lifts is their own business.
  var _withWeights = false;
  var _busy = false;

  Future<void> _share(SharedPlans plans) async {
    if (_busy) return;
    setState(() => _busy = true);
    final app = Navigator.of(context).context;
    final texts = AppLocalizations.of(context);
    String? problem;
    try {
      final content = writeShared(
        _withWeights ? plans : plans.withoutWeights(),
      );
      final isOpen = await context.services.sharedFiles.share(
        content,
        name: shareFileName(plans),
        title: texts.shareRow,
      );
      if (!isOpen) problem = texts.shareFailed;
    } on ShareException catch (error) {
      problem = error.problem == ShareProblem.tooBig
          ? texts.shareTooMuch
          : texts.shareFailed;
    } catch (error, trace) {
      reportToConsole(error, trace);
      problem = texts.shareFailed;
    }
    if (mounted) setState(() => _busy = false);
    if (problem != null && app.mounted) showNotice(app, problem);
  }

  @override
  Widget build(BuildContext context) => Stored(
    read: (services) async {
      final store = ShareStore(services.database);
      return (
        widget.isFolder
            ? await store.folder(widget.id)
            : await store.plan(widget.id),
      );
    },
    onError: plansNotRead,
    builder: (context, value) => switch (value) {
      (final plans?,) => _page(context, plans),
      _ => const AppPage(title: '', children: []),
    },
  );

  Widget _page(BuildContext context, SharedPlans plans) {
    final texts = AppLocalizations.of(context);
    final own = [for (final it in plans.ownExercises) it.name];
    return AppPage(
      title: texts.shareTitle,
      bottom: [
        AppBox(
          children: [
            Text(texts.shareNever, style: context.text.sectionTitle),
            Text(texts.shareNeverText, style: context.text.body),
          ],
        ),
      ],
      footer: [
        if (!plans.hasExercises)
          Text(
            texts.shareNoExercises,
            textAlign: TextAlign.center,
            style: context.text.bodyMuted,
          ),
        AppButton.primary(
          texts.shareTitle,
          icon: AppIcons.share,
          onPressed: plans.hasExercises && !_busy ? () => _share(plans) : null,
        ),
      ],
      children: [
        Semantics(
          header: true,
          child: FitText(
            plans.folder ?? plans.plans.single.name,
            style: context.text.tabTitle.copyWith(height: 1.15),
          ),
        ),
        Text(texts.shareHow, style: context.text.lead),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Semantics(
              header: true,
              child: Text(texts.shareInIt, style: context.text.sectionTitle),
            ),
            Text(texts.shareInItText, style: context.text.body),
            Text(
              _withWeights && plans.hasWeights
                  ? texts.shareInItWeights
                  : texts.shareInItNoWeights,
              style: context.text.body,
            ),
            if (own.isNotEmpty)
              FitText(
                texts.shareOwn(
                  own.length,
                  own.map(texts.plansQuoted).join(', '),
                ),
                style: context.text.body,
              ),
          ],
        ),
        Column(
          children: [
            for (final plan in plans.plans)
              AppRow(
                title: plan.name,
                sub: texts.sharedPlanContent(plan),
                last: !plans.hasWeights && plan == plans.plans.last,
              ),
            if (plans.hasWeights)
              AppSwitchRow(
                title: texts.shareWeights,
                sub: _withWeights
                    ? texts.shareWeightsOn
                    : texts.shareWeightsOff,
                on: _withWeights,
                last: true,
                onChanged: (on) => setState(() => _withWeights = on),
              ),
          ],
        ),
      ],
    );
  }
}
