// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/export_job.dart';
import '../../app/services.dart';
import '../../app/theme.dart';
import '../../data/export/export_file.dart';
import '../../l10n/formats.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../platform/files/save_window.dart';
import '../../widgets/app_box.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_messages.dart';
import '../../widgets/app_page.dart';
import '../../widgets/app_row.dart';
import '../../widgets/fit_text.dart';

/// Picture 6.7.
class ExportPage extends StatefulWidget {
  const ExportPage({super.key});

  @override
  State<ExportPage> createState() => _ExportPageState();
}

class _ExportPageState extends State<ExportPage> {
  late final AppServices _services = context.services;
  late final StreamSubscription<void> _changes;
  final _resultKey = GlobalKey();
  ExportCounts? _counts;
  ExportResult? _result;
  var _reading = 0;

  @override
  void initState() {
    super.initState();
    _changes = _services.database.changes.listen((_) {
      if (_result?.isThere ?? false) {
        setState(() => _result = _result!.outdated);
      }
      unawaited(_count());
    });
    unawaited(_count());
  }

  @override
  void dispose() {
    unawaited(_changes.cancel());
    super.dispose();
  }

  Future<void> _count() async {
    final reading = ++_reading;
    final ExportCounts counts;
    try {
      counts = await _services.database.readTogetherBeside(countForExport);
    } catch (error, trace) {
      // The page works without the numbers, and saving says what is wrong.
      FlutterError.reportError(
        FlutterErrorDetails(exception: error.runtimeType, stack: trace),
      );
      return;
    }
    if (mounted && reading == _reading) setState(() => _counts = counts);
  }

  Future<void> _save() async {
    final app = Navigator.of(context).context;
    setState(() => _result = null);
    final result = await _services.export.run(
      language: Localizations.localeOf(context).languageCode,
      isStillWanted: () => mounted,
    );
    if (result == null) return;
    if (!mounted) {
      // The user went on to another page while the file was being copied.
      if (app.mounted) {
        final (title, text) = _words(AppLocalizations.of(app), result);
        showNotice(app, '$title. $text');
      }
      return;
    }
    setState(() {
      _result = result;
      // What the file holds. If something was stored since, what is there now
      // comes right after.
      _counts = result.counts ?? _counts;
    });
    if (result.isOutdated) unawaited(_count());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = _resultKey.currentContext;
      if (box != null) unawaited(Scrollable.ensureVisible(box));
    });
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final counts = _counts;
    final result = _result;
    return ListenableBuilder(
      listenable: _services.export,
      builder: (context, _) {
        final isRunning = _services.export.isRunning;
        return AppPage(
          title: texts.dataTitle,
          bottom: [
            AppBox(
              children: [
                Text(texts.dataNoPassword, style: context.text.sectionTitle),
                Text(texts.dataNoPasswordText, style: context.text.body),
              ],
            ),
            if (result != null)
              _ResultBox(result, key: _resultKey)
            else
              // The box above stands in the middle of the free room, as in the
              // picture; the result comes here.
              const SizedBox(height: 90),
          ],
          footer: [
            AppButton.primary(
              isRunning ? texts.dataSaving : texts.dataSave,
              onPressed: isRunning ? null : () => unawaited(_save()),
            ),
          ],
          children: [
            Semantics(
              header: true,
              child: FitText(
                texts.dataHeadline,
                style: context.text.tabTitle.copyWith(height: 1.15),
              ),
            ),
            Text(
              texts.dataWhat,
              style: context.text.bodyMuted.copyWith(fontSize: 17),
            ),
            Column(
              spacing: AppSizes.gap,
              children: [
                AppRow(
                  title: texts.dataPlans,
                  sub: switch (counts?.plans) {
                    null => '',
                    0 => texts.dataNone,
                    final count => texts.dataNumber(count),
                  },
                ),
                AppRow(
                  title: texts.dataWorkouts,
                  sub: switch (counts) {
                    null => '',
                    ExportCounts(:final workouts, :final firstWorkoutDay?) =>
                      texts.dataWorkoutsSince(
                        workouts,
                        Formats.of(context)
                            .monthAndYear(DateTime.parse(firstWorkoutDay)),
                      ),
                    _ => texts.dataNone,
                  },
                ),
                AppRow(
                  title: texts.dataBody,
                  sub: counts == null
                      ? ''
                      : texts.dataMeasurements(counts.measurements),
                  last: true,
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// Says what became of the file. A screen reader reads it out at once.
class _ResultBox extends StatelessWidget {
  const _ResultBox(this.result, {super.key});

  final ExportResult result;

  @override
  Widget build(BuildContext context) {
    final (title, text) = _words(AppLocalizations.of(context), result);
    final isThere = result.isThere;
    final isBad = !isThere && result.outcome != ExportOutcome.cancelled;
    return Semantics(
      container: true,
      liveRegion: true,
      child: AppBox(
        children: [
          Text(
            title,
            style: isBad
                ? context.text.sectionTitle.copyWith(
                    color: context.colors.warning,
                  )
                : context.text.sectionTitle,
          ),
          if (isThere && result.name != null)
            FitText(result.name!, style: context.text.label),
          Text(text, style: context.text.body),
        ],
      ),
    );
  }
}

(String, String) _words(AppLocalizations texts, ExportResult result) {
  final (title, text) = switch (result.outcome) {
    ExportOutcome.saved => (
      texts.dataSaved,
      result.isOutdated ? texts.dataOutdatedText : texts.dataSavedText,
    ),
    ExportOutcome.notChecked => (
      texts.dataNotChecked,
      texts.dataNotCheckedText,
    ),
    ExportOutcome.cancelled => (texts.dataNotSaved, texts.dataCancelledText),
    ExportOutcome.placeFull => (texts.dataNotSaved, texts.dataFullText),
    ExportOutcome.failed => (texts.dataNotSaved, texts.dataFailedText),
    ExportOutcome.noWindow => (texts.dataNotSaved, texts.dataNoWindowText),
    ExportOutcome.taken => (texts.dataNotSaved, texts.dataTakenText),
    ExportOutcome.phoneFull => (texts.dataNotSaved, texts.dataPhoneFullText),
    ExportOutcome.notMade => (texts.dataNotSaved, texts.dataNotMadeText),
  };
  return (
    title,
    [
      text,
      if (result.isLeftBehind) texts.dataLeftBehind,
      ...switch (result.olderFile) {
        OlderFile.kept => [texts.dataOlderKept],
        OlderFile.lost => [texts.dataOlderLost],
        OlderFile.notChecked => [texts.dataOlderNotChecked],
        null => const <String>[],
      },
    ].join(' '),
  );
}
