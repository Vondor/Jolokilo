// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../data/workouts/workout_queries.dart';

/// Where the settings are kept: in the app in the database
/// (`DatabaseSettingsStore`). [MemorySettingsStore] is for tests, it forgets
/// everything when the app closes.
abstract interface class SettingsStore {
  /// Null if this setting was never changed.
  Future<String?> read(String name);

  Future<void> write(String name, String value);
}

class MemorySettingsStore implements SettingsStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String name) async => values[name];

  @override
  Future<void> write(String name, String value) async => values[name] = value;
}

enum AppLanguage {
  phone(null),
  german(Locale('de')),
  english(Locale('en')),
  polish(Locale('pl'));

  const AppLanguage(this.locale);

  /// Null follows the phone; a phone in any other language gets English.
  final Locale? locale;
}

enum AppLook {
  phone(ThemeMode.system),
  light(ThemeMode.light),
  dark(ThemeMode.dark);

  const AppLook(this.mode);

  final ThemeMode mode;
}

/// What the user chose. Every page that uses `context.settings` follows a
/// change at once. A later step adds its own setting here in the same way.
class AppSettings extends ChangeNotifier {
  AppSettings._(
    this._store,
    this._language,
    this._look,
    this._restStarts,
    this._restVibrates,
  );

  /// Read before the first picture, so that the app never opens in the wrong
  /// language or look.
  static Future<AppSettings> load(SettingsStore store) async => AppSettings._(
    store,
    _named(AppLanguage.values, await store.read(_languageKey)) ??
        AppLanguage.phone,
    _named(AppLook.values, await store.read(_lookKey)) ?? AppLook.phone,
    await store.read(restStartsSetting) != 'false',
    await store.read(_restVibratesKey) != 'false',
  );

  static const _languageKey = 'language';
  static const _lookKey = 'look';
  static const _restVibratesKey = 'rest_vibrates';

  final SettingsStore _store;
  AppLanguage _language;
  AppLook _look;
  bool _restStarts;
  bool _restVibrates;

  AppLanguage get language => _language;
  AppLook get look => _look;

  /// Whether the rest starts with every logged set. The service that logs it
  /// reads the stored setting itself.
  bool get restStarts => _restStarts;
  bool get restVibrates => _restVibrates;

  /// Holds at once. The future fails if it could not be saved.
  Future<void> setLanguage(AppLanguage language) {
    _language = language;
    notifyListeners();
    return _store.write(_languageKey, language.name);
  }

  Future<void> setLook(AppLook look) {
    _look = look;
    notifyListeners();
    return _store.write(_lookKey, look.name);
  }

  Future<void> setRestStarts(bool starts) {
    _restStarts = starts;
    notifyListeners();
    return _store.write(restStartsSetting, '$starts');
  }

  Future<void> setRestVibrates(bool vibrates) {
    _restVibrates = vibrates;
    notifyListeners();
    return _store.write(_restVibratesKey, '$vibrates');
  }

  static T? _named<T extends Enum>(List<T> values, String? name) =>
      values.asNameMap()[name];
}

class SettingsScope extends InheritedNotifier<AppSettings> {
  const SettingsScope({
    required AppSettings settings,
    required super.child,
    super.key,
  }) : super(notifier: settings);
}

extension SettingsOfApp on BuildContext {
  AppSettings get settings =>
      dependOnInheritedWidgetOfExactType<SettingsScope>()!.notifier!;
}
