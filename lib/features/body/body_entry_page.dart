// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/body/body_store.dart';
import '../../data/new_id.dart';
import '../../domain/body/body_measure.dart';
import '../../domain/model/choices.dart';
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
import '../plans/list/name_page.dart';
import '../plans/list/plan_actions.dart' show openPlanPage;
import '../workout/parts/workout_texts.dart';
import 'body_texts.dart';

/// Picture 4.8: everything that was measured at one time. With the id of an
/// entry it corrects that one; this has no picture of its own, and neither has
/// the row that changes the day.
class BodyEntryPage extends StatefulWidget {
  const BodyEntryPage({super.key});

  @override
  State<BodyEntryPage> createState() => _BodyEntryPageState();
}

/// One body part on the page.
final class _Field {
  _Field(this.part, {this.last, String text = ''})
    : text = TextEditingController(text: text) {
    focus.addListener(() {
      // Typing replaces the old number.
      if (focus.hasFocus) {
        this.text.selection = TextSelection(
          baseOffset: 0,
          extentOffset: this.text.text.length,
        );
      }
    });
  }

  final BodyPart part;

  /// The newest value so far. It is only shown and never stored again by
  /// itself, because nobody measured it today.
  final int? last;
  final TextEditingController text;
  final focus = FocusNode();
  var isWrong = false;

  bool get isEmpty => text.text.isEmpty;

  void dispose() {
    text.dispose();
    focus.dispose();
  }
}

class _BodyEntryPageState extends State<BodyEntryPage> {
  late final AppServices _services = context.services;
  late final _store = BodyStore(_services.database, now: _services.now);

  final _fields = <_Field>[];

  /// The user's own body parts, also those that have no field now.
  var _own = <BodyPart>[];

  var _started = false;
  var _isRead = false;
  var _failed = false;
  var _busy = false;

  /// "Save" was tapped with nothing in any field.
  var _isEmpty = false;

  /// The entry that is corrected.
  Measurement? _old;

  /// Null for today, also when midnight passes before "Save".
  String? _day;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    unawaited(_read(AppRoute.argumentOf<String?>(context)));
  }

  @override
  void dispose() {
    for (final it in _fields) {
      it.dispose();
    }
    super.dispose();
  }

  Future<void> _read(String? id) async {
    try {
      if (id == null) {
        final histories = {
          for (final it in await _store.histories()) it.part.id: it,
        };
        final own = await _store.ownParts();
        if (!mounted) return;
        setState(() {
          _isRead = true;
          _own = own;
          for (final part in [
            for (final it in BodyMeasure.values) it.part,
            for (final it in own)
              if (histories.containsKey(it.id)) it,
          ]) {
            _fields.add(
              _Field(part, last: histories[part.id]?.entries.first.value),
            );
          }
        });
      } else {
        final found = await _store.read(id);
        if (!mounted) return;
        setState(() {
          _isRead = true;
          if (found case (final part, final entry)) {
            _old = entry;
            _day = entry.when.day;
            _fields.add(
              _Field(
                part,
                text: Formats.of(context)
                    .decimal(entry.value, decimals: part.unit.decimals),
              ),
            );
          }
        });
      }
    } catch (error, trace) {
      reportToConsole(error, trace);
      if (mounted) setState(() => _failed = true);
    }
  }

  /// "Add another body part". It is stored together with its first entry.
  Future<void> _addPart() async {
    final texts = AppLocalizations.of(context);
    final name = await openPlanPage<String>(
      context,
      NamePage(
        title: texts.bodyAddPart,
        button: texts.bodyAddPartNow,
        extra: Text(texts.bodyAddPartText, style: context.text.bodyMuted),
        onSave: (context, name) async => Navigator.pop(context, name),
      ),
    );
    if (name == null || !mounted) return;
    bool isIt(BodyPart part) =>
        texts.bodyPartName(part).toLowerCase() == name.toLowerCase();
    var field = _fields.where((it) => isIt(it.part)).firstOrNull;
    if (field == null) {
      final positions = [
        BodyMeasure.values.length - 1,
        for (final it in _own) it.position,
      ];
      final known = _own.where(isIt).firstOrNull;
      final part =
          known ??
          BodyPart(
            id: newId(),
            ownName: name,
            unit: BodyUnit.millimetres,
            position: positions.reduce(max) + 1,
          );
      setState(() {
        if (known == null) _own.add(part);
        _fields.add(field = _Field(part));
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) field!.focus.requestFocus();
    });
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
    final values = <(BodyPart, int)>[];
    setState(() {
      for (final it in _fields) {
        final value = it.part.valueFrom(it.text.text);
        // When an entry is corrected, its one field can't be left empty.
        it.isWrong = value == null && (_old != null || !it.isEmpty);
        if (value != null) values.add((it.part, value));
      }
      _isEmpty = _old == null && _fields.every((it) => it.isEmpty);
    });
    final wrong = _isEmpty
        ? _fields.first
        : _fields.where((it) => it.isWrong).firstOrNull;
    if (wrong != null) {
      // Far down on the page it would not be seen.
      wrong.focus.requestFocus();
      return;
    }
    unawaited(_close((texts) => _stored(texts, values)));
  }

  Future<(String, Future<void> Function())> _stored(
    AppLocalizations texts,
    List<(BodyPart, int)> values,
  ) async {
    final formats = Formats.of(context);
    final now = _services.now();
    final old = _old;
    final when = measuredOn(_day ?? now.day, now: now, before: old?.when);
    final (part, value) = values.first;
    if (old == null) {
      final ids = await _store.add(values, when: when);
      return (
        texts.bodySaved(
          values.length == 1
              ? texts.bodyValueOf(part.unit, value, formats)
              : texts.dataMeasurements(values.length),
        ),
        () => _store.remove(ids),
      );
    }
    if (!await _store.change(old.id, value, when: when)) {
      throw StateError('The entry is gone');
    }
    return (
      texts.historyChanged(texts.bodyPartName(part)),
      () => _store.change(old.id, old.value, when: old.when),
    );
  }

  Future<(String, Future<void> Function())> _remove(
    AppLocalizations texts,
  ) async {
    final old = _old!;
    final text = texts.historyInBin(
      texts.bodyValueOf(
        _fields.single.part.unit,
        old.value,
        Formats.of(context),
      ),
      dayOf(context, old.when, now: _services.now()),
    );
    await _store.remove([old.id]);
    return (text, () => _store.restore([old.id]));
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final now = _services.now();
    if (_fields.isEmpty) {
      return AppPage(
        title: '',
        children: [
          if (_failed) Text(texts.bodyCantLoad, style: context.text.lead),
          if (_isRead) Text(texts.cardioGone, style: context.text.lead),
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
        for (final (index, it) in _fields.indexed)
          AppTextField(
            key: ValueKey(it.part.id),
            label: texts.bodyFieldName(it.part),
            hint: switch (it.last) {
              null when old != null => null,
              null => texts.bodyMayBeEmpty,
              final last => texts.bodyLastTime(
                formats.decimal(last, decimals: it.part.unit.decimals),
              ),
            },
            controller: it.text,
            focusNode: it.focus,
            autofocus: old == null && index == 0,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[0-9.,]')),
            ],
            maxLength: 8,
            textInputAction: it == _fields.last
                ? TextInputAction.done
                : TextInputAction.next,
            error: it.isWrong
                ? _wrong(texts, formats, it.part)
                : _isEmpty && index == 0
                ? texts.bodyAllEmpty
                : null,
            onChanged: (_) {
              if (it.isWrong || _isEmpty) {
                setState(() => it.isWrong = _isEmpty = false);
              }
            },
            onSubmitted: it == _fields.last ? (_) => _save() : null,
          ),
        if (old == null)
          AppButton.quiet(
            texts.bodyAddPart,
            accent: true,
            onPressed: () => unawaited(_addPart()),
          ),
        AppRow(
          title: texts.bodyDay,
          sub: bodyDayOf(context, day, now: now),
          onTap: () => unawaited(_chooseDay()),
        ),
      ],
    );
  }

  static String _wrong(AppLocalizations texts, Formats formats, BodyPart part) {
    final BodyPart(:least, :most, unit: BodyUnit(:one, :decimals)) = part;
    // Half a kilo, centimetre or percent more shows how a fraction is written.
    final example = switch (BodyMeasure.of(part.id)) {
      BodyMeasure.weight => 80,
      BodyMeasure.bodyFat => 20,
      BodyMeasure.muscleMass => 35,
      BodyMeasure.waist => 85,
      BodyMeasure.upperArm || null => 35,
    };
    return texts.bodyWrongNumber(
      least ~/ one,
      most ~/ one,
      formats.decimal(example * one + one ~/ 2, decimals: decimals),
    );
  }
}
