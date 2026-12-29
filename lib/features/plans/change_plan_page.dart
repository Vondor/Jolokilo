// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/plans/plan_editor.dart';
import '../../domain/plans/plan_content.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import 'editor/add_exercises.dart';
import 'editor/rename_plan.dart';
import 'list/plan_actions.dart';

/// Picture 1.7. Every change is stored at once; "Done" only goes back.
class ChangePlanPage extends StatefulWidget {
  const ChangePlanPage({super.key});

  @override
  State<ChangePlanPage> createState() => _ChangePlanPageState();
}

class _ChangePlanPageState extends State<ChangePlanPage> {
  /// The new order until the database has it, so that a row does not jump back
  /// for a moment. It belongs to what was read at that time.
  List<PlannedExercise>? _order;
  PlanContent? _orderOf;

  Future<void> _move(PlanContent content, int from, int to) async {
    final rows = [..._rows(content)];
    rows.insert(to, rows.removeAt(from));
    setState(() {
      _order = rows;
      _orderOf = content;
    });
    final isDone = await changePlans(
      context,
      (_) => context.planEditor.sortExercises(content.plan.id, [
        for (final it in rows) it.planned.id,
      ]),
    );
    if (!isDone && mounted) setState(() => _order = null);
  }

  List<PlannedExercise> _rows(PlanContent content) =>
      identical(content, _orderOf)
      ? _order ?? content.exercises
      : content.exercises;

  @override
  Widget build(BuildContext context) {
    final id = AppRoute.argumentOf<String>(context);
    return Stored(
      read: (services) async => (
        await PlanEditor(services.database)
            .read(id, await services.exerciseList),
      ),
      onError: plansNotRead,
      builder: (context, value) => switch (value) {
        (final content?,) => _page(context, content),
        _ => const AppPage(title: '', children: []),
      },
    );
  }

  Widget _page(BuildContext context, PlanContent content) {
    final texts = AppLocalizations.of(context);
    final rows = _rows(content);
    const sides = EdgeInsets.symmetric(horizontal: AppSizes.page);
    return AppPage.list(
      title: texts.plansChangeTitle(content.plan.name),
      footer: [
        AppButton.primary(
          texts.commonDone,
          onPressed: () => Navigator.pop(context),
        ),
      ],
      slivers: [
        SliverPadding(
          padding: sides + const EdgeInsets.only(top: 6, bottom: 12),
          sliver: SliverToBoxAdapter(
            child: Text(
              rows.isEmpty ? texts.plansNoExercises : texts.plansOrderNote,
              style: context.text.bodyMuted,
            ),
          ),
        ),
        SliverPadding(
          padding: sides,
          sliver: SliverReorderableList(
            itemCount: rows.length,
            onReorderItem: (from, to) => _move(content, from, to),
            proxyDecorator: (child, _, _) =>
                Material(color: context.colors.soft, child: child),
            itemBuilder: (context, index) => _Draggable(
              key: ValueKey(rows[index].planned.id),
              index: index,
              child: AppRow(
                title: rows[index].exercise.nameIn(texts.localeName),
                sub: texts.commonSets(rows[index].planned.sets),
                icon: AppIcons.menu,
                height: 66,
                last: index == rows.length - 1,
                onTap: () => AppRoute.planExercise.open<void>(
                  context,
                  argument: rows[index].planned.id,
                ),
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: sides + const EdgeInsets.only(top: 12, bottom: 16),
          sliver: SliverToBoxAdapter(
            child: Column(
              spacing: 4,
              children: [
                AppButton.secondary(
                  texts.exercisesPickTitle,
                  onPressed: () => addExercises(context, content.plan.id),
                ),
                AppButton.quiet(
                  texts.plansRenamePlan,
                  onPressed: () => renamePlan(context, content.plan),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// A row that can be dragged at once by the three lines, and anywhere else
/// after holding it, so that the list can still be scrolled.
class _Draggable extends StatelessWidget {
  const _Draggable({required this.index, required this.child, super.key});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (event) {
      final settings = MediaQuery.maybeGestureSettingsOf(context);
      final isOnLines = event.localPosition.dx < AppSizes.touch;
      SliverReorderableList.of(context).startItemDragReorder(
        index: index,
        event: event,
        recognizer:
            (isOnLines
                  ? ImmediateMultiDragGestureRecognizer(debugOwner: this)
                  : DelayedMultiDragGestureRecognizer(debugOwner: this))
              ..gestureSettings = settings,
      );
    },
    child: child,
  );
}
