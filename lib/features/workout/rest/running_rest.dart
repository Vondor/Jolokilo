// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/services.dart';
import '../../../app/theme.dart';
import '../../../domain/model/records.dart';
import '../../../domain/workout/times.dart';
import '../../../l10n/formats.dart';
import '../../../l10n/generated/app_localizations.dart';

/// Called once for every rest that starts with a set logged in the app. It is
/// already stored then.
///
/// M2.11 opens the rest page (2.3) and sets the signal here. Until then
/// [RunningRestLine] in the workout is all there is.
void onRestStarted(BuildContext context, RunningRest rest) {}

/// What is left of the rest, second by second, from its stored end.
class RunningRestLine extends StatefulWidget {
  const RunningRestLine(this.rest, {super.key});

  final RunningRest rest;

  @override
  State<RunningRestLine> createState() => _RunningRestLineState();
}

class _RunningRestLineState extends State<RunningRestLine> {
  late final Timer _seconds;

  @override
  void initState() {
    super.initState();
    _seconds = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _seconds.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final left = widget.rest.left(context.services.now().utc);
    if (left == Duration.zero) {
      return Text(
        texts.workoutRestOver,
        textAlign: TextAlign.center,
        style: context.text.sectionTitle,
      );
    }
    // A second that has begun still counts, so that it ends with 0:01.
    final seconds = (left.inMilliseconds / 1000).ceil();
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      children: [
        Text(texts.workoutRest, style: context.text.bodyMuted),
        Text(
          Formats.of(context).clock(seconds),
          style: context.text.boxTitle.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
