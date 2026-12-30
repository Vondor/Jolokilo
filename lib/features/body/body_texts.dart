// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../domain/model/moment.dart';
import '../../l10n/formats.dart';
import '../../l10n/generated/app_localizations.dart';
import '../workout/parts/workout_texts.dart';

/// Words about body data that more than one page needs.
extension BodyTexts on AppLocalizations {
  /// "80.9 kg", which stays together in a sentence.
  String bodyWeightOf(int grams, Formats formats) =>
      bodyKilos(formats.decimal(grams, decimals: 3)).replaceAll(' ', '\u00a0');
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
