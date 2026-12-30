// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../domain/model/moment.dart';

/// Builds again when the app comes back to the front: then it can be another
/// day, and the last 7 days are others, although nothing was stored.
class Today extends StatefulWidget {
  const Today({required this.builder, super.key});

  final Widget Function(BuildContext context, Moment now) builder;

  @override
  State<Today> createState() => _TodayState();
}

class _TodayState extends State<Today> {
  late final AppLifecycleListener _app;

  @override
  void initState() {
    super.initState();
    _app = AppLifecycleListener(onResume: () => setState(() {}));
  }

  @override
  void dispose() {
    _app.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, context.services.now());
}
