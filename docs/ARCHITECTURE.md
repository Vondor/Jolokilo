# Architecture

<!-- Keep this current with every structural change; agents read it before planning. -->

## Overview

A Flutter app (D-016) with one database on the phone. [`SCOPE.md`](SCOPE.md) describes what it does. The code follows the steps in [`BUILD_PLAN.md`](BUILD_PLAN.md), which also holds the planned data model.

## Components

| Component | Responsibility | Depends on |
|---|---|---|
| App (Flutter) | Screens, plans, workouts, charts, progress check | Database |
| Database (SQLite) | Plans, workouts, body data; versioned migrations | - |
| Backup | Copies to Google Drive, Nextcloud or a folder | Database |
| AI hand-over | Shares question and data, reads a pasted answer, shows the changes | Database |
| Expert connection | MCP over the home network, off by default | Database |
| Android part | The signal of a rest, saving a file, later the links to watch apps | App |

## Folders

| Folder | Holds |
|---|---|
| `lib/app/` | The app itself: theme (the only place with colours, sizes and text styles, apart from the colours only the pictures have), list of pages, the four tabs, settings, what the pages get from below (`services.dart`), and the page shown when the database can't be opened |
| `lib/widgets/` | The shared parts every screen is built from |
| `lib/features/` | One folder per area with its pages. A page that is not done yet shows `NotReadyPage`, and no button leads to it |
| `lib/domain/model/` | What the app stores as plain Dart records, units and fixed choices; no SQL, no Flutter |
| `lib/domain/workout/` | The rules of a workout, in words in [`WORKOUT_RULES.md`](WORKOUT_RULES.md); no SQL, no Flutter |
| `lib/domain/exercises/` | Rules about exercises: the search, with the other words people type (`search_words.dart`), the tap order of a muscle, best and latest result |
| `lib/data/workouts/` | `WorkoutService`, the one way to read and change a workout for screens, notification and watch |
| `lib/domain/plans/` | Folders and plans as the pages show them, the ready-made plans, and which plan comes next |
| `lib/domain/share/`, `lib/data/share/` | Sharing plans ([`SHARE_FORMAT.md`](SHARE_FORMAT.md)): `SharedPlans` is all a file can hold, `share_file.dart` writes it and reads a foreign one, `ShareStore` takes plans out of the database and puts them in. `lib/features/share/` has the pages: `OpenKeeper` shows a file that came from outside, `SharedFiles` (`lib/platform/share/`) is the way to and from other apps |
| `lib/domain/muscles/`, `lib/data/muscles/`, `lib/features/muscles/` | How sets are counted for each muscle, in words in [`MUSCLE_RULES.md`](MUSCLE_RULES.md) (no SQL, no Flutter); what the folder "Training now" holds and how often a week each plan is done; the workouts of the last weeks and the user's own limits; the tab "Muscles", which only shows what the rules give; the muscles of one plan over time. "Maybe too much" is decided in `lib/domain/progress/too_much.dart`, because it needs the trends |
| `lib/domain/progress/`, `lib/data/progress/`, `lib/features/progress/` | The rules about getting stronger, in words in [`PROGRESS_RULES.md`](PROGRESS_RULES.md); the sets they need; the tab "Progress" with the list and the page of one exercise, and the pages about getting weaker and pain. The chart is `lib/widgets/time_chart.dart`, made for body weight, too |
| `lib/domain/bin/`, `lib/data/bin/` | What is in the bin, how its four weeks are counted, bringing back and erasing ([`DATA_FORMAT.md`](DATA_FORMAT.md), "The bin") |
| `lib/domain/body/`, `lib/data/body/` | What can be measured on a body (`BodyMeasure`), what a chart shows of it (`BodyHistory`), and `BodyStore`, the one way to change an entry |
| `lib/data/home/`, `history/`, `cardio/` | What the first page and the list of past workouts ask; `CardioStore`, the one way to change a cardio entry |
| `lib/data/backup/`, `lib/app/backup_job.dart` | `Backups` makes, checks and restores backups; `BackupJob` decides when one is made and when the app warns. Only `DatabaseGate` puts a backup in the place of the database, because every page has to be closed for it. `BackupPassword` and `backup_lock.dart` lock the files; the key is kept by `PhoneKeyStore` and its other half in Kotlin |
| `lib/data/` | The database: layout, opening, updating, reading and writing. No rules, no Flutter. `export/` writes everything into one file for other programs ([`EXPORT_FORMAT.md`](EXPORT_FORMAT.md)) |
| `lib/platform/` | What needs Android itself, one folder per part, each with a small Kotlin half in `android/`. `files/`: Android's window for saving a file. `rest/`: the signal at the end of a rest. `version/`: which version is installed |
| `assets/exercises/` | The app's exercise list with its names, written by `tools/convert_exercises.py` ([`EXERCISES.md`](EXERCISES.md)); never edit it by hand |
| `lib/pictures/` | Body picture, its key and the movement pictures (D-027). `picture_colours.dart` holds the colours only they have and takes the others from the theme. The `.g.dart` files are written by `tools/convert_pictures.py`; change the drawing in `tools/pictures/`, never those files. How to draw is in D-006, D-039, D-040 (a weight plate stays behind head and arms) and D-043 |
| `assets/fonts/` | IBM Plex Sans, see [`THIRD_PARTY.md`](THIRD_PARTY.md) |
| `lib/l10n/` | All texts in English, German and Polish (`.arb`); the Dart code for them is generated by `flutter pub get` and not committed |
| `android/` | The Android part: app id, lowest and target version, launch screen, backup switched off |
| `test/` | Tests of the app |
| `tools/` | Build number, checks of licences and of the finished APK, helpers for CI |

The rest of `lib/domain/` and `lib/platform/` follows with the steps of the build plan.

The language and light or dark follow the phone until the user chooses. Android paints the launch screen before Flutter runs, so its two background colours are repeated in `android/app/src/main/res/values*/colors.xml`; a test compares them with the theme.

## Building a screen

- **Frame:** `AppPage` gives title, scrolling content and the buttons at the bottom. With large text or an open keyboard everything scrolls together.
- **Parts:** `AppRow`, `AppSwitchRow`, `AppChoiceList`, `AppBox`, `AppTag`, `AppButton`, `AppIconButton`, `AppSwitch`, `AppChips`, `AppSegments`, `NumberStepper`, `AppTextField`, `AppIcon`; `askFirst`, `showAppSheet` and `showNotice` (with "Undo", which `UndoGuard` takes away as soon as a page opens on top) for questions and messages. `test/gallery/gallery_page.dart` shows each one in use.
- **Style:** `context.colors.muted`, `context.text.rowTitle`. A colour anywhere else fails `test/colours_test.dart`. A new shared part goes into a new file.
- **Pages:** `AppRoute.plan.open<void>(context, argument: id)` opens a page, `AppRoute.argumentOf<String>(context)` reads what it was given. Every page is already in the list.
- **Choosing exercises:** `final picked = await pickExercises(context)` for several, `await pickExercise(context, title: ...)` for one (`lib/features/exercises/pick_exercise_page.dart`). Both give `KnownExercise`, with name, kind and muscles; going back gives what was chosen so far. With `onChoose` the caller hears of every choice at once and can store it. `AppRoute.exercise.open<void>(context, argument: id)` explains one. `marksOf(exercise.muscles)` turns its muscles into marks for the body picture, and `texts.effort(...)` writes "100 kg × 8".
- **Texts:** each area has its block in the three `.arb` files, between `@@x-plans` and `@@x-plans-end`; the name of a text starts with its area (`plansTitle`).
- **Numbers and dates:** `Formats.of(context)`. Whole numbers in the smallest unit go in, text comes out.
- **Tests:** `testLooks('plans', page: () => const PlansPage())` from `test/support/looks.dart` checks a screen in light and dark, contrast, size and names of buttons, and the largest text in all three languages and both looks. `flutter test --update-goldens test/<file>` draws its pictures into `test/screens/`; look at them beside the approved ones before committing.
- **Stored data:** `Stored(read: ..., builder: ...)` from `lib/app/stored.dart` reads again after every change.
- **Plans:** all reading and writing of folders and plans is in `PlanStore` (`context.plans`). A step that can be taken back returns an `Undo`; `changePlansWithUndo` in `features/plans/list/plan_actions.dart` stores it, tells the user if that fails, and offers "Undo", also if the page is closed by then. `AppRoute.plan` gets the id of the plan, `AppRoute.newPlan` the id of the folder or null.
- **Inside a plan:** `PlanEditor` (`context.planEditor`) reads a plan with its exercises and changes them; the ready-made plans are data in `lib/domain/plans/starter_plans.dart`. `startWorkout(context, planId)` in `features/workout/start_workout.dart` starts a workout and opens it; if another one with sets is still running, it asks whether to go on with that one. A page with a "Save" button stores in `AppLifecycleListener(onHide: ...)` too, as `PlanExercisePage` does, because Android may end the app at any time after that.
- **First page:** `StartPage` shows 1.1 until a plan, folder, workout or cardio entry was ever made, then the tabs. `dayWords` in `features/history/history_texts.dart` writes "yesterday" or "Sunday"; count days with `daysSince`, never by hours.
- **Past workouts:** `AppRoute.pastWorkout` gets the id of the workout, `AppRoute.cardio` null for a new entry or the id of one to correct.
- **Tabs on a page above them:** put `AppTabs(chosen: 0)` below the page, as in `PlansPage`.
- **Settings:** `context.settings`. `AppSettings` reads and writes through `SettingsStore`: in the app that is the database, in most tests a store in memory. `DatabaseGate` reads the settings before the app shows anything. Only while the database is being opened, and on the page that says it can't be, language and look are those of the phone, because the choice is in the database.

## Checks

GitHub Actions (`.github/workflows/ci.yml`) runs format, analysis, tests and the licence check, builds the release APK and looks into it: only listed permissions, no unencrypted connections, no backup or transfer by Android. The same APK is then started and closed on an emulator with the lowest and the target Android version, where it also has to save its data as a file (`tools/emulator_save.py`), share plans with another app and open them (`tools/emulator_share.py`) and give the signal at the end of a rest on time (`tools/emulator_rest.py`). If the backup, an app id or the way data is stored changes, more emulators try the folder for backups, getting a backup back, and moving from the test build to the store version (`tools/check_move_to_store.py`). Pull requests that change only documentation skip these. After a merge, `play.yml` makes the build for Google Play ([`GOOGLE_PLAY.md`](GOOGLE_PLAY.md)). `test-build.yml` makes one for phones without Google Play, only when started by hand ([`TEST_BUILD.md`](TEST_BUILD.md)).

## Data storage

On the user's phone. SQLite, with versioned migrations and a copy before each one (D-017, D-025); tables and units are in [`DATA_FORMAT.md`](DATA_FORMAT.md). A copy leaves the app only if the user turns the backup on (D-018). Android's own app backup and its copy to a new phone are switched off (`data_extraction_rules.xml`).

How to use it:

- `main.dart` opens the database through `DatabaseGate` and hands it to the app in `AppServices` (`lib/app/services.dart`). A page takes `context.services.database` and `await context.services.exerciseList`, so no step has to change `main.dart` for it. Read with `database.read`, write only inside `database.write`, which is one transaction. Screens read again when `database.changes` says so.
- The exercises of the app are rows like the user's own, but without a name: names come from `ExerciseList` (`lib/data/exercises/`), loaded from the asset. At the start, `openWithExercises` brings the rows up to date, only if the list has changed.
- Queries and writes for one part of the app go into a folder of that part, for example `lib/data/workouts/`; rules into `lib/domain/`.
- A part that runs beside the app, such as the buttons of a notification, uses `DatabaseOpener.openBeside()` and closes it at once. When the app comes back to the front it calls `noticeOutsideChanges()`.
- Deleting only sets `deleted_utc_ms`; `BinStore` lists, brings back and erases. A new kind of thing with a bin gets its own `BinThing` there, or nobody can bring it back.
- The signal of a rest needs nothing that runs: `RestKeeper` gives Android the end and the texts after every change, Android counts down and wakes `RestReceiver` with an alarm. The rest is kept in a small file of the app (`shared_prefs/rest.xml`), only for the time until it ends or is cleared, and set again after a restart or a changed clock.
- A button of the notification starts `restButtons()` in a Flutter engine without a screen, so that the rules of a workout exist only once, in Dart. The app that may be open hears of it and reads again.
- sqflite runs every connection of the app on one thread. So waiting for the other connection happens in Dart (`lib/data/patience.dart`), and what runs inside `write` can run a second time.
- A query that finds the database locked holds up that one thread, also for whoever has the lock. So a second connection of the app (the backup's) asks only between the transactions of the first one (`JolokiloDatabase.between`), and a backup is made from a copy taken without a lock: a set never waits for it. Only if something is stored during five copies in a row, the next copy locks the others out.
- **Damage:** Android deletes a database as soon as a connection that can write meets a damaged page. So whatever reads everything does it on a connection of its own that can't write: `database.readBeside` (each question by itself, for the backup) or `database.readTogetherBeside` (all from one moment, for saving as a file and its page, and for the comparison before a backup is restored). While the second one runs, whoever writes waits. New code that reads all of a table that grows with the training, only to copy or count it, uses one of them.
- **Pages do not read that way,** also those that go through many rows, such as past workouts, muscles, progress and the bin. They read again after every change, and nearly every tap writes on the connection that can write and could meet the same damage, so a second connection would cost time on every page and lower the risk only a little. What protects the file there: at every start `DatabaseOpener` reads all pages on a read-only connection before one that can write is opened, and refuses a damaged file, so only damage that comes while the app is open is left. If Android deletes the file then, the next start offers the newest copy from before an update or an unfinished backup. If there is none, what is left is the user's own backup.

## Saving as a file

`ExportJob` (`context.services.export`) makes the file inside the app first and only then opens Android's window, so nothing lies at the chosen place before everything is ready. The Kotlin half copies it there, reads it back and compares; only then it says "saved". Whatever goes wrong, it removes what it wrote and says why. If Android ended the app while the user was choosing, the copy is still finished, and a short Android message tells the user.

A new table or column shows up in the file: a column by itself, a table when it is added in `lib/data/export/export_lists.dart` (a test fails until then). Describe both in `EXPORT_FORMAT.md`.

## Boundaries

The app works fully without a network. Only the backup into the user's own Nextcloud uses it, and it is off by default. `test/platform/only_nextcloud_connects_test.dart` fails if anything but `lib/platform/backup/nextcloud*.dart` opens a connection; whoever adds another one needs a decision, a line in the privacy policy and an answer in Google's form first.

### Nextcloud

In `lib/platform/backup/nextcloud*.dart` (D-064), used by `BackupJob` (D-065). The pages are in `lib/features/backup/` (D-066).

- `BackupJob` is what pages use: `signInToNextcloud(typed, folder: …, turnOn: …)`, `useFolderThere(folder)` for another one in the same Nextcloud, `needsFolderThere` if only that helps, `choose(turnOn: …)`, `turnOff`, `endVisit`, `place`, `files`, `isOffline`. Each backup goes to one place, and it alone moves from one to the other. Without `turnOn` a folder or a Nextcloud is picked only to get a backup back: one that is on goes on where it is, also if that is a folder (then the picked one is `folderToLook`, with a right of its own), and the page calls `endVisit` when it closes.
- `NextcloudAccess` is the one sign-in of the app (`BackupJob.nextcloud`): it keeps the account in the phone's secret storage, goes on with a sign-in after Android had ended the app, and gives the password back. It needs no database, so it also works on the page that says that the database can't be opened. It can hold two sign-ins, that of the backup and a visit. `place` is the folder of the newest one, to get a backup back; `useForBackup` gives a backup one folder from its beginning to its end, and no password that it needs is given back before. `lookInto(folder)` and `findFolders()` are for getting a backup back; a visit can share the sign-in of the backup. `remains` are the servers that did not say that they took a password back, until `dismissRemains`.
- `PhoneBrowser` opens the page to sign in, only https. Starting a browser needs no `queries` entry in the manifest.
- `signInToNextcloud(context, turnOn: …)` in `nextcloud_page.dart` asks for the address, waits for the browser and is true once the user is signed in. `RestorePage` shows `Backups.glance`, which asks a distant place only for names and sizes.
- `DistantPlace` is a `BackupPlace` behind a network. `Backups` asks it for its list before it does any work, reads each file there only once, and waits as long as the place says. Its `mark` is another one after each sign-in, so nothing that was found at one server is believed at the next.

- `NextcloudSignIn`: `start(typed)` asks the server and gives a `PendingSignIn`; open its `login` in the browser; `finish(pending)` waits for the user's yes and gives the `NextcloudAccount`. Keep the pending value: with it `finish` goes on after the app was in the background. `onReceived` hands on the password as soon as it is there, and whoever stores it gives it back. `cancel()` ends it, `signOut(account)` takes the app's password back.
- `NextcloudAccount.toJson` is for the phone's secret storage and for nothing else. `userId`, not `loginName`, is the name of the user's folder.
- `NextcloudFolder(account)` is the `DistantPlace` with the files. Its `path` comes from `nextcloudPath(typed)`, which alone says what may be typed. If that is not there, it finds out once which folder is meant (`_settle`: other capital letters), so `path` can change until the folder was seen; `onKnown` gets the real one, which is stored. For that it searches for just that name, and never lists a folder that is not its own: `FakeNextcloud` fails every test in which it does. It writes and deletes only if its last part is `Jolokilo`: backups found in a folder of another name can be read, and the backup itself goes on in `ownFolderIn(path)`, one below. It makes missing folders one by one, only to write the first file, and never again once `isKnown`. Before it makes or writes anything it looks at `oc:permissions` and `share-permissions` (the letters of a share's own folder say D for everybody, because anybody may leave it): without the rights to add, rename and delete, half a file would be left each time.
- `searchNextcloud` (`nextcloud_query.dart`) is the one question for a search; its scope is not percent-encoded, unlike every other path: Nextcloud 32 takes it as it stands. `findNextcloudFolders` asks Nextcloud's WebDAV search (`SEARCH` at `/remote.php/dav/`) where files with names like those of our backups lie (`LIKE` with `_` for every digit), and `backupName` sorts out the rest.
- `NextcloudConnection` is the only code that talks to the internet. It sends the password only to the account's own server.
- The tests run against `FakeNextcloud`, a server on the computer that answers as Nextcloud's documentation says and packs its answers like a real one. On 2027-01-01 the whole way was also tried against a real Nextcloud 32.0.3 and worked: the sign-in, twelve backups of which ten stayed, getting one back, and signing out; a full quota and maintenance, too. On the same day `BackupJob` was tried against it, before the last corrections to D-065: those ran only against `FakeNextcloud`. The folders (D-066 (10) to (13)) were tried with the app's own code against the same version: odd names, a file in the way, shares with few rights, other capital letters, and the search; and with the job, 21 backups collected in one folder, of which none went when that folder was typed, or one was got back from it and the backup turned on. What that showed is built into `FakeNextcloud`.

**AI:** show anything that mentions it only while `context.settings.aiOn`, and use only what `aiSees` allows. `test/features/ai/hidden_test.dart` opens every page with AI off and lists the files that may mention it (D-055).
