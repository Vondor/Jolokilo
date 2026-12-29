// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'services.dart';

/// Shows something from the database and reads it again after every change.
///
///     Stored(
///       read: (services) => PlanStore(services.database).read(),
///       builder: (context, library) => ...
///     )
///
/// [builder] gets null until the first answer is there, which takes a few
/// milliseconds. Never show "nothing here" then. If reading fails, [onError]
/// is shown.
class Stored<T extends Object> extends StatefulWidget {
  const Stored({
    required this.read,
    required this.builder,
    required this.onError,
    super.key,
  });

  /// Always the same question. Another one needs another `key`.
  final Future<T> Function(AppServices services) read;
  final Widget Function(BuildContext context, T? value) builder;
  final WidgetBuilder onError;

  @override
  State<Stored<T>> createState() => _StoredState<T>();
}

class _StoredState<T extends Object> extends State<Stored<T>> {
  late final AppServices _services = context.services;
  late final StreamSubscription<void> _changes;
  var _asked = 0;
  T? _value;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    _changes = _services.database.changes.listen((_) => unawaited(_read()));
    unawaited(_read());
  }

  @override
  void dispose() {
    unawaited(_changes.cancel());
    super.dispose();
  }

  Future<void> _read() async {
    final number = ++_asked;
    T? value;
    try {
      value = await widget.read(_services);
    } catch (error, trace) {
      reportToConsole(error, trace);
    }
    // An older answer must not cover a newer one.
    if (!mounted || number != _asked) return;
    setState(() {
      _failed = value == null;
      // What was there stays, rather than an empty page.
      _value = value ?? _value;
    });
  }

  @override
  Widget build(BuildContext context) => _failed && _value == null
      ? widget.onError(context)
      : widget.builder(context, _value);
}

/// For whoever develops the app. A finished app writes nothing.
void reportToConsole(Object error, StackTrace trace) {
  if (kDebugMode) debugPrint('$error\n$trace');
}
