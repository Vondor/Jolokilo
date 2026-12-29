// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../../app/services.dart';
import '../../../app/settings.dart';
import '../../../app/stored.dart';
import '../../../domain/workout/times.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../platform/rest/rest_notice.dart';
import '../../../platform/rest/rest_signal.dart';
import 'rest_texts.dart';

/// Keeps the notifications as the database says, for as long as the app is
/// open: whatever page starts, changes or ends a rest, corrects a set or
/// finishes the workout, needs to do nothing for it.
class RestKeeper extends StatefulWidget {
  const RestKeeper({required this.child, super.key});

  final Widget child;

  @override
  State<RestKeeper> createState() => _RestKeeperState();
}

class _RestKeeperState extends State<RestKeeper> {
  late final AppServices _services = context.services;
  late final RestSignal? _signal = _services.restSignal;
  late final StreamSubscription<void> _changes;
  late final AppLifecycleListener _phone;
  late AppLocalizations _texts;
  late bool _vibrates;

  /// What was last given to Android.
  RestNotice? _sent;

  /// Android may show something this object knows nothing about.
  var _isSure = false;
  var _asked = 0;
  Timer? _end;

  @override
  void initState() {
    super.initState();
    _changes = _services.database.changes.listen((_) => unawaited(_sync()));
    _phone = AppLifecycleListener(onResume: () => unawaited(_comeBack()));
    _signal?.listen(_notice);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _texts = AppLocalizations.of(context);
    _vibrates = context.settings.restVibrates;
    unawaited(_sync());
  }

  @override
  void dispose() {
    _signal?.listen(null);
    unawaited(_changes.cancel());
    _phone.dispose();
    _end?.cancel();
    super.dispose();
  }

  /// A button of the notification has stored something.
  Future<void> _notice() async {
    try {
      await _services.database.noticeOutsideChanges();
    } catch (error, trace) {
      reportToConsole(error, trace);
    }
  }

  /// Meanwhile a set may have been stored by the notification, and the user
  /// may have allowed or forbidden something in Android's settings.
  Future<void> _comeBack() async {
    if (_signal == null) return;
    _isSure = false;
    await _notice();
    await _sync();
  }

  Future<void> _sync() async {
    final signal = _signal;
    if (signal == null) return;
    final number = ++_asked;
    try {
      final view = await _services.workouts.running();
      // An older answer must not cover a newer one.
      if (!mounted || number != _asked) return;
      final notice = view == null
          ? null
          : restNoticeOf(view, _texts, vibrates: _vibrates);
      _end?.cancel();
      if (notice == null) {
        if (_isSure && _sent == null) return;
        _isSure = true;
        _sent = null;
        return await signal.clear();
      }
      final left = view!.rest!.left(_services.now().utc);
      if (left == Duration.zero) {
        // Its signal is there, and stays until the next set. But the user who
        // just took the last seconds off needs none.
        final wasShortened = _sent != null && _sent!.ends != notice.ends;
        _sent = notice;
        if (wasShortened) await signal.clear();
        return;
      }
      // A moment later, so that the end has really come on every clock.
      _end = Timer(
        left + const Duration(milliseconds: 20),
        () => unawaited(_over(signal, vibrates: notice.vibrates)),
      );
      if (_isSure && _sent?.text == notice.text) return;
      _isSure = true;
      _sent = notice;
      await signal.show(notice);
    } catch (error, trace) {
      reportToConsole(error, trace);
    }
  }

  /// With the app on the screen the signal is always on time, also if the user
  /// allowed nothing.
  Future<void> _over(RestSignal signal, {required bool vibrates}) async {
    try {
      if ((await signal.permissions()).notifications) {
        await signal.over();
      } else if (vibrates &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        await HapticFeedback.vibrate();
      }
    } catch (error, trace) {
      reportToConsole(error, trace);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
