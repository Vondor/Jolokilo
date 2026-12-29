// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:jolokilo/platform/rest/rest_notice.dart';
import 'package:jolokilo/platform/rest/rest_signal.dart';

/// Android as these tests want it: writes down what it is told. A question is
/// answered with [answersYes].
class PretendedSignal implements RestSignal {
  PretendedSignal({
    this.notifications = true,
    this.exact = true,
    this.canAsk = false,
    this.answersYes = true,
  });

  bool notifications;
  bool exact;
  bool canAsk;
  bool answersYes;

  /// "ends 17:02:00", "over", "clear", "asks for ..."
  final told = <String>[];
  RestNotice? shown;
  void Function()? onChanged;

  @override
  Future<RestPermissions> permissions() async => RestPermissions(
    notifications: notifications,
    canAsk: canAsk && !notifications,
    exact: exact,
  );

  @override
  Future<void> show(RestNotice rest) async {
    // As over the channel, so that nothing gets lost there unseen.
    shown = RestNotice.parse(rest.text);
    told.add('ends ${rest.ends.toIso8601String().substring(11, 19)}');
  }

  @override
  Future<void> over() async => told.add('over');

  @override
  Future<void> clear() async {
    shown = null;
    told.add('clear');
  }

  @override
  Future<bool> askForNotifications() async {
    told.add('asks for notifications');
    return notifications = answersYes;
  }

  @override
  Future<bool> askForExactTime() async {
    told.add('asks for exact time');
    return exact = answersYes;
  }

  @override
  void listen(void Function()? onChanged) => this.onChanged = onChanged;

  /// What was told since the last look.
  List<String> get news {
    final news = [...told];
    told.clear();
    return news;
  }
}
