// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/services.dart';

import 'rest_notice.dart';

/// What the user and Android allow at the moment.
final class RestPermissions {
  const RestPermissions({
    required this.notifications,
    required this.canAsk,
    required this.exact,
  });

  final bool notifications;

  /// Whether Android has a question for [notifications] (from Android 13 on).
  /// Before, they are on until the user switches them off.
  final bool canAsk;

  /// Whether the signal comes to the second, also in a phone that sleeps.
  final bool exact;
}

/// The notifications of a rest. Android keeps the time, so the signal comes
/// also when the app is closed. The other half is `RestSignal.kt`.
class RestSignal {
  const RestSignal();

  static const _channel = MethodChannel('jolokilo/rest');

  /// These need the open app.
  static const _questions = MethodChannel('jolokilo/rest_questions');

  Future<RestPermissions> permissions() async {
    final answer = (await _channel.invokeMapMethod<String, bool>(
      'permissions',
    ))!;
    return RestPermissions(
      notifications: answer['notifications']!,
      canAsk: answer['canAsk']!,
      exact: answer['exact']!,
    );
  }

  /// Counts down to the end of [rest] and gives the signal then. Replaces the
  /// one before. Without the user's yes to notifications nothing is shown.
  Future<void> show(RestNotice rest) =>
      _channel.invokeMethod('show', rest.text);

  /// The end is reached: gives the signal now, if Android has not yet.
  Future<void> over() => _channel.invokeMethod('over');

  /// Takes both notifications away.
  Future<void> clear() => _channel.invokeMethod('clear');

  /// Android's own question. Returns whether notifications are on now.
  Future<bool> askForNotifications() async =>
      (await _questions.invokeMethod<bool>('notifications'))!;

  /// Opens Android's page with the switch and waits until the user is back.
  /// Returns whether it is on.
  Future<bool> askForExactTime() async =>
      (await _questions.invokeMethod<bool>('exact'))!;

  /// [onChanged] is called after a button of the notification has stored
  /// something while the app runs. Null ends that.
  void listen(void Function()? onChanged) => _channel.setMethodCallHandler(
    onChanged == null ? null : (_) async => onChanged(),
  );
}
