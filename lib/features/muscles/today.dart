// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../domain/model/moment.dart';

/// Builds again when another day begins, and when the app comes back to the
/// front: then the last 7 days are others, although nothing was stored.
class Today extends StatefulWidget {
  const Today({required this.builder, super.key});

  final Widget Function(BuildContext context, Moment now) builder;

  @override
  State<Today> createState() => _TodayState();
}

class _TodayState extends State<Today> {
  late final AppLifecycleListener _app;
  late Moment _now = context.services.now();
  Timer? _next;

  /// How often the day went back, after a flight to the west or because the
  /// clock was wrong.
  var _wentBack = 0;

  @override
  void initState() {
    super.initState();
    _app = AppLifecycleListener(
      onShow: _look,
      onResume: _look,
      onHide: () => _next?.cancel(),
    );
    _wait();
  }

  @override
  void dispose() {
    _next?.cancel();
    _app.dispose();
    super.dispose();
  }

  void _look() {
    final now = context.services.now();
    setState(() {
      if (now.day.compareTo(_now.day) < 0) _wentBack++;
      _now = now;
    });
    _wait();
  }

  /// Until midnight, but never longer than an hour: summer time or another
  /// time zone can move midnight while the app is open.
  void _wait() {
    final now = context.services.now();
    final clock = now.utc.add(Duration(minutes: now.offsetMinutes));
    final midnight = DateTime.utc(clock.year, clock.month, clock.day + 1);
    final left = midnight.difference(clock);
    const hour = Duration(hours: 1);
    _next?.cancel();
    _next = Timer(
      // A moment later, so that the new day has really begun.
      left < hour ? left + const Duration(milliseconds: 20) : hour,
      () => context.services.now().day == _now.day ? _wait() : _look(),
    );
  }

  /// What was read for a later day lacks the oldest workouts of an earlier
  /// one, so everything below starts anew then.
  @override
  Widget build(BuildContext context) => KeyedSubtree(
    key: ValueKey(_wentBack),
    child: widget.builder(context, _now),
  );
}
