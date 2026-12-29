// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:math';

import '../model/choices.dart';
import 'known_exercise.dart';
import 'search_words.dart';

const _plain = {
  ...{'ä': 'a', 'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'å': 'a', 'ą': 'a'},
  ...{'ç': 'c', 'ć': 'c', 'č': 'c', 'ď': 'd', 'đ': 'd', 'æ': 'ae', 'œ': 'oe'},
  ...{'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', 'ę': 'e', 'ě': 'e'},
  ...{'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', 'ı': 'i', 'ł': 'l', 'ñ': 'n'},
  ...{'ń': 'n', 'ň': 'n', 'ö': 'o', 'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o'},
  ...{'ø': 'o', 'ř': 'r', 'ß': 'ss', 'ś': 's', 'š': 's', 'ş': 's', 'ť': 't'},
  ...{'ü': 'u', 'ù': 'u', 'ú': 'u', 'û': 'u', 'ů': 'u', 'ý': 'y', 'ź': 'z'},
  ...{'ż': 'z', 'ž': 'z', 'ğ': 'g'},
};

/// Accents that stand behind their letter as a sign of their own.
final _looseAccents = RegExp('[\u0300-\u036f]');
final _betweenWords = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

/// [text] as small letters without accents and signs: `Schrägbank (90°)` is
/// `[schragbank, 90]`.
List<String> plainWords(String text) => [
  for (final word
      in text
          .toLowerCase()
          .split('')
          .map((letter) => _plain[letter] ?? letter)
          .join()
          .replaceAll(_looseAccents, '')
          .split(_betweenWords))
    if (word.isNotEmpty) word,
];

/// Whether two names are the same for a person: "Hip thrust" and "hip-thrust".
///
/// Names without a letter or digit are only the same if every sign is.
bool isSameName(String one, String other) {
  final words = plainWords(one).join(' ');
  return words.isEmpty
      ? one.trim() == other.trim()
      : words == plainWords(other).join(' ');
}

/// "ä" typed as "ae", as on a keyboard without it.
String _spelledOut(String text) => text
    .toLowerCase()
    .replaceAll('ä', 'ae')
    .replaceAll('ö', 'oe')
    .replaceAll('ü', 'ue');

/// Finds exercises by what people type. It looks at the names in all
/// languages, at the words in `search_words.dart`, at the equipment and at the
/// main muscles. Capitals, accents, endings and hyphens make no difference;
/// typing mistakes are only looked for if nothing else is found.
///
/// Make one for the list and keep it: that is the slow part.
final class ExerciseSearch {
  /// [language] is the one the names are shown in.
  ExerciseSearch(this.exercises, {required String language}) {
    final names = {for (final it in exercises) it.id: it.names.values};
    final equipment = {
      for (final MapEntry(:key, :value) in wordsForEquipment.entries)
        key: _forms(value),
    };
    final muscles = {
      for (final MapEntry(:key, :value) in wordsForMuscles.entries)
        key: _forms(value),
    };
    for (final (index, exercise) in exercises.indexed) {
      final shown = exercise.nameIn(language);
      _wholeNames.add({
        for (final name in exercise.names.values) plainWords(name).join(),
      });
      _length.add(plainWords(shown).length);
      _addName(index, shown, _inShownName);
      for (final name in exercise.names.values) {
        if (name != shown) _addName(index, name, _inOtherName);
      }
      for (final name in names[exercise.variationOf] ?? const <String>[]) {
        _addWords(index, _forms(name), _inOtherWords);
      }
      _addWords(index, equipment[exercise.equipment] ?? {}, _inKind);
      for (final MapEntry(key: muscle, value: role)
          in exercise.muscles.entries) {
        if (role == MuscleRole.main) {
          _addWords(index, muscles[muscle]!, _inKind);
        }
      }
    }
  }

  /// The order in which equally good finds come.
  final List<KnownExercise> exercises;

  /// All names of each exercise, each written as one word.
  final _wholeNames = <Set<String>>[];

  /// How many words each shown name has.
  final _length = <int>[];

  /// Which exercises have a word, and how much worse a find through it is than
  /// one in the shown name.
  final _places = <String, Map<int, int>>{};

  static const _inShownName = 0;
  static const _inOtherName = 1;
  static const _inOtherWords = 3;
  static const _inKind = 5;
  static const _sameName = -8;
  static const _typingMistake = 8;
  static const _notFound = 20;

  static final _otherWords = {
    for (final MapEntry(:key, :value) in wordsForNames.entries)
      for (final word in key.split(' ')) word: _forms(value),
  };

  static Set<String> _forms(String text) => {
    ...plainWords(text),
    ...plainWords(_spelledOut(text)),
  };

  void _addName(int index, String name, int cost) {
    final words = plainWords(name);
    // "Push-Up" is also found as "pushup".
    final pairs = [
      for (var i = 1; i < words.length; i++) words[i - 1] + words[i],
    ];
    _addWords(index, {..._forms(name), ...pairs}, cost);
    for (final word in words.followedBy(pairs)) {
      _addWords(index, _otherWords[word] ?? {}, _inOtherWords);
    }
  }

  void _addWords(int index, Set<String> words, int cost) {
    for (final word in words) {
      final places = _places[word] ??= {};
      places[index] = min(places[index] ?? cost, cost);
    }
  }

  /// The exercises that fit [typed], the best first; all of them if nothing
  /// was typed.
  List<KnownExercise> find(String typed) {
    var words = plainWords(typed);
    if (words.isEmpty) return typed.trim().isEmpty ? exercises : const [];
    final telling = [
      for (final word in words)
        if (!smallWords.contains(word)) word,
    ];
    if (telling.isNotEmpty) words = telling;
    words = words.take(8).toList();

    final asked = <String, Map<int, int>>{};
    final readings = _readings(words, asked);
    var costs = _together(readings, (word) => _costs(word, asked));
    if (costs.isEmpty) {
      final roughly = <String, Map<int, int>>{};
      costs = _together(
        readings,
        (word) => _costs(word, roughly, withMistakes: true),
        mayMissSome: true,
      );
    }
    final whole = words.join();
    for (final index in costs.keys.toList()) {
      if (_wholeNames[index].any((name) => _isSameWord(whole, name))) {
        costs[index] = costs[index]! + _sameName;
      }
    }
    final meant = _meantBy(whole);
    // An own exercise with the word in its name stays in front of them.
    int place(int index) => exercises[index].isOwn && costs[index]! <= 1
        ? -1
        : meant[exercises[index].id] ?? meant.length;
    // Among equals first what most people mean: their own, the basic
    // movements, then plain names such as "Pushups".
    int length(int index) {
      final it = exercises[index];
      return it.isOwn || it.isBasic ? 0 : _length[index];
    }

    final found = costs.keys.toList()
      ..sort((a, b) {
        final byPlace = place(a).compareTo(place(b));
        if (byPlace != 0) return byPlace;
        final byCost = costs[a]!.compareTo(costs[b]!);
        if (byCost != 0) return byCost;
        final byLength = length(a).compareTo(length(b));
        return byLength != 0 ? byLength : a.compareTo(b);
      });
    return [for (final index in found) exercises[index]];
  }

  static final _general = {
    for (final MapEntry(:key, :value) in firstForGeneralWords.entries)
      for (final phrase in key.split(','))
        for (final form in {
          plainWords(phrase).join(),
          plainWords(_spelledOut(phrase)).join(),
        })
          form: {for (final (place, id) in value.indexed) id: place},
  };

  /// Those that can be meant before they are typed to the end. The beginning of
  /// a phrase is a general word of its own: "przysiady".
  static final _generalWords = {
    for (final key in firstForGeneralWords.keys)
      for (final phrase in key.split(','))
        if (plainWords(phrase).length == 1) ..._forms(phrase),
  };

  /// The exercises most people mean by [whole], with their places; none if it
  /// is not a general word or the beginning of one.
  static Map<String, int> _meantBy(String whole) {
    var word = whole;
    if (whole.length >= 4 && !_general.containsKey(whole)) {
      word = _generalWords.firstWhere(
        (it) => it.startsWith(whole),
        orElse: () => whole,
      );
    }
    return _general[word] ?? const {};
  }

  /// First the words as typed, then two of them written as one ("lat zug"), and long ones
  /// taken apart ("Kurzhantelrudern").
  List<List<String>> _readings(
    List<String> words,
    Map<String, Map<int, int>> asked,
  ) {
    bool isKnown(String word) => _costs(word, asked).isNotEmpty;
    final readings = [
      words,
      for (var i = 1; i < words.length; i++)
        [...words.take(i - 1), words[i - 1] + words[i], ...words.skip(i + 1)],
    ];
    for (final (i, word) in words.indexed) {
      if (word.length < 6 || isKnown(word)) continue;
      for (var cut = 3; cut <= word.length - 2; cut++) {
        final (start, end) = (word.substring(0, cut), word.substring(cut));
        if (_places.containsKey(start) && isKnown(end)) {
          readings.add([...words.take(i), start, end, ...words.skip(i + 1)]);
        }
      }
    }
    return readings;
  }

  /// What each exercise costs in its cheapest reading. Every word has to be
  /// found, or with [mayMissSome] at least one of those that were typed.
  static Map<int, int> _together(
    List<List<String>> readings,
    Map<int, int> Function(String word) costsOf, {
    bool mayMissSome = false,
  }) {
    final best = <int, int>{};
    for (final (i, reading) in readings.indexed) {
      final parts = [for (final word in reading) costsOf(word)];
      // A word nobody knows does not hide what the others find.
      final known = mayMissSome && i == 0
          ? [
              for (final part in parts)
                if (part.isNotEmpty) part,
            ]
          : parts;
      if (known.isEmpty) continue;
      final missing = (parts.length - known.length) * _notFound;
      for (final index in known.first.keys) {
        var sum = missing;
        for (final part in known) {
          final cost = part[index];
          if (cost == null) {
            sum = -1;
            break;
          }
          sum += cost;
        }
        if (sum >= 0) best[index] = min(best[index] ?? sum, sum);
      }
    }
    return best;
  }

  /// The exercises in which [typed] is found, with the cost.
  Map<int, int> _costs(
    String typed,
    Map<String, Map<int, int>> asked, {
    bool withMistakes = false,
  }) {
    final known = asked[typed];
    if (known != null) return known;
    final costs = <int, int>{};
    for (final MapEntry(key: word, value: places) in _places.entries) {
      var quality = _quality(typed, word);
      if (quality == null && withMistakes) {
        final mistakes = _mistakes(typed, word);
        if (mistakes != null) quality = mistakes * _typingMistake;
      }
      if (quality == null) continue;
      for (final MapEntry(key: index, value: cost) in places.entries) {
        final sum = quality + cost;
        costs[index] = min(costs[index] ?? sum, sum);
      }
    }
    return asked[typed] = costs;
  }

  static bool _isSameWord(String a, String b) =>
      a == b || '${a}s' == b || a == '${b}s';

  /// 0 for the same word, more for one that only fits, null if it does not.
  static int? _quality(String typed, String word) {
    if (typed == word) return 0;
    if (word.startsWith(typed) || _isSameWord(typed, word)) return 1;
    // Another ending: Kniebeugen, przysiady, uginania.
    final shorter = min(typed.length, word.length);
    if (shorter >= 5 && (typed.length - word.length).abs() <= 2) {
      var same = 0;
      while (same < shorter && typed[same] == word[same]) {
        same++;
      }
      if (same >= 5 && max(typed.length, word.length) - same <= 2) return 2;
    }
    return typed.length >= 3 && word.contains(typed) ? 4 : null;
  }

  /// How many letters are wrong, missing, too many or swapped in [typed] to be
  /// [word] or its start; null if there are too many.
  static int? _mistakes(String typed, String word) {
    final allowed = typed.length < 4
        ? 0
        : typed.length < 8
        ? 1
        : 2;
    if (allowed == 0 || word.length < typed.length - allowed) return null;
    final width = min(word.length, typed.length + allowed);
    var beforeLast = List.filled(width + 1, 0);
    var last = List.generate(width + 1, (i) => i);
    for (var i = 1; i <= typed.length; i++) {
      final row = List.filled(width + 1, i);
      for (var j = 1; j <= width; j++) {
        final isSame = typed[i - 1] == word[j - 1];
        var least = min(
          last[j - 1] + (isSame ? 0 : 1),
          min(last[j], row[j - 1]) + 1,
        );
        if (i > 1 &&
            j > 1 &&
            typed[i - 1] == word[j - 2] &&
            typed[i - 2] == word[j - 1]) {
          least = min(least, beforeLast[j - 2] + 1);
        }
        row[j] = least;
      }
      if (row.reduce(min) > allowed) return null;
      beforeLast = last;
      last = row;
    }
    final fewest = last.reduce(min);
    return fewest <= allowed ? fewest : null;
  }
}
