// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../features/about/about_page.dart';
import '../features/ai/ai_page.dart';
import '../features/backup/backup_page.dart';
import '../features/backup/backup_password_page.dart';
import '../features/backup/restore_page.dart';
import '../features/bin/bin_page.dart';
import '../features/body/body_entry_page.dart';
import '../features/calories/calories_page.dart';
import '../features/cardio/cardio_page.dart';
import '../features/data/export_page.dart';
import '../features/exercises/exercise_page.dart';
import '../features/exercises/own_exercise_page.dart';
import '../features/exercises/pick_exercise_page.dart';
import '../features/experts/experts_page.dart';
import '../features/history/history_page.dart';
import '../features/history/past_workout_page.dart';
import '../features/home/first_start_page.dart';
import '../features/muscles/limits_page.dart';
import '../features/plans/change_plan_page.dart';
import '../features/plans/new_plan_page.dart';
import '../features/plans/plan_exercise_page.dart';
import '../features/plans/plan_menu_page.dart';
import '../features/plans/plan_page.dart';
import '../features/plans/plans_page.dart';
import '../features/progress/exercise_progress_page.dart';
import '../features/progress/getting_weaker_page.dart';
import '../features/progress/no_change_page.dart';
import '../features/progress/pain_page.dart';
import '../features/progress/test_result_page.dart';
import '../features/settings/language_page.dart';
import '../features/settings/look_page.dart';
import '../features/settings/settings_page.dart';
import '../features/watch/watch_page.dart';
import '../features/workout/change_set_page.dart';
import '../features/workout/rest/rest_page.dart';
import '../features/workout/workout_done_page.dart';
import '../features/workout/workout_page.dart';

/// Every page that is opened on top of the tabs. A step fills the file of its
/// page; this list stays as it is.
///
///     AppRoute.plan.open<void>(context, argument: plan.id);
///     final id = AppRoute.argumentOf<String>(context); // in the page
enum AppRoute {
  firstStart(FirstStartPage.new),
  plans(PlansPage.new),

  /// Needs the id of the plan.
  planMenu(PlanMenuPage.new),
  newPlan(NewPlanPage.new),

  /// Needs the id of the plan.
  plan(PlanPage.new),

  /// Needs the id of the plan.
  changePlan(ChangePlanPage.new),

  /// Needs the id of the exercise in the plan.
  planExercise(PlanExercisePage.new),

  /// Open it with `pickExercise` or `pickExercises`, which give the answer.
  pickExercise(PickExercisePage.new),

  /// Needs a `NewOwnExercise`, or the id of the own exercise to change.
  ownExercise(OwnExercisePage.new),

  /// Needs the id of the exercise.
  exercise(ExercisePage.new),

  /// Needs the id of the workout. `startWorkout` starts one and opens it.
  workout(WorkoutPage.new),

  /// Open it with `enterSet` or `correctSet`.
  changeSet(ChangeSetPage.new),

  /// Needs the id of the workout.
  workoutDone(WorkoutDonePage.new),

  /// Needs the id of the workout.
  rest(RestPage.new),
  cardio(CardioPage.new),
  history(HistoryPage.new),

  /// Needs the id of the workout.
  pastWorkout(PastWorkoutPage.new),
  export(ExportPage.new),
  settings(SettingsPage.new),
  language(LanguagePage.new),
  look(LookPage.new),
  bin(BinPage.new),
  backup(BackupPage.new),
  backupPassword(BackupPasswordPage.new),
  restore(RestorePage.new),
  limits(LimitsPage.new),

  /// Needs the id of the exercise.
  exerciseProgress(ExerciseProgressPage.new),

  /// Needs the id of the exercise.
  noChange(NoChangePage.new),

  /// Needs the id of the exercise.
  gettingWeaker(GettingWeakerPage.new),

  /// Needs the id of the exercise, or null from the settings. `openPain` opens
  /// it from an exercise.
  pain(PainPage.new),

  /// Needs the id of the exercise.
  testResult(TestResultPage.new),

  /// Needs the id of the entry to correct, or null for a new one.
  bodyEntry(BodyEntryPage.new),
  ai(AiPage.new),
  about(AboutPage.new),
  experts(ExpertsPage.new),
  watch(WatchPage.new),
  calories(CaloriesPage.new);

  const AppRoute(this._page);

  final Widget Function() _page;

  /// Opens the page. The future has what the page gave to `Navigator.pop`, or
  /// null if the user went back.
  Future<T?> open<T>(BuildContext context, {Object? argument}) =>
      Navigator.pushNamed<T>(context, name, arguments: argument);

  /// What the open page was given.
  static T argumentOf<T>(BuildContext context) =>
      ModalRoute.settingsOf(context)!.arguments as T;

  /// For `MaterialApp`.
  static Route<T>? generate<T>(RouteSettings settings) {
    final route = values.asNameMap()[settings.name];
    return route == null
        ? null
        : MaterialPageRoute<T>(
            settings: settings,
            builder: (_) => route._page(),
          );
  }
}
