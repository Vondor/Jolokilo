// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../app/stored.dart';
import '../../platform/share/shared_files.dart';
import 'open_page.dart';

/// Shows what is in a file that came from outside, whatever page is open: also
/// if the app was only started for it, and during a workout, which goes on
/// below. The next file takes the place of one the user is still looking at.
class OpenKeeper extends StatefulWidget {
  const OpenKeeper({required this.child, super.key});

  final Widget child;

  @override
  State<OpenKeeper> createState() => _OpenKeeperState();
}

class _OpenKeeperState extends State<OpenKeeper> {
  late final SharedFiles _files = context.services.sharedFiles;
  late final AppLifecycleListener _phone;
  Route<void>? _open;

  @override
  void initState() {
    super.initState();
    _files.listen(() => unawaited(_look()));
    // Should Android's word that a file has come ever be missed.
    _phone = AppLifecycleListener(onResume: () => unawaited(_look()));
    unawaited(_look());
  }

  Future<void> _look() async {
    final String? address;
    try {
      address = await _files.waiting();
    } catch (error, trace) {
      reportToConsole(error, trace);
      return;
    }
    if (address == null || !mounted) return;
    final navigator = Navigator.of(context);
    final before = _open;
    final route = _open = MaterialPageRoute<void>(
      builder: (_) => OpenPage(address!),
    );
    navigator.push(route).ignore();
    if (before != null && before.isActive) navigator.removeRoute(before);
  }

  @override
  void dispose() {
    _files.listen(null);
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
