// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';

/// Everything Android needs to show one rest by itself, and to do what the
/// buttons say later, when the app may be long gone. The other half is
/// `Rest` in `RestSignal.kt`, which reads the names below.
final class RestNotice {
  RestNotice({
    required this.workoutId,
    required this.setId,
    required this.started,
    required this.ends,
    required this.vibrates,
    required this.language,
    required this.words,
    this.done,
  });

  factory RestNotice.parse(String text) {
    final json = jsonDecode(text) as Map<String, dynamic>;
    DateTime time(String name) =>
        DateTime.fromMillisecondsSinceEpoch(json[name] as int, isUtc: true);
    return RestNotice(
      workoutId: json['workout'] as String,
      setId: json['set'] as String,
      started: time('started'),
      ends: time('ends'),
      vibrates: json['vibrates'] as bool,
      language: json['language'] as String,
      words: {
        for (final word in RestWord.values)
          if (json[word.stored] case final String text) word: text,
      },
      done: switch (json['done']) {
        final Map<String, dynamic> done => SetToLog.parse(done),
        _ => null,
      },
    );
  }

  final String workoutId;

  /// The set this rest follows.
  final String setId;
  final DateTime started;
  final DateTime ends;
  final bool vibrates;

  /// The language of [words], for those that come after a button.
  final String language;
  final Map<RestWord, String> words;

  /// What "Done" stores. Null if nobody knows the numbers yet; then there is
  /// no such button.
  final SetToLog? done;

  String get text => jsonEncode({
    'workout': workoutId,
    'set': setId,
    'started': started.millisecondsSinceEpoch,
    'ends': ends.millisecondsSinceEpoch,
    'vibrates': vibrates,
    'language': language,
    for (final MapEntry(:key, :value) in words.entries) key.stored: value,
    'done': ?done?.json,
  });
}

enum RestWord {
  countdownChannel('countdown_channel'),
  countdownTitle('countdown_title'),
  countdownText('countdown_text'),
  overChannel('over_channel'),
  overTitle('over_title'),
  overText('over_text'),
  failedText('failed_text'),
  doneButton('done_button'),
  moreButton('more_button');

  const RestWord(this.stored);
  final String stored;
}

/// The next set as it was shown. [place] is what keeps it from being stored
/// twice, see `NextSet.place`.
final class SetToLog {
  const SetToLog(
    this.workoutExerciseId,
    this.place, {
    this.weightGrams,
    this.reps,
    this.seconds,
  });

  SetToLog.parse(Map<String, dynamic> json)
    : this(
        json['exercise'] as String,
        json['place'] as int,
        weightGrams: json['weight_g'] as int?,
        reps: json['reps'] as int?,
        seconds: json['seconds'] as int?,
      );

  final String workoutExerciseId;
  final int place;
  final int? weightGrams;
  final int? reps;
  final int? seconds;

  Map<String, Object> get json => {
    'exercise': workoutExerciseId,
    'place': place,
    'weight_g': ?weightGrams,
    'reps': ?reps,
    'seconds': ?seconds,
  };
}
