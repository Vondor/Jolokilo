// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/export/export_file.dart';
import 'package:jolokilo/data/progress/too_much_store.dart';
import 'package:jolokilo/domain/model/choices.dart';
import 'package:jolokilo/domain/progress/too_much.dart';

import '../../features/progress/samples.dart';
import '../../support/services.dart';

void main() {
  test('the answer is in the file with all data', () async {
    final folder = Directory.systemTemp.createTempSync('jolokilo');
    addTearDown(() => folder.deleteSync(recursive: true));
    final AppServices services = await servicesIn(folder, now: () => today);
    addTearDown(services.database.close);
    final store = TooMuchStore(services.database, now: () => today);
    await store.answer(TrainedMuscle.chest, answerLighterWeek);
    final file = File('${folder.path}/export.json');
    await writeExport(
      services.database,
      file: file,
      exercises: await services.exerciseList,
      language: 'en',
      now: today.utc,
    );
    final answer =
        ((jsonDecode(file.readAsStringSync()) as Map)['progress_answers']!
                    as List)
                .single
            as Map;
    expect(answer['muscle'], 'chest');
    expect(answer['question'], tooMuchQuestion);
    expect(answer['answer'], 'lighter_week');
  });
}
