import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/route_transition_coordinator.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter/foundation.dart'
    show
        ValueListenable,
        ValueNotifier,
        debugPrint,
        kDebugMode,
        visibleForTesting;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/physics.dart' show SpringDescription, SpringSimulation;
import 'package:flutter/rendering.dart'
    show RenderBox, RenderObject, RenderRepaintBoundary;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:get/get_navigation/src/routes/default_route.dart';
import 'package:piliplus_share/resize_image/resize_image_provider.dart'
    show ResizeImageExt;

const seamlessVideoTransitionDuration = Duration(milliseconds: 420);
const seamlessVideoTransitionReverseDuration = Duration(milliseconds: 380);

final Curve seamlessVideoTransitionCurve = _ColorOsSpringCurve.open;
final Curve seamlessVideoTransitionReverseCurve = _ColorOsSpringCurve.close;

enum SeamlessTransitionMode { cardContainer, coverToPlayer }

/// Connects a card's image to its transition source without another download.
class SeamlessVideoCoverSource extends StatefulWidget {
  const SeamlessVideoCoverSource({
    super.key,
    required this.cover,
    required this.provider,
    required this.imageSize,
    this.resizeCacheWidth,
    required this.fit,
    required this.alignment,
    required this.borderRadius,
    this.tint,
    required this.child,
  });

  static bool matches(BuildContext context, String cover) =>
      context
          .dependOnInheritedWidgetOfExactType<_VideoCardSourceScope>()
          ?.cover ==
      cover;

  final String cover;
  final ImageProvider provider;
  final Size imageSize;
  final bool? resizeCacheWidth;
  final BoxFit fit;
  final Alignment alignment;
  final BorderRadius borderRadius;
  final Color? tint;
  final Widget child;

  @override
  State<SeamlessVideoCoverSource> createState() =>
      _SeamlessVideoCoverSourceState();
}

class _SeamlessVideoCoverSourceState extends State<SeamlessVideoCoverSource> {
  _SeamlessVideoCardSourceHostState? _host;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final host = context
        .dependOnInheritedWidgetOfExactType<_VideoCardSourceScope>()
        ?.host;
    if (_host != host) {
      _host?._covers.remove(this);
      _host = host;
      host?._covers.add(this);
    }
  }

  @override
  void dispose() {
    _host?._covers.remove(this);
    super.dispose();
  }

  Future<_VideoTransitionCover?> capture() async {
    final source = widget;
    final rect = _globalPaintRect(context);
    if (rect == null || rect.isEmpty) return null;

    final hasExplicitSize =
        source.imageSize.width > 0 && source.imageSize.height > 0;
    final ImageProvider effectiveProvider;
    if (source.resizeCacheWidth case final cacheWidth?) {
      final resolvedSize = hasExplicitSize ? source.imageSize : rect.size;
      final resized = ResizeImageExt(source.provider);
      if (cacheWidth) {
        resized.width = resolvedSize.width;
      } else {
        resized.height = resolvedSize.height;
      }
      effectiveProvider = resized;
    } else {
      effectiveProvider = source.provider;
    }

    final configuration = createLocalImageConfiguration(
      context,
      size: hasExplicitSize ? source.imageSize : null,
    );
    // Resolve only a decoded image. A pending image must not delay navigation.
    final status = await effectiveProvider.obtainCacheStatus(
      configuration: configuration,
      handleError: (_, _) {},
    );
    if (!mounted ||
        source.provider != widget.provider ||
        source.cover != widget.cover ||
        status == null ||
        status.pending ||
        !(status.live || status.keepAlive)) {
      return null;
    }

    ui.Image? image;
    final listener = ImageStreamListener(
      (info, _) {
        image ??= info.image.clone();
        info.dispose();
      },
      onError: (_, _) {},
    );
    effectiveProvider.resolve(configuration)
      ..addListener(listener)
      ..removeListener(listener);
    final decoded = image;
    return decoded == null
        ? null
        : _VideoTransitionCover(
            image: decoded,
            sourceRect: rect,
            sourceFit: source.fit,
            sourceAlignment: source.alignment,
            sourceRadius: source.borderRadius,
            tint: source.tint,
          );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _VideoTransitionCover {
  const _VideoTransitionCover({
    required this.image,
    required this.sourceRect,
    required this.sourceFit,
    required this.sourceAlignment,
    required this.sourceRadius,
    required this.tint,
  });

  final ui.Image image;
  final Rect sourceRect;
  final BoxFit sourceFit;
  final Alignment sourceAlignment;
  final BorderRadius sourceRadius;
  final Color? tint;

  Size get imageSize => Size(image.width.toDouble(), image.height.toDouble());

  BoxFit playerFit(Size size) =>
      size.height > size.width && image.width > image.height
      ? BoxFit.contain
      : BoxFit.cover;

  Widget playerImage(Size size, Animation<double>? opacity) => RawImage(
    image: image,
    fit: playerFit(size),
    color: tint,
    colorBlendMode: tint == null ? null : BlendMode.modulate,
    filterQuality: FilterQuality.low,
    opacity: opacity,
  );
}

class _VideoCoverFlightPainter extends CustomPainter {
  const _VideoCoverFlightPainter(
    this.cover,
    this.target,
    this.progress, {
    this.clipSourceRadius = true,
  });

  final _VideoTransitionCover cover;
  final Rect target;
  final double progress;
  final bool clipSourceRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final source = cover.sourceRect;
    final imageRect = Offset.zero & cover.imageSize;
    final start = applyBoxFit(cover.sourceFit, cover.imageSize, source.size);
    final end = applyBoxFit(
      cover.playerFit(target.size),
      cover.imageSize,
      target.size,
    );
    final crop = Rect.lerp(
      cover.sourceAlignment.inscribe(start.source, imageRect),
      Alignment.center.inscribe(end.source, imageRect),
      progress,
    )!;
    final destination = Rect.lerp(
      cover.sourceAlignment.inscribe(start.destination, source),
      Alignment.center.inscribe(end.destination, target),
      progress,
    )!;
    final bounds = Rect.lerp(source, target, progress)!;
    final tint = cover.tint;
    canvas.save();
    if (clipSourceRadius) {
      final radius = BorderRadius.lerp(
        cover.sourceRadius,
        BorderRadius.zero,
        progress,
      )!;
      canvas.clipRRect(radius.toRRect(bounds));
    } else {
      canvas.clipRect(bounds);
    }
    if (destination != bounds) {
      canvas.drawRect(bounds, Paint()..color = Colors.black);
    }
    canvas
      ..drawImageRect(
        cover.image,
        crop,
        destination,
        Paint()
          ..filterQuality = FilterQuality.low
          ..colorFilter = tint == null
              ? null
              : ui.ColorFilter.mode(tint, BlendMode.modulate),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_VideoCoverFlightPainter oldDelegate) =>
      oldDelegate.cover != cover ||
      oldDelegate.target != target ||
      oldDelegate.progress != progress ||
      oldDelegate.clipSourceRadius != clipSourceRadius;
}

class _MovingVideoCover extends InheritedWidget {
  const _MovingVideoCover({
    this.hidePlayerBackdrop = false,
    this.entryOpacity = 1.0,
    required super.child,
  });

  final bool hidePlayerBackdrop;
  final double entryOpacity;

  @override
  bool updateShouldNotify(_MovingVideoCover oldWidget) =>
      oldWidget.hidePlayerBackdrop != hidePlayerBackdrop ||
      oldWidget.entryOpacity != entryOpacity;
}

class _SeamlessTransitionStatusBarScope extends InheritedWidget {
  const _SeamlessTransitionStatusBarScope({
    required this.useDarkStatusBarStyle,
    required super.child,
  });

  final bool useDarkStatusBarStyle;

  @override
  bool updateShouldNotify(_SeamlessTransitionStatusBarScope oldWidget) =>
      oldWidget.useDarkStatusBarStyle != useDarkStatusBarStyle;
}

SystemUiOverlayStyle _darkStatusBarOverlayStyle(BuildContext context) =>
    SystemUiOverlayStyle(
      statusBarBrightness: Brightness.dark,
      statusBarIconBrightness: Brightness.light,
      statusBarColor: Colors.transparent,
      systemStatusBarContrastEnforced: false,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness:
          Theme.of(context).brightness == Brightness.dark
          ? Brightness.light
          : Brightness.dark,
    );

class _VideoEntryClipper extends CustomClipper<RRect> {
  const _VideoEntryClipper(this.clip);

  final RRect clip;

  @override
  RRect getClip(Size size) => clip;

  @override
  bool shouldReclip(_VideoEntryClipper oldClipper) => oldClipper.clip != clip;
}

final class _ColorOsSpringCurve extends Curve {
  _ColorOsSpringCurve._({
    required SpringDescription description,
    required double initialVelocity,
    required double durationSeconds,
  }) : _simulation = SpringSimulation(
         description,
         0.0,
         1.0,
         initialVelocity,
       ),
       _durationSeconds = durationSeconds {
    _endValue = _simulation.x(durationSeconds);
  }

  static final open = _ColorOsSpringCurve._(
    description: const SpringDescription(
      mass: 1.0,
      stiffness: 280.0,
      damping: 33.5,
    ),
    initialVelocity: 0.6,
    durationSeconds: 0.42,
  );

  static final close = _ColorOsSpringCurve._(
    description: const SpringDescription(
      mass: 1.0,
      stiffness: 310.0,
      damping: 35.2,
    ),
    initialVelocity: 0.6,
    durationSeconds: 0.38,
  );

  final SpringSimulation _simulation;
  final double _durationSeconds;
  late final double _endValue;

  @override
  double transformInternal(double t) {
    if (t <= 0.0) return 0.0;
    if (t >= 1.0) return 1.0;
    final value = _simulation.x(t * _durationSeconds);
    if (_endValue <= 0.0) {
      return value.clamp(0.0, 1.0);
    }
    return (value / _endValue).clamp(0.0, 1.0);
  }
}

const double _fallbackScreenCornerRadius = 38.0;

BorderRadius _resolveScreenCornerRadius(BuildContext context) {
  final mqRadii = MediaQuery.maybeDisplayCornerRadiiOf(context);
  final view = View.maybeOf(context);
  final mqDpr = MediaQuery.maybeDevicePixelRatioOf(context);
  if (mqRadii != null) {
    if (view != null &&
        view.displayCornerRadii != null &&
        mqDpr != null &&
        mqDpr > 0 &&
        view.devicePixelRatio > 0 &&
        (mqDpr - view.devicePixelRatio).abs() > 0.001) {
      final scale = view.devicePixelRatio / mqDpr;
      return BorderRadius.only(
        topLeft: mqRadii.topLeft * scale,
        topRight: mqRadii.topRight * scale,
        bottomRight: mqRadii.bottomRight * scale,
        bottomLeft: mqRadii.bottomLeft * scale,
      );
    }
    return mqRadii;
  }
  final raw = view?.displayCornerRadii;
  if (raw != null) {
    final dpr = (mqDpr != null && mqDpr > 0)
        ? mqDpr
        : (view!.devicePixelRatio > 0 ? view.devicePixelRatio : 1.0);
    return BorderRadius.only(
      topLeft: Radius.circular(raw.topLeft / dpr),
      topRight: Radius.circular(raw.topRight / dpr),
      bottomRight: Radius.circular(raw.bottomRight / dpr),
      bottomLeft: Radius.circular(raw.bottomLeft / dpr),
    );
  }
  return const BorderRadius.all(Radius.circular(_fallbackScreenCornerRadius));
}

BorderRadius _lerpContainerRadius(
  BorderRadius source,
  BorderRadius screenRadius,
  double p,
) => BorderRadius.lerp(
  source,
  screenRadius,
  Curves.easeOutCubic.transform(p.clamp(0.0, 1.0)),
)!;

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
  final GlobalKey _pageSubtreeKey = GlobalKey();
  final ValueNotifier<bool> _underlyingOccluded = ValueNotifier<bool>(false);

  double _lastVisualProgress = 0.0;
  double? _reverseStartAnimValue;
  double _reverseStartVisualProgress = 1.0;
  AnimationStatus? _lastStatus;
  bool _unhideScheduledOnReturn = false;

  @override
  Duration get transitionDuration => seamlessVideoTransitionDuration;

  @override
  Duration get reverseTransitionDuration =>
      seamlessVideoTransitionReverseDuration;

  static Widget? _suppressSecondaryTransition(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    bool allowSnapshotting,
    Widget? child,
  ) => null;

  Widget? _delegatedOcclusionTransition(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    bool allowSnapshotting,
    Widget? child,
  ) => OccludableRouteChild(
    occluded: _underlyingOccluded,
    child: child,
  );

  @override
  DelegatedTransitionBuilder? get delegatedTransition {
    final transition = SeamlessVideoTransitionCoordinator
        .instance
        ._activeTransitions[transitionTag];
    if (transition == null ||
        transition.mode != SeamlessTransitionMode.coverToPlayer ||
        transition.useFallback) {
      return _suppressSecondaryTransition;
    }
    return _delegatedOcclusionTransition;
  }

  void _syncUnderlyingOcclusion() {
    final ctrl = controller;
    if (ctrl == null || ctrl.status != AnimationStatus.forward) {
      if (_underlyingOccluded.value) {
        _underlyingOccluded.value = false;
      }
      return;
    }
    final transition = SeamlessVideoTransitionCoordinator
        .instance
        ._activeTransitions[transitionTag];
    if (transition == null ||
        transition.arrival.isCompleted ||
        transition.mode != SeamlessTransitionMode.coverToPlayer ||
        transition.useFallback) {
      if (_underlyingOccluded.value) {
        _underlyingOccluded.value = false;
      }
      return;
    }
    final p = _ColorOsSpringCurve.open.transform(ctrl.value.clamp(0.0, 1.0));
    final opacity = Curves.easeOut.transform(
      ((p - 0.06) / 0.54).clamp(0.0, 1.0),
    );
    final next = opacity >= 0.999;
    if (_underlyingOccluded.value != next) {
      _underlyingOccluded.value = next;
    }
  }

  void _handleAnimationStatus(AnimationStatus status) {
    final coordinator = SeamlessVideoTransitionCoordinator.instance;
    switch (status) {
      case AnimationStatus.forward:
        _unhideScheduledOnReturn = false;
        coordinator.setSourceHidden(transitionTag, true);
        RouteTransitionCoordinator.instance.trackRoute(this);
      case AnimationStatus.reverse:
        _unhideScheduledOnReturn = false;
        _underlyingOccluded.value = false;
        coordinator.setSourceHidden(transitionTag, true);
        RouteTransitionCoordinator.instance.trackRoute(this);
      case AnimationStatus.completed:
      case AnimationStatus.dismissed:
        _underlyingOccluded.value = false;
        coordinator.setSourceHidden(transitionTag, false);
        RouteTransitionCoordinator.instance.untrack(this);
    }
  }

  double _computeVisualProgress(Animation<double> animation) {
    final status = animation.status;
    if (status == AnimationStatus.reverse) {
      if (_lastStatus != AnimationStatus.reverse) {
        _reverseStartAnimValue = animation.value > 0.0 ? animation.value : 1.0;
        _reverseStartVisualProgress = _lastVisualProgress;
      }
      final startVal = _reverseStartAnimValue ?? 1.0;
      final u = ((startVal - animation.value) / startVal).clamp(0.0, 1.0);
      final p =
          (_reverseStartVisualProgress *
                  (1.0 - seamlessVideoTransitionReverseCurve.transform(u)))
              .clamp(0.0, 1.0);
      _lastVisualProgress = p;
      _lastStatus = status;
      return p;
    }

    _reverseStartAnimValue = null;
    final p = switch (status) {
      AnimationStatus.completed => 1.0,
      AnimationStatus.dismissed => 0.0,
      _ => seamlessVideoTransitionCurve.transform(
        animation.value.clamp(0.0, 1.0),
      ),
    };
    _lastVisualProgress = p;
    _lastStatus = status;
    return p;
  }

  Rect _resolveTargetPlayerRect(
    BuildContext context,
    Size screenSize, {
    double? resolvedPlayerHeight,
  }) {
    final args = settings.arguments;
    final isVertical = args is Map && args['isVertical'] == true;
    final removeSafeArea =
        SeamlessVideoTransitionCoordinator.instance.debugEnabledOverride != null
        ? false
        : Pref.removeSafeArea;
    final topInset = removeSafeArea
        ? 0.0
        : MediaQuery.viewPaddingOf(context).top;
    final shortestSide = screenSize.shortestSide;
    final minVideoHeight = shortestSide / Style.aspectRatio16x9;
    final maxVideoHeight = math.max(
      screenSize.longestSide * 0.65,
      shortestSide,
    );
    final playerHeight =
        resolvedPlayerHeight != null && resolvedPlayerHeight > 0
        ? resolvedPlayerHeight
        : (isVertical ? maxVideoHeight : minVideoHeight);
    return Rect.fromLTWH(0, topInset, screenSize.width, playerHeight);
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => AnimatedBuilder(
    animation: animation,
    child: KeyedSubtree(key: _pageSubtreeKey, child: child),
    builder: (context, child) {
      if (animation.status == AnimationStatus.completed) {
        _lastVisualProgress = 1;
        if (secondaryAnimation.status == AnimationStatus.dismissed) {
          return child!;
        }
        return super.buildTransitions(
          context,
          kAlwaysCompleteAnimation,
          secondaryAnimation,
          child!,
        );
      }

      final isReversing = animation.status == AnimationStatus.reverse;
      final p = _computeVisualProgress(animation);
      if (isReversing && p <= 0.04 && !_unhideScheduledOnReturn) {
        _unhideScheduledOnReturn = true;
        SchedulerBinding.instance.addPostFrameCallback((_) {
          SeamlessVideoTransitionCoordinator.instance.setSourceHidden(
            transitionTag,
            false,
          );
        });
      }

      final transition = SeamlessVideoTransitionCoordinator
          .instance
          ._activeTransitions[transitionTag];
      final screenSize = MediaQuery.sizeOf(context);
      final screenRect = Offset.zero & screenSize;
      final useFallback =
          transition == null ||
          transition.useFallback ||
          transition.sourceRect == null ||
          transition.sourceViewportSize != screenSize ||
          screenSize.isEmpty;

      final bgProgress = Curves.easeOut.transform(p);
      final scrimAlpha = 0.22 * bgProgress;

      if (transition != null && !transition.arrival.isCompleted) {
        if (useFallback) {
          return FadeTransition(opacity: animation, child: child!);
        }
        final target =
            transition.entryPlayerRect ??
            _resolveTargetPlayerRect(context, screenSize);
        final bounds = Rect.lerp(transition.entryCover.sourceRect, target, p)!;
        if (transition.mode == SeamlessTransitionMode.cardContainer) {
          final rect = Rect.lerp(transition.sourceRect!, screenRect, p)!;
          final radius = _lerpContainerRadius(
            transition.borderRadius,
            _resolveScreenCornerRadius(context),
            p,
          );
          final isStackedTarget =
              target.left <= 0.5 && (screenSize.width - target.right).abs() <= 0.5;
          final darkStatusBarStyle = _darkStatusBarOverlayStyle(context);
          final Widget clippedCard;
          if (isStackedTarget) {
            final dy = math.max(
              bounds.bottom - target.bottom,
              rect.bottom - screenSize.height,
            );
            final headerBottom = math.max(rect.top, bounds.bottom);
            clippedCard = ClipRRect(
              clipper: _VideoEntryClipper(radius.toRRect(rect)),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Transform.translate(
                    offset: Offset(0, dy),
                    child: _MovingVideoCover(child: child!),
                  ),
                  Positioned.fromRect(
                    rect: Rect.fromLTRB(
                      rect.left,
                      rect.top,
                      rect.right,
                      headerBottom,
                    ),
                    child: const ColoredBox(color: Colors.black),
                  ),
                  if (target.top > 0 && bounds.top > rect.top)
                    Positioned.fromRect(
                      rect: Rect.fromLTRB(
                        rect.left,
                        rect.top,
                        rect.right,
                        bounds.top,
                      ),
                      child: AnnotatedRegion<SystemUiOverlayStyle>(
                        value: darkStatusBarStyle,
                        child: const SizedBox.expand(),
                      ),
                    ),
                  // The page's copy becomes visible as soon as this layer leaves.
                  CustomPaint(
                    painter: _VideoCoverFlightPainter(
                      transition.entryCover,
                      target,
                      p,
                      clipSourceRadius: false,
                    ),
                  ),
                ],
              ),
            );
          } else {
            final topBarStripHeight = p * target.top;
            clippedCard = ClipRRect(
              clipper: _VideoEntryClipper(radius.toRRect(rect)),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _MovingVideoCover(
                    hidePlayerBackdrop: true,
                    child: child!,
                  ),
                  if (topBarStripHeight > 0)
                    Positioned.fromRect(
                      rect: Rect.fromLTRB(
                        rect.left,
                        rect.top,
                        rect.right,
                        rect.top + topBarStripHeight,
                      ),
                      child: AnnotatedRegion<SystemUiOverlayStyle>(
                        value: darkStatusBarStyle,
                        child: const ColoredBox(color: Colors.black),
                      ),
                    ),
                  // The page's copy becomes visible as soon as this layer leaves.
                  CustomPaint(
                    painter: _VideoCoverFlightPainter(
                      transition.entryCover,
                      target,
                      p,
                    ),
                  ),
                ],
              ),
            );
          }
          return IgnorePointer(
            child: Stack(
              fit: StackFit.expand,
              children: [
                _buildBackgroundScrim(scrimAlpha),
                clippedCard,
              ],
            ),
          );
        }
        final opacity = Curves.easeOut.transform(
          ((p - 0.06) / 0.54).clamp(0.0, 1.0),
        );
        final scopedEntry = _SeamlessTransitionStatusBarScope(
          useDarkStatusBarStyle: opacity >= 0.5,
          child: _MovingVideoCover(
            entryOpacity: opacity,
            child: child!,
          ),
        );
        return IgnorePointer(
          child: Stack(
            fit: StackFit.expand,
            children: [
              _buildBackgroundScrim(scrimAlpha),
              // The page's copy becomes visible as soon as this layer leaves.
              opacity <= 0.001
                  ? Offstage(offstage: true, child: scopedEntry)
                  : scopedEntry,
              CustomPaint(
                painter: _VideoCoverFlightPainter(
                  transition.entryCover,
                  target,
                  p,
                ),
              ),
            ],
          ),
        );
      }

      if (useFallback) {
        if (!isReversing) {
          return FadeTransition(opacity: animation, child: child!);
        }
        return Stack(
          fit: StackFit.expand,
          children: [
            _buildBackgroundScrim(scrimAlpha),
            IgnorePointer(
              ignoring: true,
              child: Opacity(
                opacity: p.clamp(0.0, 1.0),
                child: Transform.scale(
                  alignment: Alignment.center,
                  scale: 0.92 + 0.08 * p,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(32.0 * (1.0 - p)),
                    child: child,
                  ),
                ),
              ),
            ),
          ],
        );
      }

      final sourceRect = transition.sourceRect!;
      final shadowWeight = math.sin(p * math.pi).clamp(0.0, 1.0);
      final snapshot = transition.snapshot;

      if (transition.mode == SeamlessTransitionMode.coverToPlayer) {
        final Rect playerRect;
        if (isReversing && transition.resolvedPlayerRect != null) {
          playerRect = transition.resolvedPlayerRect!;
        } else if (isReversing &&
            transition.resolvedPlayerHeight != null &&
            transition.resolvedPlayerHeight! > 0) {
          final base = transition.entryPlayerRect;
          playerRect = base != null
              ? Rect.fromLTWH(
                  base.left,
                  base.top,
                  base.width,
                  transition.resolvedPlayerHeight!,
                )
              : _resolveTargetPlayerRect(
                  context,
                  screenSize,
                  resolvedPlayerHeight: transition.resolvedPlayerHeight,
                );
        } else {
          playerRect =
              transition.entryPlayerRect ??
              _resolveTargetPlayerRect(context, screenSize);
        }
        final Rect targetCoverRect;
        if (playerRect.height > playerRect.width &&
            snapshot.width > snapshot.height) {
          final containHeight =
              (playerRect.width * snapshot.height / snapshot.width).clamp(
                0.0,
                playerRect.height,
              );
          targetCoverRect = Rect.fromLTWH(
            playerRect.left,
            playerRect.top + (playerRect.height - containHeight) * 0.5,
            playerRect.width,
            containHeight,
          );
        } else {
          targetCoverRect = playerRect;
        }
        final currentCoverRect = Rect.lerp(sourceRect, targetCoverRect, p)!;
        final currentCoverRadius = BorderRadius.lerp(
          transition.borderRadius,
          BorderRadius.zero,
          Curves.easeOut.transform(p),
        )!;
        final detailOpacity = isReversing
            ? Curves.easeOut.transform(((p - 0.14) / 0.86).clamp(0.0, 1.0))
            : Curves.easeOut.transform(((p - 0.06) / 0.54).clamp(0.0, 1.0));
        final dy = isReversing ? 0.0 : 16.0 * (1.0 - p);
        final scopedDetail = _SeamlessTransitionStatusBarScope(
          useDarkStatusBarStyle: detailOpacity >= 0.5,
          child: child!,
        );
        final translatedDetail = dy == 0.0
            ? scopedDetail
            : Transform.translate(offset: Offset(0, dy), child: scopedDetail);

        return Stack(
          fit: StackFit.expand,
          children: [
            _buildBackgroundScrim(scrimAlpha),
            Positioned.fill(
              child: detailOpacity <= 0.001
                  ? Offstage(offstage: true, child: scopedDetail)
                  : IgnorePointer(
                      ignoring: true,
                      child: detailOpacity >= 0.999
                          ? translatedDetail
                          : Opacity(
                              opacity: detailOpacity,
                              child: translatedDetail,
                            ),
                    ),
            ),
            Positioned.fromRect(
              rect: currentCoverRect,
              child: IgnorePointer(
                ignoring: true,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: currentCoverRadius,
                    boxShadow: shadowWeight <= 0.001 || p > 0.88
                        ? null
                        : [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: 0.16 * shadowWeight,
                              ),
                              blurRadius: 12.0,
                              offset: Offset(0, 4.0 * shadowWeight),
                            ),
                          ],
                  ),
                  child: ClipRRect(
                    borderRadius: currentCoverRadius,
                    child: RawImage(
                      image: snapshot,
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.low,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      }

      // cardContainer mode: unified zero-saveLayer stack for both push and pop.
      final Rect currentRect;
      if (isReversing) {
        final left = ui.lerpDouble(sourceRect.left, screenRect.left, p)!;
        final top = ui.lerpDouble(sourceRect.top, screenRect.top, p)!;
        final width = ui.lerpDouble(sourceRect.width, screenRect.width, p)!;
        final snapshotFitHeight = sourceRect.width > 0
            ? width * (sourceRect.height / sourceRect.width)
            : sourceRect.height;
        final easedHeight = ui.lerpDouble(
          sourceRect.height,
          screenRect.height,
          math.pow(p, 1.65).toDouble(),
        )!;
        final height = math
            .max(snapshotFitHeight, easedHeight)
            .clamp(sourceRect.height, screenRect.height);
        currentRect = Rect.fromLTWH(left, top, width, height);
      } else {
        currentRect = Rect.lerp(sourceRect, screenRect, p)!;
      }
      final currentRadius = _lerpContainerRadius(
        transition.borderRadius,
        _resolveScreenCornerRadius(context),
        p,
      );
      final scale = (currentRect.width / screenSize.width).clamp(0.01, 1.0);

      final scaledDetail = OverflowBox(
        alignment: Alignment.topCenter,
        minWidth: screenSize.width,
        maxWidth: screenSize.width,
        minHeight: screenSize.height,
        maxHeight: screenSize.height,
        child: Transform.scale(
          scale: scale,
          alignment: Alignment.topCenter,
          child: child,
        ),
      );

      final cardOpacity = isReversing
          ? (screenSize.width >= 600
                ? ((0.86 - p) / 0.28).clamp(0.0, 1.0)
                : ((0.62 - p) / 0.34).clamp(0.0, 1.0))
          : (1.0 - ((p - 0.04) / 0.32)).clamp(0.0, 1.0);
      final surfaceColor = transition.cardSurfaceColor;

      return Stack(
        fit: StackFit.expand,
        children: [
          _buildBackgroundScrim(scrimAlpha),
          Positioned.fromRect(
            rect: currentRect,
            child: IgnorePointer(
              ignoring: true,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: currentRadius,
                  boxShadow: shadowWeight <= 0.001 || p > 0.88
                      ? null
                      : [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: 0.14 * shadowWeight,
                            ),
                            blurRadius: 12.0,
                            spreadRadius: 1.0 * shadowWeight,
                            offset: Offset(0, 4.0 * shadowWeight),
                          ),
                        ],
                ),
                child: ClipRRect(
                  borderRadius: currentRadius,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Positioned.fill(
                        child: Offstage(
                          offstage: cardOpacity >= 0.999,
                          child: scaledDetail,
                        ),
                      ),
                      if (cardOpacity > 0.001) ...[
                        Positioned.fill(
                          child: ColoredBox(
                            color: surfaceColor.withValues(alpha: cardOpacity),
                          ),
                        ),
                        Positioned.fill(
                          child: FittedBox(
                            fit: BoxFit.fitWidth,
                            alignment: Alignment.topCenter,
                            child: RawImage(
                              image: snapshot,
                              filterQuality: FilterQuality.low,
                              opacity: AlwaysStoppedAnimation<double>(
                                cardOpacity,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );

  static Widget _buildBackgroundScrim(double scrimAlpha) => scrimAlpha <= 0.001
      ? const SizedBox.shrink()
      : Positioned.fill(
          child: ColoredBox(
            color: Colors.black.withValues(alpha: scrimAlpha),
          ),
        );

  @override
  TickerFuture didPush() {
    controller
      ?..addStatusListener(_handleAnimationStatus)
      ..addListener(_syncUnderlyingOcclusion);
    SeamlessVideoTransitionCoordinator.instance.setSourceHidden(
      transitionTag,
      true,
    );
    final future = super.didPush();
    RouteTransitionCoordinator.instance.trackRoute(this);
    return future..then<void>((_) {
      _underlyingOccluded.value = false;
      SeamlessVideoTransitionCoordinator.instance
        ..setSourceHidden(transitionTag, false)
        ..markArrived(transitionTag);
      RouteTransitionCoordinator.instance.untrack(this);
    });
  }

  @override
  bool didPop(T? result) {
    _underlyingOccluded.value = false;
    final didPop = super.didPop(result);
    if (didPop) {
      RouteTransitionCoordinator.instance.trackRoute(this);
      SeamlessVideoTransitionCoordinator.instance
        ..beginReturning(transitionTag)
        ..setSourceHidden(transitionTag, true);
    }
    return didPop;
  }

  @override
  void dispose() {
    controller
      ?..removeStatusListener(_handleAnimationStatus)
      ..removeListener(_syncUnderlyingOcclusion);
    _underlyingOccluded.dispose();
    RouteTransitionCoordinator.instance.untrack(this);
    SeamlessVideoTransitionCoordinator.instance.complete(transitionTag);
    super.dispose();
  }
}

final class SeamlessVideoTransitionCoordinator {
  SeamlessVideoTransitionCoordinator._();

  static final instance = SeamlessVideoTransitionCoordinator._();

  static const _pointerTtl = Duration(milliseconds: 3000);

  final Map<String, Set<_SeamlessVideoCardSourceHostState>> _sourcesByCover =
      {};
  final Map<String, _ActiveSeamlessVideoTransition> _activeTransitions = {};

  Offset? _lastPointerPosition;
  int? _lastPointerId;
  Duration? _lastPointerTimeStamp;
  DateTime? _lastPointerWallTime;
  _SeamlessVideoCardSourceHostState? _lastPointerSource;
  bool _preparing = false;

  @visibleForTesting
  bool? debugEnabledOverride;

  bool get isEnabled => debugEnabledOverride ?? Pref.seamlessVideoTransition;

  static bool shouldUseDarkStatusBarStyle(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<
            _SeamlessTransitionStatusBarScope
          >()
          ?.useDarkStatusBarStyle ??
      true;

  static bool shouldHideEntryPlayerBackdrop(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_MovingVideoCover>()
          ?.hidePlayerBackdrop ??
      false;

  static double entryShellOpacity(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_MovingVideoCover>()
          ?.entryOpacity ??
      1.0;

  void setSourceHidden(String tag, bool hidden) {
    _activeTransitions[tag]?.source?._setHidden(hidden);
  }

  void recordPointerDown(PointerDownEvent event) {
    if (_lastPointerId != event.pointer ||
        _lastPointerTimeStamp != event.timeStamp) {
      _lastPointerSource = null;
    }
    _lastPointerId = event.pointer;
    _lastPointerTimeStamp = event.timeStamp;
    _lastPointerPosition = event.position;
    _lastPointerWallTime = DateTime.now();
  }

  void recordPointerCancel(PointerCancelEvent event) {
    if (_lastPointerId == event.pointer) {
      _clearPointerSelection();
    }
  }

  void _recordSourcePointerDown(
    _SeamlessVideoCardSourceHostState source,
    PointerDownEvent event,
  ) {
    _lastPointerId = event.pointer;
    _lastPointerTimeStamp = event.timeStamp;
    _lastPointerPosition = event.position;
    _lastPointerWallTime = DateTime.now();
    _lastPointerSource = source;
  }

  void _clearPointerSelection() {
    _lastPointerId = null;
    _lastPointerTimeStamp = null;
    _lastPointerPosition = null;
    _lastPointerWallTime = null;
    _lastPointerSource = null;
  }

  void _register(String cover, _SeamlessVideoCardSourceHostState source) {
    (_sourcesByCover[cover] ??= {}).add(source);
  }

  void _unregister(String cover, _SeamlessVideoCardSourceHostState source) {
    final set = _sourcesByCover[cover];
    if (set != null) {
      set.remove(source);
      if (set.isEmpty) {
        _sourcesByCover.remove(cover);
      }
    }
    if (identical(_lastPointerSource, source)) {
      _lastPointerSource = null;
    }
    for (final transition in _activeTransitions.values) {
      if (identical(transition.source, source)) {
        transition
          ..source = null
          ..useFallback = true;
      }
    }
  }

  void _sourceCoverChanged(
    String oldCover,
    String newCover,
    _SeamlessVideoCardSourceHostState source,
  ) {
    final oldSet = _sourcesByCover[oldCover];
    if (oldSet != null) {
      oldSet.remove(source);
      if (oldSet.isEmpty) {
        _sourcesByCover.remove(oldCover);
      }
    }
    (_sourcesByCover[newCover] ??= {}).add(source);
    for (final transition in _activeTransitions.values) {
      if (identical(transition.source, source) &&
          transition.cover != newCover) {
        source._setHidden(false);
        transition
          ..source = null
          ..useFallback = true;
      }
    }
  }

  Future<String?> prepare(String? cover) async {
    if (!isEnabled || _preparing || cover == null || cover.isEmpty) {
      return null;
    }

    _preparing = true;
    _VideoTransitionCover? entryCover;
    ui.Image? snapshot;
    try {
      final isPointerFresh =
          _lastPointerWallTime != null &&
          DateTime.now().difference(_lastPointerWallTime!) <= _pointerTtl;
      final anchor = isPointerFresh ? _lastPointerPosition : null;
      final preferredSource = isPointerFresh ? _lastPointerSource : null;
      _clearPointerSelection();

      final source = _findSource(
        cover,
        anchor: anchor,
        preferredSource: preferredSource,
      );
      if (source == null) {
        _debugLog('prepare: no painted source for cover ${cover.hashCode}');
        return null;
      }
      final sourceRect = source.globalPaintRect;
      if (sourceRect == null) {
        _debugLog('prepare: selected source stopped painting');
        return null;
      }
      entryCover = await source.captureCover(cover, anchor);
      if (entryCover == null ||
          !source.mounted ||
          source.widget.cover != cover) {
        return null;
      }
      if (source.widget.mode == SeamlessTransitionMode.coverToPlayer) {
        snapshot = entryCover.image.clone();
      } else {
        snapshot = await source.capture();
      }
      if (snapshot == null || !source.mounted || source.widget.cover != cover) {
        _debugLog(
          snapshot == null
              ? 'prepare: source snapshot failed'
              : 'prepare: source changed during capture',
        );
        return null;
      }
      final currentRect = source.globalPaintRect;
      if (currentRect == null || currentRect != sourceRect) {
        _debugLog('prepare: source stopped painting during capture');
        return null;
      }
      final viewportSize = MediaQuery.sizeOf(source.context);
      final cardSurfaceColor = Theme.of(
        source.context,
      ).colorScheme.surfaceContainerLow;
      final tag =
          'seamless-video-${identityHashCode(source)}-'
          '${DateTime.now().microsecondsSinceEpoch}';
      _activeTransitions[tag] = _ActiveSeamlessVideoTransition(
        tag: tag,
        cover: cover,
        mode: source.widget.mode,
        sourceRect: currentRect,
        sourceViewportSize: viewportSize,
        anchor: currentRect.center,
        borderRadius: source.widget.borderRadius,
        cardSurfaceColor: cardSurfaceColor,
        snapshot: snapshot,
        entryCover: entryCover,
        source: source,
      );
      snapshot = null;
      entryCover = null;
      return tag;
    } finally {
      snapshot?.dispose();
      entryCover?.image.dispose();
      _preparing = false;
    }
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

  SeamlessTransitionMode? modeFor(String? tag) => _activeTransitions[tag]?.mode;

  bool hasEntryCover(String? tag) => _activeTransitions.containsKey(tag);

  void updateEntryPlayerRect(String? tag, Rect rect) {
    if (!rect.isFinite || rect.isEmpty) return;
    _activeTransitions[tag]?.entryPlayerRect = rect;
  }

  Widget entryCoverImage(
    BuildContext context,
    String? tag,
    Size size, {
    Animation<double>? opacity,
    VoidCallback? onPlay,
  }) {
    final cover = _activeTransitions[tag]?.entryCover;
    if (cover == null ||
        context.dependOnInheritedWidgetOfExactType<_MovingVideoCover>() !=
            null) {
      return const SizedBox.expand();
    }
    final image = cover.playerImage(size, opacity);
    final poster = opacity == null && cover.playerFit(size) == BoxFit.contain
        ? ColoredBox(color: Colors.black, child: image)
        : image;
    return onPlay == null
        ? IgnorePointer(child: poster)
        : GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onPlay,
            child: poster,
          );
  }

  void updatePlayerHeight(String? tag, double height) {
    if (tag == null || height <= 0) return;
    _activeTransitions[tag]?.resolvedPlayerHeight = height;
  }

  void updatePlayerRect(String? tag, Rect rect) {
    if (tag == null || !rect.isFinite || rect.isEmpty) return;
    _activeTransitions[tag]?.resolvedPlayerRect = rect;
  }

  void beginReturning(String tag) {
    final transition = _activeTransitions[tag];
    if (transition == null) return;
    final currentSource = transition.source;
    if (currentSource == null ||
        !currentSource.mounted ||
        currentSource.widget.cover != transition.cover) {
      transition.source = null;
      final replacement = _findMountedSource(transition.cover);
      if (replacement != null) {
        transition.source = replacement;
      } else {
        transition.useFallback = true;
      }
    }
    transition.isReturning.value = true;
  }

  void complete(String? tag, {bool disposeImmediately = false}) {
    if (tag == null) {
      return;
    }
    final transition = _activeTransitions.remove(tag);
    if (transition == null) {
      return;
    }
    transition.source?._setHidden(false);
    if (!transition.arrival.isCompleted) {
      transition.arrival.complete();
    }
    transition.isReturning.dispose();
    final snapshot = transition.snapshot;
    final entryCover = transition.entryCover.image;
    if (disposeImmediately) {
      snapshot.dispose();
      entryCover.dispose();
    } else {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        snapshot.dispose();
        entryCover.dispose();
      });
    }
  }

  @visibleForTesting
  Offset? debugTransitionAnchor(String? tag) => _activeTransitions[tag]?.anchor;

  @visibleForTesting
  bool? debugTransitionUseFallback(String? tag) =>
      _activeTransitions[tag]?.useFallback;

  @visibleForTesting
  int get debugRegisteredSourceCount =>
      _sourcesByCover.values.fold(0, (sum, set) => sum + set.length);

  @visibleForTesting
  void debugReset() {
    for (final tag in _activeTransitions.keys.toList(growable: false)) {
      complete(tag, disposeImmediately: true);
    }
    _clearPointerSelection();
    _preparing = false;
    debugEnabledOverride = null;
  }

  _SeamlessVideoCardSourceHostState? _findMountedSource(String cover) {
    final candidates = _sourcesByCover[cover];
    if (candidates == null || candidates.isEmpty) return null;
    for (final source in candidates) {
      if (source.mounted && source.widget.cover == cover) {
        return source;
      }
    }
    return null;
  }

  _SeamlessVideoCardSourceHostState? _findSource(
    String cover, {
    required Offset? anchor,
    _SeamlessVideoCardSourceHostState? preferredSource,
  }) {
    if (preferredSource != null &&
        _candidateRect(preferredSource, cover) != null) {
      return preferredSource;
    }

    final candidates = _sourcesByCover[cover];
    if (candidates == null || candidates.isEmpty) {
      return null;
    }

    _SeamlessVideoCardSourceHostState? bestSource;
    var bestDistance = double.infinity;
    final effectiveAnchor = anchor?.isFinite == true ? anchor : null;

    for (final source in candidates) {
      final rect = _candidateRect(source, cover);
      if (rect == null) {
        continue;
      }

      final distance = effectiveAnchor == null
          ? 0.0
          : _distanceSquared(effectiveAnchor, rect);
      if (bestSource == null || distance <= bestDistance) {
        bestDistance = distance;
        bestSource = source;
      }
    }
    return bestSource;
  }

  Rect? _candidateRect(
    _SeamlessVideoCardSourceHostState source,
    String cover,
  ) {
    if (!source.mounted || source.widget.cover != cover) {
      return null;
    }
    final rect = source.globalPaintRect;
    if (rect == null) {
      return null;
    }
    final screen = Offset.zero & MediaQuery.sizeOf(source.context);
    return screen.isFinite && rect.overlaps(screen) ? rect : null;
  }

  static void _debugLog(String message) {
    if (kDebugMode) {
      debugPrint('[SeamlessVideoTransition] $message');
    }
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
    required this.mode,
    required this.sourceRect,
    required this.sourceViewportSize,
    required this.anchor,
    required this.borderRadius,
    required this.cardSurfaceColor,
    required this.snapshot,
    required this.entryCover,
    required this.source,
  });

  final String tag;
  final String cover;
  final SeamlessTransitionMode mode;
  Rect? sourceRect;
  final Size sourceViewportSize;
  final Offset anchor;
  final BorderRadius borderRadius;
  final Color cardSurfaceColor;
  final ui.Image snapshot;
  final _VideoTransitionCover entryCover;
  Rect? entryPlayerRect;
  final Completer<void> arrival = Completer<void>();
  final ValueNotifier<bool> isReturning = ValueNotifier(false);
  _SeamlessVideoCardSourceHostState? source;
  double? resolvedPlayerHeight;
  Rect? resolvedPlayerRect;
  bool useFallback = false;
}

class SeamlessVideoCardSource extends StatelessWidget {
  const SeamlessVideoCardSource({
    super.key,
    required this.cover,
    required this.borderRadius,
    required this.child,
    this.mode = SeamlessTransitionMode.cardContainer,
  });

  final String? cover;
  final BorderRadius borderRadius;
  final Widget child;
  final SeamlessTransitionMode mode;

  @override
  Widget build(BuildContext context) {
    final cover = this.cover;
    if (cover == null ||
        cover.isEmpty ||
        !SeamlessVideoTransitionCoordinator.instance.isEnabled) {
      return child;
    }
    return _SeamlessVideoCardSourceHost(
      cover: cover,
      borderRadius: borderRadius,
      mode: mode,
      child: child,
    );
  }
}

class _SeamlessVideoCardSourceHost extends StatefulWidget {
  const _SeamlessVideoCardSourceHost({
    required this.cover,
    required this.borderRadius,
    required this.mode,
    required this.child,
  });

  final String cover;
  final BorderRadius borderRadius;
  final SeamlessTransitionMode mode;
  final Widget child;

  @override
  State<_SeamlessVideoCardSourceHost> createState() =>
      _SeamlessVideoCardSourceHostState();
}

class _VideoCardSourceScope extends InheritedWidget {
  const _VideoCardSourceScope({
    required this.cover,
    required this.host,
    required super.child,
  });

  final String cover;
  final _SeamlessVideoCardSourceHostState host;

  @override
  bool updateShouldNotify(_VideoCardSourceScope oldWidget) =>
      oldWidget.cover != cover || oldWidget.host != host;
}

class _SeamlessVideoCardSourceHostState
    extends State<_SeamlessVideoCardSourceHost> {
  final _captureKey = GlobalKey();
  final _hidden = ValueNotifier<bool>(false);
  final _covers = <_SeamlessVideoCoverSourceState>{};
  Timer? _unhideFailsafeTimer;

  Future<_VideoTransitionCover?> captureCover(
    String cover,
    Offset? anchor,
  ) async {
    final covers = _covers
        .where(
          (candidate) => candidate.mounted && candidate.widget.cover == cover,
        )
        .toList();
    if (anchor != null) {
      final index = covers.indexWhere(
        (candidate) =>
            _globalPaintRect(candidate.context)?.contains(anchor) ?? false,
      );
      if (index > 0) covers.insert(0, covers.removeAt(index));
    }
    for (final candidate in covers) {
      if (!candidate.mounted || candidate.widget.cover != cover) continue;
      try {
        final captured = await candidate.capture();
        if (captured != null) return captured;
      } catch (error) {
        SeamlessVideoTransitionCoordinator._debugLog(
          'cover capture failed: $error',
        );
      }
    }
    return null;
  }

  Future<ui.Image?> capture() async {
    if (globalPaintRect == null) {
      return null;
    }
    final renderObject =
        _captureKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (renderObject == null || !renderObject.attached) {
      return null;
    }
    try {
      if (renderObject.debugNeedsPaint) {
        await SchedulerBinding.instance.endOfFrame;
        if (!mounted || !renderObject.attached) {
          return null;
        }
      }
      final size = renderObject.size;
      if (size.isEmpty) {
        return null;
      }
      const maxSnapshotPixels = 260000.0;
      final devicePixelRatio = View.of(context).devicePixelRatio;
      final maxPixelRatio = math.sqrt(
        maxSnapshotPixels / (size.width * size.height),
      );
      final pixelRatio = math.min(
        math.min(devicePixelRatio, 1.25),
        math.max(1.0, maxPixelRatio),
      );
      return await renderObject.toImage(
        pixelRatio: pixelRatio,
      );
    } catch (e) {
      SeamlessVideoTransitionCoordinator._debugLog('capture failed: $e');
      return null;
    }
  }

  Rect? get globalPaintRect => _globalPaintRect(context);

  void _setHidden(bool hidden) {
    _unhideFailsafeTimer?.cancel();
    _unhideFailsafeTimer = null;
    if (!mounted) return;
    if (_hidden.value != hidden) {
      _hidden.value = hidden;
    }
    if (hidden) {
      _unhideFailsafeTimer = Timer(const Duration(milliseconds: 1200), () {
        if (mounted && _hidden.value) {
          _hidden.value = false;
        }
      });
    }
  }

  @override
  void initState() {
    super.initState();
    SeamlessVideoTransitionCoordinator.instance._register(widget.cover, this);
  }

  @override
  void didUpdateWidget(_SeamlessVideoCardSourceHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cover != widget.cover) {
      SeamlessVideoTransitionCoordinator.instance._sourceCoverChanged(
        oldWidget.cover,
        widget.cover,
        this,
      );
    }
  }

  @override
  void dispose() {
    _unhideFailsafeTimer?.cancel();
    _unhideFailsafeTimer = null;
    SeamlessVideoTransitionCoordinator.instance._unregister(widget.cover, this);
    _hidden.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) => SeamlessVideoTransitionCoordinator.instance
          ._recordSourcePointerDown(this, event),
      child: ValueListenableBuilder<bool>(
        valueListenable: _hidden,
        child: RepaintBoundary(
          key: _captureKey,
          child: _VideoCardSourceScope(
            cover: widget.cover,
            host: this,
            child: widget.child,
          ),
        ),
        builder: (context, hidden, child) => Visibility(
          visible: !hidden,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: child!,
        ),
      ),
    );
  }
}

Rect? _globalPaintRect(BuildContext context) {
  final renderObject = context.findRenderObject();
  if (renderObject is! RenderBox ||
      !renderObject.attached ||
      !renderObject.hasSize) {
    return null;
  }
  try {
    RenderObject child = renderObject;
    RenderObject? parent = child.parent;
    while (parent != null) {
      if (!parent.paintsChild(child)) return null;
      child = parent;
      parent = parent.parent;
    }
    final rect = MatrixUtils.transformRect(
      renderObject.getTransformTo(null),
      Offset.zero & renderObject.size,
    );
    return rect.isFinite && !rect.isEmpty ? rect : null;
  } catch (_) {
    return null;
  }
}
