// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/cardio/cardio_store.dart';
import '../../domain/cardio/cardio_activity.dart';
import '../../domain/model/records.dart';
import '../../l10n/formats.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_choices.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/number_kind.dart';
import '../../widgets/number_stepper.dart';
import '../history/history_texts.dart';
import '../workout/parts/workout_texts.dart';
import '../workout/workout_done_page.dart';

/// Picture 2.8: activity, time and, if known, the distance. With the id of an
/// entry it corrects that one; this has no picture of its own.
class CardioPage extends StatefulWidget {
  const CardioPage({super.key});

  @override
  State<CardioPage> createState() => _CardioPageState();
}

class _CardioPageState extends State<CardioPage> {
  /// One day.
  static const _mostMinutes = 24 * 60;

  /// 999 km.
  static const _mostMetres = 999000;

  late final AppServices _services = context.services;
  late final _store = CardioStore(_services.database, now: _services.now);

  /// Null until the values of last time are read.
  Map<CardioActivity, CardioEntry>? _newest;
  CardioEntry? _old;
  var _started = false;
  var _failed = false;
  var _gone = false;
  var _busy = false;

  var _activity = CardioActivity.running;

  /// Null while the time is empty; then nothing can be saved.
  int? _seconds = firstCardioSeconds;
  int? _metres;

  /// Whether the numbers are the user's own by now, so that another activity
  /// does not replace them.
  var _isTyped = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    unawaited(_read(AppRoute.argumentOf<String?>(context)));
  }

  Future<void> _read(String? id) async {
    try {
      final newest = await _store.newest();
      final old = id == null ? null : await _store.read(id);
      if (!mounted) return;
      setState(() {
        _newest = newest;
        _old = old;
        _gone = id != null && old == null;
        _isTyped = old != null;
        if (old ?? newest.values.firstOrNull case final entry?) {
          _activity = CardioActivity.of(entry.activity);
          _take(entry);
        }
      });
    } catch (error, trace) {
      reportToConsole(error, trace);
      if (mounted) setState(() => _failed = true);
    }
  }

  void _take(CardioEntry entry) {
    _seconds = entry.durationSeconds;
    _metres = entry.distanceMetres;
  }

  void _choose(CardioActivity activity) => setState(() {
    if (activity == _activity) return;
    _activity = activity;
    if (_isTyped) return;
    if (_newest![activity] case final entry?) {
      _take(entry);
    } else {
      // How far somebody runs says nothing about how far they swim.
      _metres = null;
    }
  });

  void _set(VoidCallback change) => setState(() {
    change();
    _isTyped = true;
  });

  /// Closes the page after [action], which gives the message and its undo.
  Future<void> _close(
    Future<(String, Future<void> Function())> Function(AppLocalizations texts)
    action,
  ) async {
    if (_busy) return;
    _busy = true;
    final app = Navigator.of(context).context;
    final texts = AppLocalizations.of(context);
    void failed(Object error, StackTrace trace) {
      reportToConsole(error, trace);
      if (app.mounted) showNotice(app, texts.cardioNotSaved);
    }

    try {
      final (text, undo) = await action(texts);
      if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
        Navigator.pop(context);
      }
      if (!app.mounted) return;
      showNotice(
        app,
        text,
        onUndo: () => unawaited(undo().onError<Object>(failed)),
      );
    } catch (error, trace) {
      failed(error, trace);
    } finally {
      _busy = false;
    }
  }

  Future<(String, Future<void> Function())> _save(
    AppLocalizations texts,
  ) async {
    final formats = Formats.of(context);
    final name = texts.cardioName(_activity);
    final old = _old;
    final seconds = _seconds!;
    if (old == null) {
      final id = await _store.add(
        activity: _activity,
        seconds: seconds,
        metres: _metres,
      );
      final entry = (await _store.read(id))!;
      return (
        texts.cardioSaved(name, texts.cardioContent(entry, formats)),
        () => _store.remove(id),
      );
    }
    final isStored = await _store.change(
      old.id,
      // An activity this version does not know keeps its name.
      activity: CardioActivity.of(old.activity) == _activity
          ? old.activity
          : _activity.stored,
      seconds: seconds,
      metres: _metres,
    );
    if (!isStored) throw StateError('The entry is gone');
    return (
      texts.historyChanged(name),
      () => _store.change(
        old.id,
        activity: old.activity,
        seconds: old.durationSeconds,
        metres: old.distanceMetres,
      ),
    );
  }

  Future<(String, Future<void> Function())> _remove(
    AppLocalizations texts,
  ) async {
    final old = _old!;
    final text = texts.historyInBin(
      texts.cardioName(CardioActivity.of(old.activity)),
      dayOf(context, old.when, now: _services.now()),
    );
    await _store.remove(old.id);
    return (text, () => _store.restore(old.id));
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    if (_failed) return workoutCantLoad(context);
    if (_newest == null || _gone) {
      return AppPage(
        title: texts.cardioTitle,
        children: [if (_gone) Text(texts.cardioGone, style: context.text.lead)],
      );
    }
    final old = _old;
    return AppPage(
      title: texts.cardioTitle,
      sub: old == null
          ? null
          : texts.historyDate(
              Formats.of(context).weekday(DateTime.parse(old.when.day)),
              dayOf(context, old.when, now: _services.now()),
            ),
      spread: true,
      spreadFromTop: true,
      footer: [
        AppButton.primary(
          old == null ? texts.commonSave : texts.workoutSaveChange,
          onPressed: _seconds == null ? null : () => unawaited(_close(_save)),
        ),
        if (old != null) ...[
          AppButton.secondary(
            texts.plansToBin,
            icon: AppIcons.bin,
            danger: true,
            onPressed: () => unawaited(_close(_remove)),
          ),
          Text(
            texts.historyBinNoteCardio,
            textAlign: TextAlign.center,
            style: context.text.sub,
          ),
        ],
      ],
      children: [
        AppChips(
          children: [
            for (final it in CardioActivity.values)
              AppChip(
                it == CardioActivity.other
                    ? texts.cardioOther
                    : texts.cardioName(it),
                chosen: it == _activity,
                onTap: () => _choose(it),
              ),
          ],
        ),
        NumberStepper(
          label: texts.cardioTime,
          value: _seconds == null ? null : _seconds! ~/ 60,
          unit: texts.plansMinutes,
          min: 1,
          max: _mostMinutes,
          onChanged: (minutes) => _set(() => _seconds = minutes * 60),
          onCleared: () => _set(() => _seconds = null),
        ),
        NumberStepper(
          label: texts.cardioDistance,
          value: _metres,
          kind: const NumberKind.decimal(3),
          step: _activity.metresPerTap,
          max: _mostMetres,
          unit: 'km',
          onChanged: (metres) => _set(() => _metres = metres),
          onCleared: () => _set(() => _metres = null),
        ),
        Text(
          texts.cardioDistanceEmpty,
          textAlign: TextAlign.center,
          style: context.text.bodyMuted,
        ),
      ],
    );
  }
}
