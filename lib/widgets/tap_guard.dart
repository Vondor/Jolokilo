// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// Keeps a quick second tap from landing on what has just appeared.
///
/// The one guard for the whole app: `JolokiloApp` puts it around all pages, and
/// it notices by itself when a page, a question or a sheet opens or closes. A
/// page only has to call [changed] when a button gets another meaning while the
/// page stays open.
///
/// Two times count from the moment the new page or button is drawn. Ignored
/// taps never make them longer. Both are our own choice, tried with taps 60 to
/// 1000 ms apart:
///
/// - [everywhere]: nobody can have read the new page yet.
/// - [samePlace]: a tap where the finger already was is most likely the second
///   one of a slow double tap. A tap anywhere else counts again.
///
/// Only taps are ignored: a finger that moves scrolls the new page at once, and
/// one that stays down for half a second means it.
///
/// A screen reader or a keyboard does not tap a place, so nothing it does is
/// ignored.
final class TapGuard extends NavigatorObserver {
  /// Longer than a double tap (Android allows 300 ms between its two taps).
  static const everywhere = Duration(milliseconds: 500);

  /// Longer than three quick taps.
  static const samePlace = Duration(seconds: 1);

  /// How far apart two taps on the same place can be: the size of a button.
  static const _finger = 48.0;

  /// The one the page of [context] is in; null outside the app.
  static TapGuard? of(BuildContext context) =>
      Navigator.of(context).widget.observers.whereType<TapGuard>().firstOrNull;

  Timer? _everywhereTimer;
  Timer? _samePlaceTimer;
  var _ignoresEverywhere = false;
  var _ignoresSamePlace = false;
  var _isDisposed = false;

  Offset? _lastTap;
  var _lastWasBack = false;

  /// A button now means something else, or is there only now. Leave
  /// [alsoLater] on if a tap on it stores or ends something: then the same
  /// place is ignored for [samePlace], otherwise only for [everywhere].
  void changed({bool alsoLater = true}) {
    _everywhereTimer?.cancel();
    _ignoresEverywhere = true;
    if (alsoLater) {
      _samePlaceTimer?.cancel();
      _ignoresSamePlace = true;
    }
    // Not from now on: a slow phone may need a while to draw the new page, and
    // the second tap would wait in the queue for it.
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        if (_isDisposed) return;
        _everywhereTimer?.cancel();
        _everywhereTimer = Timer(everywhere, () => _ignoresEverywhere = false);
        if (!alsoLater) return;
        _samePlaceTimer?.cancel();
        _samePlaceTimer = Timer(samePlace, () => _ignoresSamePlace = false);
      })
      ..ensureVisualUpdate();
  }

  void dispose() {
    _isDisposed = true;
    _everywhereTimer?.cancel();
    _samePlaceTimer?.cancel();
  }

  bool _ignores(Offset place) =>
      _ignoresEverywhere ||
      _ignoresSamePlace &&
          // Going back several pages is one tap after the other on the arrow.
          !_lastWasBack &&
          _lastTap != null &&
          (place - _lastTap!).distance <= _finger;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    // The first page of the app follows no tap.
    if (previousRoute != null) changed();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => changed();

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      changed();

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      changed();
}

/// Around everything that [guard] protects.
class TapGuardArea extends SingleChildRenderObjectWidget {
  const TapGuardArea({required this.guard, required super.child, super.key});

  final TapGuard guard;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderArea(guard);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) => (renderObject as _RenderArea).guard = guard;
}

/// Around the arrow that leads one page back.
class BackTap extends MetaData {
  const BackTap({required super.child, super.key}) : super(metaData: _mark);

  static const _mark = Object();
}

class _RenderArea extends RenderProxyBox {
  _RenderArea(this.guard);

  TapGuard guard;
  final _nothing = _TapOnNothing();

  @override
  void dispose() {
    _nothing.dispose();
    super.dispose();
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position)) return false;
    if (guard._ignores(position)) {
      hitTestChildren(result, position: position);
      result.add(_Ignored(this, position));
      return true;
    }
    hitTestChildren(result, position: position);
    final isBack = result.path.any(
      (it) => switch (it.target) {
        RenderMetaData(:final metaData) => metaData == BackTap._mark,
        _ => false,
      },
    );
    result.add(_Counts(this, position, isBack: isBack));
    return true;
  }

  @override
  void handleEvent(PointerEvent event, covariant HitTestEntry entry) {
    if (event is! PointerDownEvent) return;
    if (entry is _Ignored) _nothing.addPointer(event);
    if (entry is! _Counts) return;
    guard
      .._lastTap = entry.localPosition
      .._lastWasBack = entry.isBack;
  }
}

/// A place whose tap is not ignored.
class _Counts extends BoxHitTestEntry {
  _Counts(super.target, super.localPosition, {required this.isBack});

  final bool isBack;
}

/// A place whose tap is ignored.
class _Ignored extends BoxHitTestEntry {
  _Ignored(super.target, super.localPosition);
}

/// Takes a tap away from every button below it, by claiming the finger as soon
/// as it is lifted. Whoever claims it before, because the finger has moved,
/// keeps it.
class _TapOnNothing extends OneSequenceGestureRecognizer {
  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerUpEvent) {
      resolvePointer(event.pointer, GestureDisposition.accepted);
    }
    stopTrackingIfPointerNoLongerDown(event);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {}

  @override
  String get debugDescription => 'tap on nothing';
}
