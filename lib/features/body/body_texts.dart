// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../domain/body/body_measure.dart';
import '../../domain/model/choices.dart';
import '../../domain/model/moment.dart';
import '../../domain/model/records.dart';
import '../../l10n/formats.dart';
import '../../l10n/generated/app_localizations.dart';
import '../workout/parts/workout_texts.dart';

/// Words about body data that more than one page needs.
extension BodyTexts on AppLocalizations {
  /// "Body weight", "Waist", or the name the user gave it.
  String bodyPartName(BodyPart part) => switch (BodyMeasure.of(part.id)) {
    BodyMeasure.weight => bodyWeight,
    BodyMeasure.bodyFat => bodyFat,
    BodyMeasure.muscleMass => bodyMuscleMass,
    BodyMeasure.waist => bodyWaist,
    BodyMeasure.upperArm => bodyUpperArm,
    null => part.ownName!,
  };

  /// Above a field: "Weight in kg".
  String bodyFieldName(BodyPart part) {
    final name = part.id == BodyMeasure.weight.id
        ? bodyWeightShort
        : bodyPartName(part);
    return switch (part.unit) {
      BodyUnit.grams => bodyInKilos(name),
      BodyUnit.millimetres => bodyInCentimetres(name),
      BodyUnit.hundredthPercent => bodyInPercent(name),
    };
  }

  /// "80.9 kg", "86 cm" or "17.5%", which stays together in a sentence.
  String bodyValueOf(BodyUnit unit, int value, Formats formats) {
    final number = formats.decimal(value, decimals: unit.decimals);
    return _together(switch (unit) {
      BodyUnit.grams => bodyKilos(number),
      BodyUnit.millimetres => bodyCentimetres(number),
      BodyUnit.hundredthPercent => bodyPercent(number),
    });
  }

  /// "3.3 kg less since October". From [first] to [last] nothing is judged,
  /// only counted.
  String bodyChangeSince(
    BodyUnit unit, {
    required Measurement first,
    required Measurement last,
    required Formats formats,
    required Moment now,
  }) {
    final difference = last.value - first.value;
    final amount = switch (unit) {
      // "2 % less" could also mean a share of what it was.
      BodyUnit.hundredthPercent => bodyPercentPoints(
        difference.abs() == unit.one ? 'one' : 'other',
        formats.decimal(difference.abs(), decimals: unit.decimals),
      ),
      _ => bodyValueOf(unit, difference.abs(), formats),
    };
    return bodyChange(
      difference < 0
          ? 'less'
          : difference > 0
          ? 'more'
          : 'other',
      _together(amount),
      _since(first.when.day, last.when.day, formats, now),
    );
  }

  /// The month is enough, unless both lie in the same one.
  static String _since(String first, String last, Formats formats, Moment now) {
    final from = DateTime.parse(first), to = DateTime.parse(last);
    final isThisYear = from.year == DateTime.parse(now.day).year;
    if (from.year == to.year && from.month == to.month) {
      return isThisYear ? formats.day(from) : formats.dayAndYear(from);
    }
    return isThisYear ? formats.month(from) : formats.monthAndYear(from);
  }

  static String _together(String text) => text.replaceAll(' ', '\u00a0');
}

/// "Today, 29 Dec", or "Monday, 21 Dec".
String bodyDayOf(BuildContext context, String day, {required Moment now}) {
  final texts = AppLocalizations.of(context);
  final date = dateOf(context, day, now: now);
  return day == now.day
      ? texts.bodyToday(date)
      : texts.historyDate(
          Formats.of(context).weekday(DateTime.parse(day)),
          date,
        );
}
