// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../pictures/body_picture.dart';
import '../../pictures/muscle.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_page.dart';
import '../../widgets/fit_text.dart';

/// Picture 1.1, until the user has made or done anything.
class FirstStartPage extends StatelessWidget {
  const FirstStartPage({super.key});

  /// The bench press, as an example of what the app shows.
  static const _example = {
    Muscle.chest: MuscleMark.main,
    Muscle.frontShoulders: MuscleMark.helping,
    Muscle.triceps: MuscleMark.helping,
  };

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return AppPage(
      spread: true,
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
      footer: [
        AppButton.primary(
          texts.homeMakeFirstPlan,
          onPressed: () => AppRoute.newPlan.open<void>(context),
        ),
        AppButton.secondary(
          texts.backupHaveOne,
          onPressed: () => AppRoute.restore.open<void>(context),
        ),
      ],
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.gap,
          children: [
            Semantics(
              header: true,
              child: FitText(texts.homeWelcome, style: context.text.welcome),
            ),
            FitText(texts.homeNoAccount, style: context.text.lead),
          ],
        ),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: const BodyPicture(marks: _example),
          ),
        ),
      ],
    );
  }
}
