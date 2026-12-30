// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../data/muscles/current_split.dart';
import '../../domain/model/records.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/number_stepper.dart';
import '../plans/list/plan_actions.dart';

/// Picture 3.2. As on the page of an exercise in a plan, "Save" stores the
/// numbers, and so does going back, which then offers "Undo", and leaving the
/// app, for example for a call.
class OftenPage extends StatefulWidget {
  const OftenPage(this.folder, this.plans, {super.key});

  final Folder folder;
  final List<Plan> plans;

  /// Twice a day. Our own choice.
  static const most = 14;

  @override
  State<OftenPage> createState() => _OftenPageState();
}

class _OftenPageState extends State<OftenPage> {
  late final AppLifecycleListener _app;
  late final _database = context.services.database;

  late final _opened = {for (final it in widget.plans) it.id: it.timesPerWeek};
  late final _times = {..._opened};
  late var _stored = {..._opened};

  /// One after the other, so that the last numbers win.
  Future<bool> _storing = Future.value(true);
  var _leaving = false;

  @override
  void initState() {
    super.initState();
    _app = AppLifecycleListener(onHide: () => _store().ignore());
  }

  @override
  void dispose() {
    _app.dispose();
    super.dispose();
  }

  Future<bool> _store({bool offerUndo = false, bool all = false}) => _storing =
      _storing.then((_) => _storeNow(offerUndo: offerUndo, all: all));

  /// With [all] every number on the page is stored, also those that nobody
  /// changed here: after "Save" exactly what the page shows is stored.
  Future<bool> _storeNow({required bool offerUndo, required bool all}) async {
    if (!mounted) return true;
    // "Undo" may come when the page is long closed.
    final database = _database;
    final wanted = {..._times};
    Future<void> change() async {
      final changed = {
        for (final MapEntry(key: id, value: count) in wanted.entries)
          if (all || count != _stored[id]) id: count,
      };
      if (changed.isEmpty) return;
      // An older "Undo" would take these numbers away as well.
      removeNotice(context);
      await database.setTimesPerWeek(changed);
      _stored = wanted;
    }

    if (!offerUndo) return changePlans(context, (_) => change());
    final text = AppLocalizations.of(context).musclesOftenChanged;
    return changePlansWithUndo(context, (_) async {
      await change();
      final before = {
        for (final MapEntry(key: id, value: count) in _opened.entries)
          if (count != wanted[id]) id: count,
      };
      return (text, () => database.setTimesPerWeek(before));
    });
  }

  Future<void> _leave({required bool offerUndo}) async {
    if (_leaving) return;
    _leaving = true;
    try {
      final isStored = await _store(offerUndo: offerUndo, all: !offerUndo);
      if (isStored && mounted && isStillOpen(context)) Navigator.pop(context);
    } finally {
      _leaving = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final isChanged = !mapEquals(_times, _opened);
    return PopScope<Object?>(
      canPop: !isChanged && mapEquals(_stored, _opened),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave(offerUndo: isChanged).ignore();
      },
      child: AppPage(
        title: texts.musclesOften,
        sub: widget.folder.name,
        spread: true,
        footer: [
          AppButton.primary(
            texts.commonSave,
            onPressed: () => _leave(offerUndo: false),
          ),
        ],
        children: [
          for (final plan in widget.plans)
            NumberStepper(
              key: ValueKey(plan.id),
              label: texts.musclesOftenPlan(plan.name),
              value: _times[plan.id],
              max: max(OftenPage.most, plan.timesPerWeek),
              onChanged: (count) => setState(() => _times[plan.id] = count),
            ),
        ],
      ),
    );
  }
}
