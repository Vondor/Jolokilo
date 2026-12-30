// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/body/body_store.dart';
import '../../domain/body/body_measure.dart';
import '../../domain/model/day.dart';
import '../../domain/model/records.dart';
import '../../l10n/formats.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import '../../widgets/app_text_field.dart';
import '../workout/parts/workout_texts.dart';
import 'body_texts.dart';

/// Picture 4.8, so far with the body weight only. With the id of an entry it
/// corrects that one; this has no picture of its own, and neither has the row
/// that changes the day.
class BodyEntryPage extends StatefulWidget {
  const BodyEntryPage({super.key});

  @override
  State<BodyEntryPage> createState() => _BodyEntryPageState();
}

class _BodyEntryPageState extends State<BodyEntryPage> {
  late final AppServices _services = context.services;
  late final _store = BodyStore(_services.database, now: _services.now);

  final _weight = TextEditingController();
  final _focus = FocusNode();

  var _started = false;
  var _isRead = false;
  var _failed = false;
  var _gone = false;
  var _busy = false;
  var _isWrong = false;

  /// The entry that is corrected.
  Measurement? _old;

  /// Null for today, also when midnight passes before "Save".
  String? _day;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      // Typing replaces the old number.
      if (_focus.hasFocus) {
        _weight.selection = TextSelection(
          baseOffset: 0,
          extentOffset: _weight.text.length,
        );
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    unawaited(_read(AppRoute.argumentOf<String?>(context)));
  }

  @override
  void dispose() {
    _weight.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _read(String? id) async {
    try {
      final entry = id == null
          ? await _store.newest(BodyMeasure.weight)
          : await _store.read(id);
      if (!mounted) return;
      setState(() {
        _isRead = true;
        _gone = id != null && entry == null;
        if (entry != null) {
          _weight.text = Formats.of(context).decimal(entry.value, decimals: 3);
        }
        if (id != null) {
          _old = entry;
          _day = entry?.when.day;
        }
      });
    } catch (error, trace) {
      reportToConsole(error, trace);
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _chooseDay() async {
    final colors = context.colors;
    final now = DateTime.parse(_services.now().day);
    final chosen = DateTime.parse(_day ?? _services.now().day);
    final first = DateTime(1950);
    // An entry from while the clock of the phone was wrong can lie outside.
    final picked = await showDatePicker(
      context: context,
      initialDate: chosen,
      firstDate: chosen.isBefore(first) ? chosen : first,
      lastDate: chosen.isAfter(now) ? chosen : now,
      currentDate: now,
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          datePickerTheme: DatePickerThemeData(
            backgroundColor: colors.background,
            shape: Theme.of(context).dialogTheme.shape,
          ),
        ),
        // Seven days side by side: larger, the 29 would be cut to a 2. 1.3
        // fits a phone 360 wide, a narrower one gets less.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: (MediaQuery.widthOf(context) / 360 * 1.3).clamp(
            1,
            1.3,
          ),
          child: child!,
        ),
      ),
    );
    if (picked == null || !mounted) return;
    final day = dayWritten(picked);
    setState(() => _day = day == _services.now().day ? null : day);
  }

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
      if (app.mounted) showNotice(app, texts.plansNotSaved);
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

  void _save() {
    final grams = bodyGramsFrom(_weight.text);
    setState(() => _isWrong = grams == null);
    if (grams == null) return;
    unawaited(_close((texts) => _stored(texts, grams)));
  }

  Future<(String, Future<void> Function())> _stored(
    AppLocalizations texts,
    int grams,
  ) async {
    final formats = Formats.of(context);
    final now = _services.now();
    final old = _old;
    final when = measuredOn(_day ?? now.day, now: now, before: old?.when);
    if (old == null) {
      final id = await _store.addWeight(grams, when: when);
      return (
        texts.bodySaved(texts.bodyWeightOf(grams, formats)),
        () => _store.remove(id),
      );
    }
    if (!await _store.changeWeight(old.id, grams, when: when)) {
      throw StateError('The entry is gone');
    }
    return (
      texts.historyChanged(texts.bodyWeight),
      () => _store.changeWeight(old.id, old.value, when: old.when),
    );
  }

  Future<(String, Future<void> Function())> _remove(
    AppLocalizations texts,
  ) async {
    final old = _old!;
    final text = texts.historyInBin(
      texts.bodyWeightOf(old.value, Formats.of(context)),
      dayOf(context, old.when, now: _services.now()),
    );
    await _store.remove(old.id);
    return (text, () => _store.restore(old.id));
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final now = _services.now();
    if (!_isRead || _gone) {
      return AppPage(
        title: texts.bodyWeight,
        children: [
          if (_failed) Text(texts.bodyCantLoad, style: context.text.lead),
          if (_gone) Text(texts.cardioGone, style: context.text.lead),
        ],
      );
    }
    final formats = Formats.of(context);
    final old = _old;
    final day = _day ?? now.day;
    return AppPage(
      title: texts.bodyMeasured(switch (daysSince(day, today: now.day)) {
        0 => 'today',
        1 => 'yesterday',
        _ => 'other',
      }, dateOf(context, day, now: now)),
      footer: [
        AppButton.primary(
          old == null ? texts.commonSave : texts.workoutSaveChange,
          onPressed: _save,
        ),
        if (old != null) ...[
          AppButton.secondary(
            texts.plansToBin,
            icon: AppIcons.bin,
            danger: true,
            onPressed: () => unawaited(_close(_remove)),
          ),
          Text(
            texts.historyBinNote,
            textAlign: TextAlign.center,
            style: context.text.sub,
          ),
        ],
      ],
      children: [
        AppTextField(
          label: texts.bodyWeightInKilos,
          controller: _weight,
          focusNode: _focus,
          autofocus: old == null,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp('[0-9.,]')),
          ],
          maxLength: 8,
          textInputAction: TextInputAction.done,
          error: _isWrong
              ? texts.bodyWrongWeight(
                  leastBodyGrams ~/ 1000,
                  mostBodyGrams ~/ 1000,
                  formats.decimal(80500, decimals: 3),
                )
              : null,
          onChanged: (_) {
            if (_isWrong) setState(() => _isWrong = false);
          },
          onSubmitted: (_) => _save(),
        ),
        AppRow(
          title: texts.bodyDay,
          sub: bodyDayOf(context, day, now: now),
          onTap: () => unawaited(_chooseDay()),
        ),
      ],
    );
  }
}
