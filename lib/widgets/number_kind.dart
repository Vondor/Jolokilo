// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../l10n/formats.dart';

/// How the number between minus and plus is written and read. The number
/// itself is always whole, in the smallest unit: grams, metres, seconds.
sealed class NumberKind {
  const NumberKind();

  /// Sets, repetitions, minutes: "8".
  const factory NumberKind.whole() = _Whole;

  /// 82500 with 3 [decimals] is "82.5": grams shown as kilos, metres as
  /// kilometres.
  const factory NumberKind.decimal(int decimals) = _Decimal;

  /// Seconds as minutes and seconds: 90 is "1:30".
  const factory NumberKind.clock() = _Clock;

  String format(int value, Formats formats);

  /// The number a text means, with a comma or a point, or null if it means
  /// none. Never below zero, never rounded.
  int? parse(String text);

  /// Whether the text needs more than digits.
  bool get hasMark;
}

class _Whole extends NumberKind {
  const _Whole();

  @override
  String format(int value, Formats formats) =>
      formats.decimal(value, decimals: 0);

  @override
  int? parse(String text) =>
      RegExp(r'^\d{1,9}$').hasMatch(text) ? int.parse(text) : null;

  @override
  bool get hasMark => false;
}

class _Decimal extends NumberKind {
  const _Decimal(this.decimals);

  final int decimals;

  @override
  String format(int value, Formats formats) =>
      formats.decimal(value, decimals: decimals);

  @override
  int? parse(String text) {
    final match = RegExp(r'^(\d{0,9})(?:[.,](\d*))?$').firstMatch(text);
    if (match == null) return null;
    final whole = match[1]!;
    final rest = (match[2] ?? '').replaceFirst(RegExp(r'0+$'), '');
    if (whole.isEmpty && (match[2] ?? '').isEmpty) return null;
    if (rest.length > decimals) return null;
    return int.parse('$whole${rest.padRight(decimals, '0')}');
  }

  @override
  bool get hasMark => true;
}

class _Clock extends NumberKind {
  const _Clock();

  @override
  String format(int value, Formats formats) => formats.clock(value);

  /// "2" is two minutes, "2:30", "2,30" and "2.30" are two and a half, and so
  /// is "2,5", because one digit after a comma is a part of a minute.
  @override
  int? parse(String text) {
    final match = RegExp(r'^(\d{1,3})(?:([:.,])(\d{0,2}))?$').firstMatch(text);
    if (match == null) return null;
    final minutes = int.parse(match[1]!) * 60;
    final rest = match[3] ?? '';
    if (rest.isEmpty) return minutes;
    if (rest.length == 1 && match[2] != ':') {
      return minutes + int.parse(rest) * 6;
    }
    final seconds = int.parse(rest);
    return seconds < 60 ? minutes + seconds : null;
  }

  @override
  bool get hasMark => true;
}
