# Jolokilo

A free, open source Android app for planning and logging strength training. It shows which muscles you train and lets you ask your own AI about your progress. No login, and it works without internet.

## Status

Release stage: **Alpha**. See [`docs/ROADMAP.md`](docs/ROADMAP.md).

## Install

There is no release yet. Testers get the app from Google Play's internal test ([`docs/GOOGLE_PLAY.md`](docs/GOOGLE_PLAY.md)); [`docs/TEST_BUILD.md`](docs/TEST_BUILD.md) is the way without Google Play. [`docs/SCOPE.md`](docs/SCOPE.md) describes what the finished app will do.

## Build and test

Needs [Flutter](https://docs.flutter.dev/install) **3.50.4** (exactly this version), and for the APK the Android SDK with platform 36 and Java 17 or newer.

```sh
flutter pub get --enforce-lockfile

# Before a push, with only the tests of what you touched (AGENTS.md, section 7).
# CI runs all of it before a merge:
dart format .
flutter analyze --fatal-infos --fatal-warnings
flutter test
python3 -m unittest discover -s tools
python3 tools/check_licences.py
reuse lint
git ls-files -z '*.sh' | xargs -0 shellcheck

# Build the app and look into the finished file (permissions, nothing unencrypted, no Android backup):
flutter build apk --release --build-name "$(sh tools/build-version.sh)"
python3 tools/check_apk.py build/app/outputs/flutter-apk/app-release.apk

# Start it on a running emulator, light and dark, and close it:
python3 tools/check_on_emulator.py build/app/outputs/flutter-apk/app-release.apk screens/
```

`flutter run` starts a development build. A release build made this way is signed with your own debug key and only meant for trying out; it can't update a test build.

## Contributing

Read [`AGENTS.md`](AGENTS.md) and [`CONTRIBUTING.md`](CONTRIBUTING.md). Security problems: [`SECURITY.md`](SECURITY.md).

## Licence

GPL-3.0-or-later, with an [additional permission for Apple's App Store](LICENSE-EXCEPTION.md). Documentation is CC-BY-SA-4.0, small configuration files CC0-1.0; see `REUSE.toml` and `LICENSES/`.
