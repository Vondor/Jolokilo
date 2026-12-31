# Third-party code and dependencies

Every direct dependency, with its licence, why it is needed, and who approved it (a human gate). Indirect and test-only dependencies stay within the licence allowlist below.

## Licence allowlist

MIT, BSD-2-Clause, BSD-3-Clause, ISC, Apache-2.0, Zlib, Unlicense, CC0-1.0, MPL-2.0, LGPL-2.1-or-later, LGPL-3.0-or-later, GPL-3.0-or-later, OFL-1.1. (Proposed; becomes binding when the maintainer merges it.)

CI compares every package with this list, direct and indirect, tests included, and also the Android libraries inside the release build (`tools/check_licences.py`, which reads the line above). A licence it cannot name fails the build. Flutter's engine is one entry there: its bundled notices were searched for copyleft and non-commercial terms, not checked text by text. The build tools are not part of the app and are listed here only.

## Direct dependencies

| Name | Version | Licence | Why | Approved (Q-n / D-n) |
|---|---|---|---|---|
| flutter | Flutter SDK | BSD-3-Clause | The app framework, version 3.50.4 | D-016 |
| flutter_localizations | Flutter SDK | BSD-3-Clause | Flutter's own texts and date formats in German and Polish | the maintainer, 2026-12-29 |
| intl | 0.20.3 | BSD-3-Clause | Needed by the code Flutter generates for our texts; plural forms | the maintainer, 2026-12-29 |
| material_ui | 1.14.0 | BSD-3-Clause | Buttons, fields and pages; a package of its own since Flutter separated it | the maintainer, 2026-12-29 |
| sqflite | 2.4.8 | BSD-2-Clause | The database: hands our SQL to the SQLite that Android brings along (D-017) | the maintainer, 2026-12-29 |
| cryptography | 2.9.0 | Apache-2.0 | Locks backups with a password: Argon2id and ChaCha20-Poly1305 (D-063) | the maintainer, 2026-12-31 |
| flutter_test | Flutter SDK | BSD-3-Clause | Tests only | the maintainer, 2026-12-29 |
| flutter_lints | 6.0.0 | BSD-3-Clause | Rules for the code analysis; development only | the maintainer, 2026-12-29 |
| sqflite_common_ffi | 2.4.8 | BSD-2-Clause | Tests only: the same database on a computer. Brings `sqlite3` (MIT), which downloads a ready-made SQLite (public domain) from its GitHub releases and checks its hash | the maintainer, 2026-12-29 |

### Looked at and not used

For the backup password (M3.3), compared on 2026-12-31:

- **`cryptography` 2.9.0 is used** (21 November 2025, Apache-2.0): pure Dart, 6 packages, widely used, no advisories on pub.dev. Its weakness is a gap of two years before that release. So the backup uses only published standards from it, their published examples are in our tests, and a script opens the files with another library ([`tools/open_backup.py`](../tools/open_backup.py)): if the package is given up, another one can take its place without touching a file.
- `sodium` 4.1.5+4 (BSD-3-Clause and ISC, December 2026): newer, but 24 packages, it compiles C in each build, and few use it.
- `pointycastle` and `cryptography_plus` were looked at, too, and offered nothing that spoke for them.

For the signal at the end of a rest (M2.11), the maintainer had approved `flutter_local_notifications`, `timezone` and, under GPL-2.0 with the Classpath exception, Google's `desugar_jdk_libs`, which the first one needs (2026-12-29). The app has none of them: a small part of our own in Kotlin does the same with what Android brings along (D-034). What was found, in case a later step needs one of them:

- **`desugar_jdk_libs` could be shipped.** Its `LICENSE` has the Classpath exception, but the exception only counts for a file whose own header names it. In the source of 2.1.4 and 2.1.5 (tags in [google/desugar_jdk_libs](https://github.com/google/desugar_jdk_libs)), GPL files outside the tests without it are the annotation `java/util/concurrent/annotation/LazyInit.java` and files that only build the library, such as `tools/build_maven_artifact.py`. About 390 more are tests. **None of them is in the finished library:** each of the 579 top-level classes in the published `desugar_jdk_libs-2.1.5.jar` was matched with its source. 565 come from files with the exception, 6 from Apache-2.0 files, and 8 are made by the project's own tool from classes whose files have the exception. Checked by Claude on 2026-12-29 by reading headers with a script; to be repeated for any other version.
- `flutter_local_notifications` (BSD-3-Clause, 23.2.0) and `timezone` (BSD-2-Clause, 0.11.2) have no licence problem. `timezone` brings `http`, which the app has no use for.

## Font

| Name | Version | Licence | Why | Approved (Q-n / D-n) |
|---|---|---|---|---|
| IBM Plex Sans | 3.005, weights 400, 500, 600 and 700 | OFL-1.1, "Plex" is a reserved name | The font of the approved pictures; has all German and Polish letters | the maintainer, 2026-12-29 |

The four `.ttf` files and `LICENSE.txt` in `assets/fonts/` are unchanged from [IBM's repository](https://github.com/IBM/plex), tag `@ibm/plex-sans@1.1.0`, folder `packages/plex-sans/`. They stay unchanged: a shortened file may not be called "Plex" any more. The app loads nothing from the network, and the licence text is inside the app.

## Build tools

Not part of the app.

| Name | Version | Licence | Why |
|---|---|---|---|
| Gradle | 9.5.0 | Apache-2.0 | Builds the Android app |
| Android Gradle Plugin | 9.3.1 | Apache-2.0 | The same |
| Kotlin Gradle Plugin | 2.4.20 | Apache-2.0 | Compiles the small Android part |
| cryptography for Python | 50.0.1, with `cffi` and `pycparser` | Apache-2.0 or BSD-3-Clause | CI only: opens a locked backup without the app (`tools/open_backup_requirements.txt`) |

## Code adapted from other projects

| File | Origin | Licence | Copyright | Approved |
|---|---|---|---|---|
| Gradle files, manifests, `styles.xml` and `MainActivity.kt` in `android/`, `.metadata` | Template of `flutter create`, Flutter 3.50.4 | BSD-3-Clause | The Flutter Authors | asked with M2.1 |

## Data from other projects

| Name | Version | Licence | What for | Approved |
|---|---|---|---|---|
| [free-exercise-db](https://github.com/yuhonas/free-exercise-db) | commit `a304abf2afcf2d2e89db658431f2a1ae52b5ebf1` of 2026-12-20, file `dist/exercises.json` | Unlicense (`LICENSE` in that commit; its README says the same for the JSON data) | Names, equipment and muscles of the exercises, converted as described in [`EXERCISES.md`](EXERCISES.md) | the maintainer, 2026-12-29 |

Never its photos, whose origin is [questioned by its users](https://github.com/yuhonas/free-exercise-db/issues/13) and which its README does not call public domain, and never its instruction texts. `tools/convert_exercises.py` leaves both out before anything reaches this repository. The project itself builds on [exercises.json](https://github.com/wrkout/exercises.json).
