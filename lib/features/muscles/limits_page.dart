// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../app/stored.dart';
import '../../app/theme.dart';
import '../../data/muscles/limits_store.dart';
import '../../domain/muscles/set_limits.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/number_stepper.dart';
import '../plans/list/plan_actions.dart';

/// Picture 3.5: from how many sets a week it is enough, and above how many a
/// lot. The words follow `docs/MUSCLE_RULES.md`: both numbers themselves are
/// still "enough".
class LimitsPage extends StatelessWidget {
  const LimitsPage({super.key});

  @override
  Widget build(BuildContext context) => Stored(
    read: (services) async => (await services.database.muscleLimits()).forAll,
    onError: (context) => AppPage(
      title: AppLocalizations.of(context).musclesLimits,
      children: [
        Text(
          AppLocalizations.of(context).musclesNotRead,
          style: context.text.bodyMuted,
        ),
      ],
    ),
    builder: (context, limits) => limits == null
        ? AppPage(
            title: AppLocalizations.of(context).musclesLimits,
            children: const [],
          )
        : _Limits(limits),
  );
}

/// As on the other pages with numbers, "Save" stores them, and so does going
/// back, which then offers "Undo". Numbers that don't fit together are never
/// stored.
class _Limits extends StatefulWidget {
  const _Limits(this.opened);

  final SetLimits opened;

  /// Two digits are plenty. Our own choice.
  static const most = 99;

  @override
  State<_Limits> createState() => _LimitsState();
}

class _LimitsState extends State<_Limits> {
  late final _opened = widget.opened;

  /// Null while the field is empty.
  late int? _from = _opened.enoughFrom;
  late int? _upTo = _opened.enoughUpTo;
  var _leaving = false;

  SetLimits? get _limits => switch ((_from, _upTo)) {
    (final from?, final upTo?) => SetLimits.of(
      enoughFrom: from,
      enoughUpTo: upTo,
    ),
    _ => null,
  };

  Future<void> _save() => _leave(() async {
    final limits = _limits!;
    final database = context.services.database;
    return changePlans(context, (_) => database.setMuscleLimits(limits));
  });

  Future<void> _goBack() => _leave(() async {
    final texts = AppLocalizations.of(context);
    final limits = _limits;
    if (limits == null) {
      showNotice(
        context,
        texts.musclesLimitsKept(_opened.enoughFrom, _opened.enoughUpTo),
      );
      return true;
    }
    // "Undo" may come when the page is long closed.
    final database = context.services.database;
    return changePlansWithUndo(context, (_) async {
      await database.setMuscleLimits(limits);
      return (
        texts.musclesLimitsChanged(limits.enoughFrom, limits.enoughUpTo),
        () => database.setMuscleLimits(_opened),
      );
    });
  });

  Future<void> _leave(Future<bool> Function() store) async {
    if (_leaving) return;
    _leaving = true;
    try {
      if (await store() && mounted && isStillOpen(context)) {
        Navigator.pop(context);
      }
    } finally {
      _leaving = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    const standard = SetLimits.standard;
    final problem = switch ((_from, _upTo)) {
      (final from?, final upTo?) =>
        _limits == null ? texts.musclesLimitsClash(from, upTo) : null,
      _ => texts.musclesLimitsMissing,
    };
    return PopScope<Object?>(
      canPop: _limits == _opened,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack().ignore();
      },
      child: AppPage(
        title: texts.musclesLimits,
        spread: true,
        spreadFromTop: true,
        footer: [
          AppButton.primary(
            texts.commonSave,
            onPressed: problem == null ? _save : null,
          ),
          AppButton.quiet(
            texts.musclesLimitsBack(standard.enoughFrom, standard.enoughUpTo),
            onPressed: _limits == standard
                ? null
                : () => setState(() {
                    _from = standard.enoughFrom;
                    _upTo = standard.enoughUpTo;
                  }),
          ),
        ],
        children: [
          Text(
            texts.musclesLimitsLead(standard.enoughFrom, standard.enoughUpTo),
            style: context.text.bodyMuted,
          ),
          _stepper(
            texts.musclesEnoughFrom,
            _from,
            (value) => setState(() => _from = value),
          ),
          _stepper(
            texts.musclesLotAbove,
            _upTo,
            (value) => setState(() => _upTo = value),
          ),
          if (problem != null)
            Semantics(
              liveRegion: true,
              child: Text(
                problem,
                style: context.text.body.copyWith(
                  color: context.colors.warning,
                ),
              ),
            ),
          AppBox(
            gap: 4,
            children: [
              Text(texts.musclesLotMeaning, style: context.text.sectionTitle),
              Text(texts.musclesLotMeaningText, style: context.text.bodyMuted),
            ],
          ),
        ],
      ),
    );
  }

  Widget _stepper(String label, int? value, ValueChanged<int?> onChanged) =>
      NumberStepper(
        key: ValueKey(label),
        label: label,
        value: value,
        min: 1,
        max: _Limits.most,
        unit: AppLocalizations.of(context).musclesLimitUnit(value ?? 0),
        onChanged: onChanged,
        onCleared: () => onChanged(null),
      );
}
