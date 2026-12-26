import 'dart:async';

import 'package:flutter/foundation.dart'
    show ValueListenable, ValueNotifier, visibleForTesting;
import 'package:flutter/rendering.dart'
    show BoxHitTestResult, PipelineOwner, RenderProxyBox;
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Tracks active route and main-tab transitions so list data commits and
/// ambient skeleton animations can avoid competing with transition frames.
final class RouteTransitionCoordinator {
  RouteTransitionCoordinator._();

  static final instance = RouteTransitionCoordinator._();

  static const Duration defaultTimeout = Duration(milliseconds: 650);

  final Map<Object, _TrackedTransition> _tracked = {};
  final ValueNotifier<bool> _isTransitioning = ValueNotifier<bool>(false);
  final List<Completer<void>> _waiters = [];

  bool _debugForceTransitioning = false;

  bool get isTransitioning => _isTransitioning.value;

  ValueListenable<bool> get listenable => _isTransitioning;

  Future<void> waitForTransitionEnd() {
    if (!isTransitioning) {
      return Future<void>.value();
    }
    final completer = Completer<void>();
    _waiters.add(completer);
    return completer.future;
  }

  void trackRoute(
    Route<dynamic>? route, {
    Duration timeout = defaultTimeout,
  }) {
    if (route is! ModalRoute<dynamic>) {
      return;
    }
    final animation = route.animation;
    trackAnimation(route, animation, timeout: timeout);
    if (animation != null && animation.status == AnimationStatus.dismissed) {
      scheduleMicrotask(() {
        if (animation.isAnimating) {
          trackAnimation(route, animation, timeout: timeout);
        }
      });
    }
  }

  void trackAnimation(
    Object token,
    Animation<double>? animation, {
    Duration timeout = defaultTimeout,
  }) {
    if (animation == null || !animation.isAnimating) {
      untrack(token);
      return;
    }

    final existing = _tracked[token];
    if (existing != null && identical(existing.animation, animation)) {
      existing.resetTimer(timeout, () => untrack(token));
      return;
    }
    existing?.dispose();

    void handleStatus(AnimationStatus status) {
      if (!status.isAnimating) {
        untrack(token);
      }
    }

    final tracked = _TrackedTransition(
      animation: animation,
      statusListener: handleStatus,
    );
    animation.addStatusListener(handleStatus);
    tracked.resetTimer(timeout, () => untrack(token));
    _tracked[token] = tracked;
    _syncState();
  }

  void untrack(Object? token) {
    if (token == null) {
      return;
    }
    final removed = _tracked.remove(token);
    if (removed == null) {
      return;
    }
    removed.dispose();
    _syncState();
  }

  bool _waiterFlushScheduled = false;

  void _syncState() {
    final next = _debugForceTransitioning || _tracked.isNotEmpty;
    if (_isTransitioning.value == next) {
      return;
    }
    _isTransitioning.value = next;
    if (!next && _waiters.isNotEmpty) {
      if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.idle) {
        _flushWaiters();
      } else if (!_waiterFlushScheduled) {
        _waiterFlushScheduled = true;
        SchedulerBinding.instance.addPostFrameCallback((_) {
          _waiterFlushScheduled = false;
          if (!isTransitioning) {
            _flushWaiters();
          }
        });
      }
    }
  }

  void _flushWaiters() {
    if (_waiters.isEmpty) {
      return;
    }
    final pending = List<Completer<void>>.from(_waiters);
    _waiters.clear();
    for (final completer in pending) {
      if (!completer.isCompleted) {
        completer.complete();
      }
    }
  }

  @visibleForTesting
  void debugSetTransitioning(bool value) {
    _debugForceTransitioning = value;
    _syncState();
  }

  @visibleForTesting
  void debugReset() {
    for (final tracked in _tracked.values) {
      tracked.dispose();
    }
    _tracked.clear();
    _debugForceTransitioning = false;
    _syncState();
  }
}

final class _TrackedTransition {
  _TrackedTransition({
    required this.animation,
    required this.statusListener,
  });

  final Animation<double> animation;
  final AnimationStatusListener statusListener;
  Timer? _timer;

  void resetTimer(Duration timeout, VoidCallback onTimeout) {
    _timer?.cancel();
    _timer = Timer(timeout, onTimeout);
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
    animation.removeStatusListener(statusListener);
  }
}

/// Observes navigator pushes/pops/replaces/removes and reports active route
/// animations to [RouteTransitionCoordinator].
class RouteTransitionObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    RouteTransitionCoordinator.instance.trackRoute(route);
    super.didPush(route, previousRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    RouteTransitionCoordinator.instance.trackRoute(route);
    super.didPop(route, previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    RouteTransitionCoordinator.instance
      ..untrack(oldRoute)
      ..trackRoute(newRoute);
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    RouteTransitionCoordinator.instance.untrack(route);
    super.didRemove(route, previousRoute);
  }
}

/// Skips painting [child] without relayout or unmounting while [occluded] is
/// true, allowing fully covered routes (and their backdrop filters) to stop
/// rasterizing.
class OccludableRouteChild extends SingleChildRenderObjectWidget {
  const OccludableRouteChild({
    super.key,
    required this.occluded,
    required super.child,
  });

  final ValueListenable<bool> occluded;

  @override
  RenderOccludableRouteChild createRenderObject(BuildContext context) {
    return RenderOccludableRouteChild(occluded);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    RenderOccludableRouteChild renderObject,
  ) {
    renderObject.occluded = occluded;
  }
}

class RenderOccludableRouteChild extends RenderProxyBox {
  RenderOccludableRouteChild(this._occluded);

  ValueListenable<bool> _occluded;
  ValueListenable<bool> get occluded => _occluded;
  set occluded(ValueListenable<bool> value) {
    if (identical(_occluded, value)) {
      return;
    }
    if (attached) {
      _occluded.removeListener(_handleOcclusionChanged);
    }
    _occluded = value;
    if (attached) {
      _occluded.addListener(_handleOcclusionChanged);
    }
    markNeedsPaint();
  }

  void _handleOcclusionChanged() {
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _occluded.addListener(_handleOcclusionChanged);
  }

  @override
  void detach() {
    _occluded.removeListener(_handleOcclusionChanged);
    super.detach();
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (_occluded.value) {
      return false;
    }
    return super.hitTest(result, position: position);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_occluded.value) {
      return;
    }
    super.paint(context, offset);
  }
}
