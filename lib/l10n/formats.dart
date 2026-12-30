// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart'
    show MaterialLocalizations, TimeOfDay;

/// Numbers and dates as the language of the app writes them. Whole numbers in
/// the smallest unit go in (grams, metres, seconds), text comes out; nothing
/// is rounded.
class Formats {
  const Formats(this.language);

  Formats.of(BuildContext context)
    : language = Localizations.localeOf(context).languageCode;

  final String language;

  /// The comma or point of this language.
  String get decimalMark =>
      NumberFormat.decimalPattern(language).symbols.DECIMAL_SEP;

  /// 82500 with 3 decimals is "82.5", in German and Polish "82,5".
  String decimal(int value, {required int decimals}) {
    final digits = value.abs().toString().padLeft(decimals + 1, '0');
    final split = digits.length - decimals;
    final rest = digits.substring(split).replaceFirst(RegExp(r'0+$'), '');
    return '${value < 0 ? '−' : ''}${digits.substring(0, split)}'
        '${rest.isEmpty ? '' : '$decimalMark$rest'}';
  }

  /// 90 is "1:30".
  String clock(int seconds) =>
      '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

  /// "24 Dec", "24. Dez.", "24 gru"
  String day(DateTime date) =>
      _day(language == 'de' ? 'd. MMM' : 'd MMM', date);

  /// "24 Dec 2026"
  String dayAndYear(DateTime date) =>
      _day(language == 'de' ? 'd. MMM y' : 'd MMM y', date);

  /// "October", as it stands after "since".
  ///
  /// `MMMM` alone would be read as the name of a format with the other Polish
  /// form, hence the space.
  String month(DateTime date) => _day(' MMMM', date).trim();

  /// "March 2023", as it stands after "since".
  String monthAndYear(DateTime date) => _day('MMMM y', date);

  /// "Thursday"
  String weekday(DateTime date) => _day('EEEE', date);

  /// "Thu", "Do", "czw"
  String weekdayShort(DateTime date) => _day('EEE', date).replaceAll('.', '');

  /// "December 2026" as a title. Polish has another form for it than after
  /// "since".
  String monthTitle(DateTime date) =>
      toBeginningOfSentenceCase(_day('LLLL y', date), language);

  String _day(String pattern, DateTime date) =>
      DateFormat(pattern, language).format(date);

  /// "18:42", or "6:42 PM" on an English phone that shows it that way.
  static String time(BuildContext context, DateTime date) =>
      MaterialLocalizations.of(context).formatTimeOfDay(
        TimeOfDay.fromDateTime(date),
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
      );
}
