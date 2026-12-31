// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// A test that runs or waits for the user's decision, and what it showed. In
/// words: `docs/PROGRESS_RULES.md`.
library;

import '../model/choices.dart';
import '../model/day.dart';
import '../model/moment.dart';
import '../model/records.dart';
import '../plans/set_goals.dart';
import '../workout/effort_rules.dart';
import 'comparable.dart';
import 'questions.dart';
import 'test_result.dart';

/// What the user did with a test that is over.
enum TestDecision implements Stored {
  keep('keep'),
  back('back'),

  /// Not the user: it was started while the phone's clock was ahead, and
  /// another one took its place.
  wrongClock('wrong_clock');

  const TestDecision(this.stored);
  @override
  final String stored;
}

/// One test of one exercise. It has a record for each plan that was changed;
/// those belong together that were started at the same moment.
final class OpenTest {
  const OpenTest._(this.records);

  /// The test among [tests] of one exercise that has not ended, or null. One
  /// from the future does not count, see `questions.dart`.
  static OpenTest? of(Iterable<ProgressTest> tests, {required Moment now}) {
    final open = [
      for (final it in tests)
        if (isOpen(it, now)) it,
    ];
    if (open.isEmpty) return null;
    final newest = open.reduce(
      (a, b) => b.started.utc.isAfter(a.started.utc) ? b : a,
    );
    return OpenTest._([
      for (final it in open)
        if (it.started.utc == newest.started.utc) it,
    ]);
  }

  /// Never empty.
  final List<ProgressTest> records;

  String get startDay => records.first.started.day;
  String get endsDay => records.first.endsDay;

  /// Null if this app does not know the change.
  ProgressChange? get change => ProgressChange.values
      .where((it) => it.stored == records.first.change)
      .firstOrNull;

  /// Whether there is something to see.
  bool isOver(Moment now) => daysSince(endsDay, today: now.day) >= 0;
}

/// What a test changed.
extension TestChange on ProgressTest {
  bool get _changesSets => setsBefore != setsAfter;
  bool get _changesEffort => !before.isSameAs(after);

  /// Whether the plan still has what the test put there. If the user changed
  /// it since, that is newer and stays.
  ///
  /// A test begins only where all sets are the same, and it knows one number
  /// for all of them. So sets that differ now were made by the user, whatever
  /// the heaviest one is, and one number could not put them back.
  bool isStillIn(SetGoals now) =>
      !now.differ &&
      (!_changesSets || now.sets == setsAfter) &&
      (!_changesEffort || now.target.isSameAs(after));

  /// Whether the exercise will be exactly as before the test once it is put
  /// back. If not, the user changed something else in it.
  bool isAllOf(SetGoals now) =>
      isStillIn(now) &&
      (_changesSets || now.sets == setsBefore) &&
      (_changesEffort || now.target.isSameAs(before));

  /// The sets to put back, or null if they were not changed.
  int? get setsBack => _changesSets ? setsBefore : null;

  /// The same for the weight, repetitions or seconds.
  Effort? get effortBack => _changesEffort ? before : null;
}

/// Before and after a test, for its page.
final class TestReview {
  factory TestReview(
    OpenTest test, {
    required List<WorkoutValue> all,
    required bool moreIsStronger,
  }) {
    final OpenTest(:startDay, :endsDay, :change) = test;
    List<WorkoutValue> between(String after, String until) => [
      for (final it in all)
        if (daysSince(after, today: it.day) > 0 &&
            daysSince(it.day, today: until) >= 0)
          it,
    ];
    final before = between(dayAfter(startDay, -testDays), startDay);
    final now = between(dayAfter(endsDay, -nowDays), endsDay);
    int? usual(List<WorkoutValue> some, int? Function(WorkoutValue it) of) {
      final numbers = [for (final it in some) ?of(it)]..sort();
      return numbers.isEmpty ? null : numbers[(numbers.length - 1) ~/ 2];
    }

    int? changed(List<WorkoutValue> some) => usual(some, switch (change) {
      ProgressChange.moreWeight => (it) => it.best.weightGrams,
      ProgressChange.longerSets => (it) => it.best.reps ?? it.best.seconds,
      _ => (it) => it.done.length,
    });
    final was = changed(before), became = changed(now);
    return TestReview._(
      resultOfTest(
        all,
        startDay: startDay,
        endsDay: endsDay,
        moreIsStronger: moreIsStronger,
      ),
      values: between(dayAfter(startDay, -testDays), endsDay),
      setsBefore: usual(before, (it) => it.done.length),
      setsNow: usual(now, (it) => it.done.length),
      wasTried:
          was == null ||
          became == null ||
          (change == ProgressChange.fewerSets ? became < was : became > was),
    );
  }

  const TestReview._(
    this.result, {
    required this.values,
    required this.setsBefore,
    required this.setsNow,
    required this.wasTried,
  });

  final TestResult result;

  /// The workouts from eight weeks before the test up to its end.
  final List<WorkoutValue> values;

  /// How many sets were usually done, or null without workouts.
  final int? setsBefore;
  final int? setsNow;

  /// Whether the workouts show the change. If not, the result says nothing
  /// about it.
  final bool wasTried;
}
