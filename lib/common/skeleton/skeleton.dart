import 'dart:math' as math;

import 'package:PiliPlus/common/widgets/route_transition_coordinator.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// Shared flat-color breathing pulse for skeleton placeholders.
///
/// Replaces per-card `ShaderMask(BlendMode.srcATop)` + per-card
/// `AnimationController`s to eliminate GPU `saveLayer` allocations and
/// automatically pauses while route/tab transitions are active.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, required this.child});

  final Widget child;

  static Color colorOf(BuildContext context, [Color? baseColor]) {
    final colorScheme = ColorScheme.of(context);
    final base = baseColor ?? colorScheme.onInverseSurface;
    final pulse =
        context.dependOnInheritedWidgetOfExactType<_SkeletonPulseScope>()?.pulse ??
            0.0;
    if (pulse <= 0.001) {
      return base;
    }
    return Color.lerp(base, colorScheme.surface, pulse * 0.32)!;
  }

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> {
  @override
  void initState() {
    super.initState();
    _SkeletonPulseDriver.instance.addSubscriber();
  }

  @override
  void dispose() {
    _SkeletonPulseDriver.instance.removeSubscriber();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: _SkeletonPulseDriver.instance.progress,
      child: widget.child,
      builder: (context, pulse, child) => _SkeletonPulseScope(
        pulse: pulse,
        child: child!,
      ),
    );
  }
}

class _SkeletonPulseScope extends InheritedWidget {
  const _SkeletonPulseScope({
    required this.pulse,
    required super.child,
  });

  final double pulse;

  @override
  bool updateShouldNotify(_SkeletonPulseScope oldWidget) =>
      oldWidget.pulse != pulse;
}

final class _SkeletonPulseDriver {
  _SkeletonPulseDriver._();

  static final instance = _SkeletonPulseDriver._();

  static const int _periodMs = 1400;
  static const int _minFrameIntervalMs = 33;

  final ValueNotifier<double> progress = ValueNotifier<double>(0.0);

  int _subscribers = 0;
  Ticker? _ticker;
  int _lastUpdateMs = -_minFrameIntervalMs;
  bool _listeningCoordinator = false;

  void addSubscriber() {
    _subscribers++;
    if (!_listeningCoordinator) {
      _listeningCoordinator = true;
      RouteTransitionCoordinator.instance.listenable.addListener(
        _syncTickerState,
      );
    }
    _syncTickerState();
  }

  void removeSubscriber() {
    if (_subscribers > 0) {
      _subscribers--;
    }
    if (_subscribers == 0 && _listeningCoordinator) {
      _listeningCoordinator = false;
      RouteTransitionCoordinator.instance.listenable.removeListener(
        _syncTickerState,
      );
    }
    _syncTickerState();
  }

  void _syncTickerState() {
    final shouldRun =
        _subscribers > 0 && !RouteTransitionCoordinator.instance.isTransitioning;
    if (shouldRun) {
      if (_ticker == null) {
        _lastUpdateMs = -_minFrameIntervalMs;
        _ticker = Ticker(_onTick)..start();
      }
    } else {
      _stopTicker();
    }
  }

  void _onTick(Duration elapsed) {
    final elapsedMs = elapsed.inMilliseconds;
    if (elapsedMs - _lastUpdateMs < _minFrameIntervalMs) {
      return;
    }
    _lastUpdateMs = elapsedMs;
    final phase = (elapsedMs % _periodMs) / _periodMs;
    progress.value = 0.5 - 0.5 * math.cos(phase * 2 * math.pi);
  }

  void _stopTicker() {
    final ticker = _ticker;
    _ticker = null;
    if (ticker != null) {
      ticker
        ..stop()
        ..dispose();
    }
  }
}
