// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:jolokilo/app/theme.dart';
import 'package:jolokilo/l10n/formats.dart';
import 'package:jolokilo/l10n/generated/app_localizations.dart';
import 'package:jolokilo/widgets/app_box.dart';
import 'package:jolokilo/widgets/app_button.dart';
import 'package:jolokilo/widgets/app_choices.dart';
import 'package:jolokilo/widgets/app_icon.dart';
import 'package:jolokilo/widgets/app_messages.dart';
import 'package:jolokilo/widgets/app_page.dart';
import 'package:jolokilo/widgets/app_row.dart';
import 'package:jolokilo/widgets/app_switch.dart';
import 'package:jolokilo/widgets/app_text_field.dart';
import 'package:jolokilo/widgets/number_kind.dart';
import 'package:jolokilo/widgets/number_stepper.dart';
import 'package:material_ui/material_ui.dart';

/// Every shared part once, with the texts of the approved pictures, so that
/// the two can be laid side by side. Only for tests: its texts are not
/// translated.
class GalleryPage extends StatefulWidget {
  const GalleryPage({super.key});

  @override
  State<GalleryPage> createState() => _GalleryPageState();
}

class _GalleryPageState extends State<GalleryPage> {
  final _name = TextEditingController(text: '80.9');
  final _empty = TextEditingController();
  final _search = TextEditingController();
  var _weight = 82500;
  var _rest = 120;
  var _limit = 10;
  int? _distance;
  var _on = true;
  var _tab = 0;
  var _chip = 0;
  var _choice = 0;

  @override
  void dispose() {
    _name.dispose();
    _empty.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _ask() async {
    final yes = await askFirst(
      context,
      title: 'Move “Push” to the bin?',
      text: 'You can bring it back for 4 weeks. Your past workouts stay.',
      yes: 'Move to the bin',
      danger: true,
    );
    if (yes && mounted) {
      showNotice(context, '“Push” is in the bin.', onUndo: () {});
    }
  }

  Future<void> _sheet() => showAppSheet<void>(
    context,
    title: 'New folder',
    children: (context) => [
      AppTextField(label: 'Name', controller: _empty),
      AppButton.primary('Save', onPressed: () => Navigator.pop(context)),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    final formats = Formats.of(context);
    final texts = AppLocalizations.of(context);
    return AppPage(
      title: 'Bench press',
      sub: 'Push, exercise 1 of 5',
      actions: [
        AppIconButton(AppIcons.bin, label: 'Remove', onPressed: _ask),
        AppIconButton(AppIcons.more, label: 'More', onPressed: _sheet),
      ],
      footer: [
        AppButton.primary(
          'Same again: 80 kg × 8',
          size: AppButtonSize.huge,
          onPressed: () {},
        ),
        AppButton.secondary('Change the numbers', onPressed: () {}),
      ],
      bottom: [Text('At the lower end', style: text.bodyMuted)],
      children: [
        AppBox.strong(
          builder: (context) => [
            Text('Next in Push Pull Legs', style: context.text.body),
            Text('Push', style: context.text.hero),
            AppButton.primary(
              'Start workout',
              size: AppButtonSize.large,
              onPressed: () {},
            ),
          ],
        ),
        AppSegments(
          choices: const {0: 'Planned', 1: 'Really trained'},
          chosen: _tab,
          onChosen: (tab) => setState(() => _tab = tab),
        ),
        AppChips(
          children: [
            for (final (index, name) in ['Chest', 'Back', 'Legs'].indexed)
              AppChip(
                name,
                chosen: index == _chip,
                onTap: () => setState(() => _chip = index),
              ),
            AppChip('Add a note', onTap: () {}),
          ],
        ),
        Column(
          children: [
            AppRow(
              title: 'Pull',
              sub: '14 sets, last done Sunday',
              icon: AppIcons.train,
              onTap: () {},
            ),
            AppRow(
              title: 'Push Pull Legs',
              icon: AppIcons.folder,
              value: const AppTag('Training now', strong: true),
              onTap: () {},
            ),
            const AppRow(
              title: 'Bench press',
              sub: '4 sets, 80 kg × 8',
              value: AppTag('rest 2:00'),
            ),
            AppRow(
              title: 'Plan “Arms only”',
              sub: 'gone in 27 days',
              value: AppButton.quiet(
                'Bring back',
                accent: true,
                wide: false,
                onPressed: () {},
              ),
            ),
            AppSwitchRow(
              title: 'Start the rest timer by itself',
              on: _on,
              onChanged: (on) => setState(() => _on = on),
            ),
            AppSwitchRow(
              title: 'My plans',
              sub: 'It may also suggest changes',
              on: !_on,
              onChanged: (on) => setState(() => _on = !on),
              last: true,
            ),
          ],
        ),
        AppChoiceList(
          choices: const {0: 'Same as the phone', 1: 'Deutsch'},
          chosen: _choice,
          onChosen: (choice) => setState(() => _choice = choice),
        ),
        NumberStepper(
          label: 'Weight',
          unit: 'kg',
          kind: const NumberKind.decimal(3),
          step: 2500,
          value: _weight,
          onChanged: (value) => setState(() => _weight = value),
        ),
        NumberStepper(
          label: 'Rest',
          unit: 'min',
          kind: const NumberKind.clock(),
          step: 15,
          value: _rest,
          onChanged: (value) => setState(() => _rest = value),
        ),
        NumberStepper(
          label: 'Enough starts at',
          unit: 'sets a week',
          value: _limit,
          onChanged: (value) => setState(() => _limit = value),
        ),
        NumberStepper(
          label: 'Distance',
          unit: 'km',
          kind: const NumberKind.decimal(3),
          step: 100,
          value: _distance,
          onChanged: (value) => setState(() => _distance = value),
          onCleared: () => setState(() => _distance = null),
        ),
        AppBox(
          children: [
            Text('Not trained: side abs and calves', style: text.boxTitle),
            Text('Add an exercise to close the gap.', style: text.bodyMuted),
            Row(
              spacing: 12,
              children: [
                Expanded(
                  child: AppButton.primary(
                    'Yes',
                    size: AppButtonSize.small,
                    onPressed: () {},
                  ),
                ),
                Expanded(
                  child: AppButton.secondary(
                    'No',
                    size: AppButtonSize.small,
                    onPressed: () {},
                  ),
                ),
              ],
            ),
          ],
        ),
        Row(
          children: [
            Expanded(child: Text('A switch alone', style: text.body)),
            AppSwitch(
              label: 'A switch alone',
              on: _on,
              onChanged: (on) => setState(() => _on = on),
            ),
          ],
        ),
        AppTextField(label: 'Weight in kg', controller: _name),
        AppTextField(
          label: 'Waist in cm',
          controller: _empty,
          hint: 'leave empty if you don’t know',
        ),
        AppTextField(
          label: 'Body fat in %',
          controller: _name,
          error: 'Only a number, such as 17.5',
        ),
        AppTextField.search(
          label: 'Search',
          hint: 'Search, for example “bench”',
          controller: _search,
        ),
        AppButton.secondary(
          'Am I training too much?',
          startAligned: true,
          onPressed: () {},
        ),
        AppButton.secondary(
          'Move to the bin',
          danger: true,
          icon: AppIcons.bin,
          onPressed: _ask,
        ),
        const AppButton.primary('Switched off', onPressed: null),
        AppButton.quiet('Exercise info', onPressed: () {}),
        AppButton.quiet(
          'Add another body part',
          accent: true,
          onPressed: () {},
        ),
        Wrap(
          spacing: 16,
          runSpacing: 12,
          children: [for (final icon in AppIcons.values) AppIcon(icon)],
        ),
        Text('You’re not getting stronger here', style: text.headline),
        Text('100 kg × 8', style: text.result),
        Text(
          [
            formats.decimal(1250, decimals: 3),
            formats.clock(90),
            formats.day(DateTime(2026, 12, 24)),
            formats.dayAndYear(DateTime(2026, 5, 3)),
            Formats.time(context, DateTime(2026, 12, 24, 18, 42)),
            for (final count in [1, 2, 5]) texts.commonSets(count),
          ].join(' · '),
          style: text.body,
        ),
      ],
    );
  }
}

/// The green page of the rest timer, only its colours and buttons.
class TimerGalleryPage extends StatelessWidget {
  const TimerGalleryPage({super.key});

  @override
  Widget build(BuildContext context) => Theme(
    data: AppTheme.timer,
    child: Builder(
      builder: (context) => AppPage(
        spread: true,
        footer: [
          Row(
            spacing: 12,
            children: [
              Expanded(child: AppButton.inverse('− 30 s', onPressed: () {})),
              Expanded(child: AppButton.inverse('+ 30 s', onPressed: () {})),
            ],
          ),
          AppButton.primary(
            'Start the next set',
            size: AppButtonSize.large,
            onPressed: () {},
          ),
        ],
        children: [
          Text(
            'Rest',
            textAlign: TextAlign.center,
            style: context.text.pageTitle,
          ),
          Text(
            '80 kg × 8',
            textAlign: TextAlign.center,
            style: context.text.result,
          ),
        ],
      ),
    ),
  );
}
