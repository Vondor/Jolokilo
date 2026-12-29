// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../app/services.dart';
import '../../../app/stored.dart';
import '../../../app/theme.dart';
import '../../../data/plans/plan_store.dart';
import '../../../domain/plans/plan_library.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_icon.dart';
import '../../../widgets/app_messages.dart';
import '../../../widgets/app_page.dart';
import '../../../widgets/app_row.dart';
import 'new_folder_page.dart';

/// What a page shows when the plans can't be read.
Widget plansNotRead(BuildContext context) => AppPage(
  title: AppLocalizations.of(context).plansTitle,
  children: [
    Text(
      AppLocalizations.of(context).plansNotRead,
      style: context.text.bodyMuted,
    ),
  ],
);

extension PlanStoreOfApp on BuildContext {
  PlanStore get plans => PlanStore(services.database);
}

/// Opens a page that no other part of the app needs, so it is not in
/// `AppRoute`.
Future<T?> openPlanPage<T>(BuildContext context, Widget page) =>
    Navigator.push<T>(context, MaterialPageRoute(builder: (_) => page));

/// Does [change]. If it can't be stored the user is told, and the answer is
/// false.
Future<bool> changePlans(
  BuildContext context,
  Future<void> Function(PlanStore store) change,
) async {
  // The page may be closed by the time something goes wrong.
  final app = Navigator.of(context).context;
  try {
    await change(context.plans);
    return true;
  } catch (error, trace) {
    reportToConsole(error, trace);
    if (app.mounted) {
      showNotice(app, AppLocalizations.of(app).plansNotSaved);
    }
    return false;
  }
}

/// Says what happened and offers to take it back, also after the page that did
/// it is closed.
void showUndo(BuildContext context, String text, Undo undo) {
  final app = Navigator.of(context).context;
  showNotice(app, text, onUndo: () => changePlans(app, (_) => undo()));
}

/// Free space at the end of a page, so that the last row can be scrolled clear
/// of the message with "Undo".
class NoticeRoom extends StatelessWidget {
  const NoticeRoom({super.key});

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: MediaQuery.textScalerOf(context).scale(110));
}

/// Closes the pages of one plan: it is not where it was any more.
void leavePlan(BuildContext context) {
  const pages = [AppRoute.plan, AppRoute.planMenu, AppRoute.changePlan];
  Navigator.popUntil(
    context,
    (route) =>
        route.isFirst || !pages.any((page) => page.name == route.settings.name),
  );
}

/// The small line of a plan: "5 exercises, 16 sets".
String planContent(AppLocalizations texts, PlanLine line) => line.exercises == 0
    ? texts.plansNoExercises
    : texts.plansContent(
        texts.commonExercises(line.exercises),
        texts.commonSets(line.sets),
      );

/// Asks for a folder and moves the plan there. True if it was moved.
Future<bool> movePlan(BuildContext context, PlanLine line) async {
  final plan = line.plan;
  final texts = AppLocalizations.of(context);
  PlanLibrary? library;
  if (!await changePlans(
    context,
    (store) async => library = await store.read(),
  )) {
    return false;
  }
  if (!context.mounted) return false;

  const newFolder = '';
  final folders = [
    for (final folder in [?library!.current, ...library!.others])
      if (folder.id != plan.folderId) folder,
  ];
  var folderId = await showAppSheet<String>(
    context,
    title: texts.plansMoveTitle,
    children: (context) => [
      for (final folder in folders)
        AppRow(
          title: folder.name,
          sub: texts.commonPlans(library!.plansIn(folder.id).length),
          icon: AppIcons.folder,
          trailing: const SizedBox.shrink(),
          onTap: () => Navigator.pop(context, folder.id),
        ),
      AppRow(
        title: texts.plansNewFolder,
        icon: AppIcons.plus,
        trailing: const SizedBox.shrink(),
        last: true,
        onTap: () => Navigator.pop(context, newFolder),
      ),
      AppButton.quiet(
        texts.commonCancel,
        onPressed: () => Navigator.pop(context),
      ),
    ],
  );
  if (!context.mounted) return false;
  if (folderId == newFolder) {
    folderId = await openPlanPage<String>(context, const NewFolderPage());
  }
  if (folderId == null || !context.mounted) return false;

  final target = folderId;
  return changePlans(context, (store) async {
    final undo = await store.movePlan(plan.id, folderId: target);
    final folder = (await store.read()).folder(target);
    if (context.mounted) {
      showUndo(context, texts.plansMoved(plan.name, folder?.name ?? ''), undo);
    }
  });
}
