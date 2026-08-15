import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter/foundation.dart' show ValueListenable, ValueNotifier;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/scheduler.dart';
import 'package:get/get_navigation/src/routes/default_route.dart';

const seamlessVideoTransitionDuration = Duration(milliseconds: 400);
const seamlessVideoTransitionCurve = Cubic(0.32, 0.72, 0, 1);
const seamlessVideoTransitionReverseCurve = FlippedCurve(
  seamlessVideoTransitionCurve,
);

class SeamlessVideoPageRoute<T> extends GetPageRoute<T> {
  SeamlessVideoPageRoute({
    required Widget Function() pageBuilder,
    required RouteSettings settings,
    required this.transitionTag,
  }) : super(
         page: pageBuilder,
         routeName: settings.name,
         settings: settings,
       );

  final String transitionTag;

  @override
  Duration get transitionDuration => seamlessVideoTransitionDuration;

  @override
  Duration get reverseTransitionDuration => seamlessVideoTransitionDuration;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => AnimatedBuilder(
    animation: animation,
    child: child,
    builder: (context, child) {
      final isReturning = animation.status == AnimationStatus.reverse;
      if (!isReturning) {
        return child!;
      }

      final progress = (1 - animation.value).clamp(0.0, 1.0);
      final pageProgress = Curves.easeOutCubic.transform(progress);
      return IgnorePointer(
        ignoring: true,
        child: Opacity(
          opacity: seamlessVideoTransitionReverseCurve.transform(
            animation.value,
          ),
          child: Transform.translate(
            offset: Offset(0, 8 * pageProgress),
            child: Transform.scale(
              alignment: Alignment.topCenter,
              scale: 1 - 0.015 * pageProgress,
              child: child,
            ),
          ),
        ),
      );
    },
  );

  @override
  TickerFuture didPush() => super.didPush()
    ..then<void>(
      (_) => SeamlessVideoTransitionCoordinator.instance.markArrived(
        transitionTag,
      ),
    );

  @override
  bool didPop(T? result) {
    final didPop = super.didPop(result);
    if (didPop) {
      SeamlessVideoTransitionCoordinator.instance
        ..ensureSource(transitionTag)
        ..beginReturning(transitionTag);
    }
    return didPop;
  }

  @override
  void dispose() {
    SeamlessVideoTransitionCoordinator.instance.complete(transitionTag);
    super.dispose();
  }
}

final class SeamlessVideoTransitionCoordinator {
  SeamlessVideoTransitionCoordinator._();

  static final instance = SeamlessVideoTransitionCoordinator._();

  final Set<_SeamlessVideoTransitionSourceState> _sources = {};
  final Map<String, _ActiveSeamlessVideoTransition> _activeTransitions = {};
  Offset? _lastPointerPosition;
  bool _reattachScheduled = false;

  void recordPointerDown(PointerDownEvent event) {
    _lastPointerPosition = event.position;
  }

  void _register(_SeamlessVideoTransitionSourceState source) {
    _sources.add(source);
    _scheduleReattach();
  }

  void _unregister(_SeamlessVideoTransitionSourceState source) {
    _sources.remove(source);
    var needsReattach = false;
    for (final transition in _activeTransitions.values) {
      if (identical(transition.source, source)) {
        transition.source = null;
        needsReattach = true;
      }
    }
    if (needsReattach) {
      _scheduleReattach();
    }
  }

  void _sourceUpdated(_SeamlessVideoTransitionSourceState source) {
    var needsReattach = false;
    for (final transition in _activeTransitions.values) {
      if (identical(transition.source, source) &&
          transition.cover != source.widget.cover) {
        transition.source = null;
        source._deactivateHero(transition.tag);
        needsReattach = true;
      }
    }
    if (needsReattach) {
      _scheduleReattach();
    }
  }

  void _scheduleReattach() {
    if (_reattachScheduled || _activeTransitions.isEmpty) {
      return;
    }
    _reattachScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _reattachScheduled = false;
      for (final tag in _activeTransitions.keys.toList(growable: false)) {
        ensureSource(tag);
      }
    });
  }

  Future<String?> prepare(String? cover) async {
    if (!Pref.seamlessVideoTransition || cover == null || cover.isEmpty) {
      return null;
    }

    final source = _findSource(cover, anchor: _lastPointerPosition);
    if (source == null) {
      return null;
    }
    final sourceRect = source.globalRect;
    if (sourceRect == null) {
      return null;
    }
    final snapshot = await source.capture();
    if (snapshot == null || !source.mounted || source.widget.cover != cover) {
      snapshot?.dispose();
      return null;
    }

    final tag =
        'seamless-video-${identityHashCode(source)}-'
        '${DateTime.now().microsecondsSinceEpoch}';
    _activeTransitions[tag] = _ActiveSeamlessVideoTransition(
      tag: tag,
      cover: cover,
      anchor: sourceRect.center,
      borderRadius: source.widget.borderRadius,
      snapshot: snapshot,
      source: source,
    );
    source._activateHero(tag);

    await SchedulerBinding.instance.endOfFrame;
    if (!ensureSource(tag)) {
      complete(tag);
      return null;
    }
    return tag;
  }

  Future<void> waitForArrival(String? tag) =>
      _activeTransitions[tag]?.arrival.future ?? Future<void>.value();

  void markArrived(String tag) {
    final arrival = _activeTransitions[tag]?.arrival;
    if (arrival != null && !arrival.isCompleted) {
      arrival.complete();
    }
  }

  ValueListenable<bool>? isReturning(String? tag) =>
      _activeTransitions[tag]?.isReturning;

  void beginReturning(String tag) {
    final isReturning = _activeTransitions[tag]?.isReturning;
    if (isReturning != null) {
      isReturning.value = true;
    }
  }

  void complete(String? tag) {
    if (tag == null) {
      return;
    }
    final transition = _activeTransitions.remove(tag);
    transition?.source?._deactivateHero(tag);
    transition?.isReturning.dispose();
    transition?.snapshot.dispose();
  }

  bool ensureSource(String? tag) {
    if (tag == null) {
      return false;
    }
    final transition = _activeTransitions[tag];
    if (transition == null) {
      return false;
    }
    final currentSource = transition.source;
    if (currentSource?.mounted == true && currentSource?._tag == tag) {
      return true;
    }

    if (currentSource?.mounted == true) {
      currentSource!._deactivateHero(tag);
    }
    transition.source = null;
    final source = _findSource(
      transition.cover,
      anchor: transition.anchor,
      activeTag: tag,
    );
    if (source == null) {
      return false;
    }
    transition.source = source;
    source._activateHero(tag);
    return true;
  }

  _SeamlessVideoTransitionSourceState? _findSource(
    String cover, {
    required Offset? anchor,
    String? activeTag,
  }) {
    _SeamlessVideoTransitionSourceState? bestSource;
    var bestDistance = double.infinity;

    for (final source in _sources) {
      if (!source.mounted ||
          (source._tag != null && source._tag != activeTag) ||
          source.widget.cover != cover) {
        continue;
      }
      final rect = source.globalRect;
      if (rect == null || rect.isEmpty) {
        continue;
      }
      final screen = Offset.zero & MediaQuery.sizeOf(source.context);
      if (!rect.overlaps(screen)) {
        continue;
      }

      final distance = anchor == null ? 0.0 : _distanceSquared(anchor, rect);
      if (distance < bestDistance) {
        bestDistance = distance;
        bestSource = source;
      }
    }
    return bestSource;
  }

  static double _distanceSquared(Offset point, Rect rect) {
    final dx = point.dx < rect.left
        ? rect.left - point.dx
        : point.dx > rect.right
        ? point.dx - rect.right
        : 0.0;
    final dy = point.dy < rect.top
        ? rect.top - point.dy
        : point.dy > rect.bottom
        ? point.dy - rect.bottom
        : 0.0;
    return dx * dx + dy * dy;
  }
}

final class _ActiveSeamlessVideoTransition {
  _ActiveSeamlessVideoTransition({
    required this.tag,
    required this.cover,
    required this.anchor,
    required this.borderRadius,
    required this.snapshot,
    required this.source,
  });

  final String tag;
  final String cover;
  final Offset anchor;
  final BorderRadius borderRadius;
  final ui.Image snapshot;
  final Completer<void> arrival = Completer<void>();
  final ValueNotifier<bool> isReturning = ValueNotifier(false);
  _SeamlessVideoTransitionSourceState? source;
}

class SeamlessVideoTransitionSource extends StatefulWidget {
  const SeamlessVideoTransitionSource({
    super.key,
    required this.cover,
    required this.borderRadius,
    required this.child,
  });

  final String cover;
  final BorderRadius borderRadius;
  final Widget child;

  @override
  State<SeamlessVideoTransitionSource> createState() =>
      _SeamlessVideoTransitionSourceState();
}

class _SeamlessVideoTransitionSourceState
    extends State<SeamlessVideoTransitionSource> {
  final _captureKey = GlobalKey();
  String? _tag;

  Future<ui.Image?> capture() async {
    final renderObject =
        _captureKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (renderObject == null || !renderObject.attached) {
      return null;
    }
    try {
      final size = renderObject.size;
      if (size.isEmpty) {
        return null;
      }
      const maxSnapshotPixels = 1500000.0;
      final devicePixelRatio = View.of(context).devicePixelRatio;
      final maxPixelRatio = math.sqrt(
        maxSnapshotPixels / (size.width * size.height),
      );
      return await renderObject.toImage(
        pixelRatio: math.min(devicePixelRatio, math.max(1.0, maxPixelRatio)),
      );
    } catch (_) {
      return null;
    }
  }

  Rect? get globalRect {
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox ||
        !renderObject.attached ||
        !renderObject.hasSize) {
      return null;
    }
    return renderObject.localToGlobal(Offset.zero) & renderObject.size;
  }

  @override
  void initState() {
    super.initState();
    SeamlessVideoTransitionCoordinator.instance._register(this);
  }

  @override
  void dispose() {
    SeamlessVideoTransitionCoordinator.instance._unregister(this);
    super.dispose();
  }

  @override
  void didUpdateWidget(SeamlessVideoTransitionSource oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cover != widget.cover) {
      SeamlessVideoTransitionCoordinator.instance._sourceUpdated(this);
    }
  }

  void _activateHero(String tag) {
    if (mounted) {
      setState(() => _tag = tag);
    }
  }

  void _deactivateHero(String tag) {
    if (mounted && _tag == tag) {
      setState(() => _tag = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final frame = _SeamlessCoverFrame(
      borderRadius: widget.borderRadius,
      child: RepaintBoundary(key: _captureKey, child: widget.child),
    );
    if (_tag case final tag?) {
      return Hero(
        tag: tag,
        createRectTween: _createRectTween,
        flightShuttleBuilder: _buildFlightShuttle,
        curve: seamlessVideoTransitionCurve,
        reverseCurve: seamlessVideoTransitionReverseCurve,
        transitionOnUserGestures: true,
        child: frame,
      );
    }
    return frame;
  }
}

class _SeamlessCoverFrame extends StatelessWidget {
  const _SeamlessCoverFrame({
    required this.borderRadius,
    required this.child,
  });

  final BorderRadius borderRadius;
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: borderRadius,
    child: child,
  );
}

class SeamlessVideoTransitionDestination extends StatelessWidget {
  const SeamlessVideoTransitionDestination({
    super.key,
    required this.tag,
    required this.child,
  });

  final String tag;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Hero(
      tag: tag,
      createRectTween: _createRectTween,
      flightShuttleBuilder: _buildFlightShuttle,
      curve: seamlessVideoTransitionCurve,
      reverseCurve: seamlessVideoTransitionReverseCurve,
      transitionOnUserGestures: true,
      child: child,
    ),
  );
}

class SeamlessVideoTransitionSnapshot extends StatelessWidget {
  const SeamlessVideoTransitionSnapshot({
    super.key,
    required this.tag,
    this.opacity,
  });

  final String tag;
  final Animation<double>? opacity;

  @override
  Widget build(BuildContext context) {
    final snapshot = SeamlessVideoTransitionCoordinator
        .instance
        ._activeTransitions[tag]
        ?.snapshot;
    return snapshot == null
        ? const SizedBox.shrink()
        : RawImage(
            image: snapshot,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.low,
            opacity: opacity,
          );
  }
}

Tween<Rect?> _createRectTween(Rect? begin, Rect? end) =>
    _SeamlessRectTween(begin: begin, end: end);

Widget _buildFlightShuttle(
  BuildContext flightContext,
  Animation<double> animation,
  HeroFlightDirection direction,
  BuildContext fromHeroContext,
  BuildContext toHeroContext,
) {
  final hero =
      (direction == HeroFlightDirection.push
              ? fromHeroContext.widget
              : toHeroContext.widget)
          as Hero;
  final transition =
      SeamlessVideoTransitionCoordinator.instance._activeTransitions[hero.tag];
  final sourceBorderRadius = transition?.borderRadius ?? Style.mdRadius;
  final snapshot = transition?.snapshot;
  final image = snapshot == null
      ? RepaintBoundary(child: hero.child)
      : RawImage(
          image: snapshot,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.low,
        );
  return AnimatedBuilder(
    animation: animation,
    child: image,
    builder: (context, child) {
      final progress = animation.value;
      return ClipRRect(
        borderRadius: BorderRadius.lerp(
          sourceBorderRadius,
          BorderRadius.zero,
          progress,
        )!,
        child: child,
      );
    },
  );
}

final class _SeamlessRectTween extends RectTween {
  _SeamlessRectTween({super.begin, super.end});

  @override
  Rect? lerp(double t) => Rect.lerp(begin, end, t);
}
