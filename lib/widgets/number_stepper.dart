// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import '../l10n/formats.dart';
import '../l10n/generated/app_localizations.dart';
import 'app_icon.dart';
import 'fit_text.dart';
import 'number_kind.dart';

/// A number with a minus and a plus button. Holding a button repeats it, and a
/// tap on the number opens the keyboard. It never goes below zero.
///
/// It shows what it is given: the page keeps the number and passes it back in
/// after [onChanged].
class NumberStepper extends StatefulWidget {
  const NumberStepper({
    required this.label,
    required this.value,
    required this.onChanged,
    this.kind = const NumberKind.whole(),
    this.step = 1,
    this.min = 0,
    this.max = 999999,
    this.unit,
    this.spokenLabel,
    this.onCleared,
    this.focusNode,
    super.key,
  }) : assert(min >= 0 && min <= max && step > 0);

  final String label;

  /// For a screen reader, where the page shows the same [label] several times.
  final String? spokenLabel;

  /// In the smallest unit, see [NumberKind]. Null shows an empty place, which
  /// needs [onCleared].
  final int? value;
  final ValueChanged<int> onChanged;
  final NumberKind kind;

  /// What one tap adds or takes away.
  final int step;

  /// The buttons stop here. A typed number above it is not taken, one below it
  /// counts as none, see [onCleared].
  final int min;
  final int max;
  final String? unit;

  /// Set this if the number may be empty, for good or until the user types one.
  final VoidCallback? onCleared;

  /// For a page that opens the keyboard itself. The page disposes it.
  final FocusNode? focusNode;

  @override
  State<NumberStepper> createState() => _NumberStepperState();
}

class _NumberStepperState extends State<NumberStepper> {
  final _controller = TextEditingController();
  late final _focus = widget.focusNode ?? FocusNode();
  Timer? _repeat;
  var _repeats = 0;

  Formats get _formats => Formats.of(context);

  String get _shown => switch (widget.value) {
    final value? => widget.kind.format(value, _formats),
    null => '',
  };

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Also when the language changes: comma or point.
    if (!_focus.hasFocus) _controller.text = _shown;
  }

  @override
  void didUpdateWidget(NumberStepper old) {
    super.didUpdateWidget(old);
    // While typing "82," the text stays as it is; it already means 82. So does
    // an empty field or a number that is too small, whatever else on the page
    // changes: only a new number from the page replaces it.
    if (!_focus.hasFocus ||
        widget.value != old.value && _meant(_controller.text) != widget.value) {
      _setText(_shown);
    }
  }

  void _setText(String text) {
    if (text == _controller.text) return;
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _onFocus() {
    if (_focus.hasFocus) {
      // Typing replaces the old number.
      _controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _controller.text.length,
      );
    } else {
      _setText(_shown);
    }
  }

  /// The number [text] stands for; null if there is none or it is too small.
  int? _meant(String text) {
    final value = widget.kind.parse(text);
    return value == null || value < widget.min ? null : value;
  }

  void _typed(String text) {
    final value = _meant(text);
    if (value == widget.value) return;
    if (value == null) {
      widget.onCleared?.call();
    } else if (value <= widget.max) {
      widget.onChanged(value);
    }
  }

  bool _canMove(int direction) => switch (widget.value) {
    null => direction > 0,
    final value => direction > 0 ? value < widget.max : value > widget.min,
  };

  void _move(int direction) {
    if (!_canMove(direction)) return _stop();
    final next = (widget.value ?? 0) + direction * widget.step;
    // The keyboard would go on showing its own text.
    _focus.unfocus();
    widget.onChanged(next.clamp(widget.min, widget.max));
  }

  void _hold(int direction) {
    _stop();
    _repeats = 0;
    void again() {
      _move(direction);
      if (!mounted || !_canMove(direction)) return;
      _repeats++;
      _repeat = Timer(Duration(milliseconds: _repeats < 10 ? 120 : 50), again);
    }

    again();
  }

  void _stop() {
    _repeat?.cancel();
    _repeat = null;
  }

  @override
  void dispose() {
    _stop();
    _controller.dispose();
    _focus.removeListener(_onFocus);
    if (widget.focusNode == null) _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final spoken = widget.spokenLabel ?? widget.label;
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        ExcludeSemantics(
          // It can have the name of a plan in it.
          child: FitText(
            widget.label,
            textAlign: TextAlign.center,
            style: context.text.label.copyWith(color: context.colors.muted),
          ),
        ),
        Row(
          spacing: 8,
          children: [
            _button(AppIcons.minus, -1, texts.commonLess(spoken)),
            Expanded(child: LayoutBuilder(builder: _number)),
            _button(AppIcons.plus, 1, texts.commonMore(spoken)),
          ],
        ),
      ],
    );
  }

  Widget _button(AppIcons icon, int direction, String name) {
    final can = _canMove(direction);
    return Semantics(
      button: true,
      enabled: can,
      label: name,
      value: [_shown, ?widget.unit].join(' '),
      child: GestureDetector(
        excludeFromSemantics: true,
        onLongPressStart: can ? (_) => _hold(direction) : null,
        onLongPressEnd: (_) => _stop(),
        onLongPressCancel: _stop,
        child: Material(
          color: context.colors.soft,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: can ? () => _move(direction) : null,
            child: SizedBox.square(
              dimension: 68,
              child: Center(
                child: AppIcon(
                  icon,
                  size: 30,
                  color: can ? null : context.colors.muted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _number(BuildContext context, BoxConstraints constraints) {
    final scaler = MediaQuery.textScalerOf(context);
    final unit = widget.unit;
    var style = context.text.number;

    // Only the number that is there now has to fit; while typing it gets
    // smaller, never cut off.
    double width() {
      final painter = TextPainter(
        text: TextSpan(text: _controller.text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        style = context.text.number;
        // Room for the cursor.
        final share = (constraints.maxWidth - 6) / max(width(), 1);
        if (share < 1) {
          style = style.copyWith(fontSize: style.fontSize! * share * 0.98);
        }
        final unitStyle = context.text.unit;
        return Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 4,
          children: [
            IntrinsicWidth(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: AppSizes.touch),
                child: MergeSemantics(
                  child: Semantics(
                    label: [
                      widget.spokenLabel ?? widget.label,
                      ?unit,
                    ].join(', '),
                    child: TextField(
                      controller: _controller,
                      focusNode: _focus,
                      onChanged: _typed,
                      onSubmitted: (_) => _focus.unfocus(),
                      onTapOutside: (_) => _focus.unfocus(),
                      textAlign: TextAlign.center,
                      keyboardType: switch (widget.kind.hasMark) {
                        true => const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        false => TextInputType.number,
                      },
                      textInputAction: TextInputAction.done,
                      inputFormatters: [
                        TextInputFormatter.withFunction(_onlyNumbers),
                      ],
                      style: style,
                      decoration: InputDecoration.collapsed(
                        hintText: '–',
                        hintStyle: style.copyWith(color: context.colors.muted),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (unit != null)
              Padding(
                // Puts the unit on the line the number stands on.
                padding: EdgeInsets.only(
                  bottom: max(
                    0,
                    scaler.scale(style.fontSize!) *
                            (style.height! / 2 - 0.375) -
                        scaler.scale(unitStyle.fontSize!) *
                            (unitStyle.height! / 2 - 0.375),
                  ),
                ),
                child: ExcludeSemantics(
                  child: FitText(
                    unit,
                    textAlign: TextAlign.center,
                    style: unitStyle,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  /// Keys that would not give a number do nothing.
  TextEditingValue _onlyNumbers(TextEditingValue old, TextEditingValue next) {
    final text = next.text;
    if (text.isEmpty || widget.kind.isStart(text)) return next;
    final value = widget.kind.parse(text);
    return value == null || value > widget.max ? old : next;
  }
}
