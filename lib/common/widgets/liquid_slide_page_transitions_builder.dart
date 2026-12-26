import 'package:PiliPlus/common/widgets/route_transition_coordinator.dart';
import 'package:material_ui/material_ui.dart';

/// Zero-`saveLayer`, zero-`SnapshotWidget` slide transition tailored for Liquid
/// Glass routes on Android.
///
/// Avoiding `FadeTransition`/`Opacity` eliminates full-screen offscreen layer
/// allocations, and avoiding `ScaleTransition` keeps `RenderLiquidGlassLens`
/// on its translation-only pixel-snapped fast path.
class LiquidSlidePageTransitionsBuilder extends PageTransitionsBuilder {
  const LiquidSlidePageTransitionsBuilder();

  static const Curve _forwardCurve = Cubic(0.22, 1.0, 0.36, 1.0);
  static const Curve _reverseCurve = Curves.easeOutCubic;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 300);

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      (
        BuildContext context,
        Animation<double> animation,
        Animation<double> secondaryAnimation,
        bool allowSnapshotting,
        Widget? child,
      ) => _LiquidSlideSecondaryTransition(
        secondaryAnimation: secondaryAnimation,
        child: child,
      );

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    return _LiquidSlidePrimaryTransition(
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      child: child,
    );
  }
}

class _LiquidSlidePrimaryTransition extends StatelessWidget {
  const _LiquidSlidePrimaryTransition({
    required this.animation,
    required this.secondaryAnimation,
    required this.child,
  });

  final Animation<double> animation;
  final Animation<double> secondaryAnimation;
  final Widget child;

  static final Animatable<Offset> _forwardOffset = Tween<Offset>(
    begin: const Offset(1.0, 0.0),
    end: Offset.zero,
  ).chain(CurveTween(curve: LiquidSlidePageTransitionsBuilder._forwardCurve));

  static final Animatable<Offset> _reverseOffset = Tween<Offset>(
    begin: const Offset(1.0, 0.0),
    end: Offset.zero,
  ).chain(CurveTween(curve: LiquidSlidePageTransitionsBuilder._reverseCurve));

  @override
  Widget build(BuildContext context) {
    final textDirection = Directionality.of(context);
    final isRtl = textDirection == TextDirection.rtl;
    final primary = AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        if (animation.status == AnimationStatus.completed) {
          return child!;
        }
        final curved = animation.status == AnimationStatus.reverse
            ? _reverseOffset.evaluate(animation)
            : _forwardOffset.evaluate(animation);
        final effectiveOffset = isRtl ? Offset(-curved.dx, curved.dy) : curved;
        return FractionalTranslation(
          translation: effectiveOffset,
          child: Stack(
            fit: StackFit.passthrough,
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: isRtl ? null : -16,
                right: isRtl ? -16 : null,
                top: 0,
                bottom: 0,
                width: 16,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: isRtl
                            ? Alignment.centerLeft
                            : Alignment.centerRight,
                        end: isRtl
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        colors: const [
                          Color(0x22000000),
                          Color(0x00000000),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              child!,
            ],
          ),
        );
      },
    );

    return _LiquidSlideSecondaryTransition(
      secondaryAnimation: secondaryAnimation,
      child: primary,
    );
  }
}

class _LiquidSlideSecondaryTransition extends StatefulWidget {
  const _LiquidSlideSecondaryTransition({
    required this.secondaryAnimation,
    required this.child,
  });

  final Animation<double> secondaryAnimation;
  final Widget? child;

  @override
  State<_LiquidSlideSecondaryTransition> createState() =>
      _LiquidSlideSecondaryTransitionState();
}

class _LiquidSlideSecondaryTransitionState
    extends State<_LiquidSlideSecondaryTransition> {
  late final ValueNotifier<bool> _occluded = ValueNotifier<bool>(
    widget.secondaryAnimation.value >= 0.999,
  );

  static final Animatable<Offset> _parallaxForward = Tween<Offset>(
    begin: Offset.zero,
    end: const Offset(-0.16, 0.0),
  ).chain(CurveTween(curve: LiquidSlidePageTransitionsBuilder._forwardCurve));

  static final Animatable<Offset> _parallaxReverse = Tween<Offset>(
    begin: Offset.zero,
    end: const Offset(-0.16, 0.0),
  ).chain(CurveTween(curve: LiquidSlidePageTransitionsBuilder._reverseCurve));

  @override
  void initState() {
    super.initState();
    widget.secondaryAnimation.addListener(_syncOcclusion);
    widget.secondaryAnimation.addStatusListener(_syncOcclusionStatus);
  }

  @override
  void didUpdateWidget(covariant _LiquidSlideSecondaryTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.secondaryAnimation != widget.secondaryAnimation) {
      oldWidget.secondaryAnimation.removeListener(_syncOcclusion);
      oldWidget.secondaryAnimation.removeStatusListener(_syncOcclusionStatus);
      widget.secondaryAnimation.addListener(_syncOcclusion);
      widget.secondaryAnimation.addStatusListener(_syncOcclusionStatus);
      _syncOcclusion();
    }
  }

  void _syncOcclusionStatus(AnimationStatus status) => _syncOcclusion();

  void _syncOcclusion() {
    final next = widget.secondaryAnimation.value >= 0.999;
    if (_occluded.value != next) {
      _occluded.value = next;
    }
  }

  @override
  void dispose() {
    widget.secondaryAnimation.removeListener(_syncOcclusion);
    widget.secondaryAnimation.removeStatusListener(_syncOcclusionStatus);
    _occluded.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.child;
    if (child == null) {
      return const SizedBox.shrink();
    }
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final occludable = OccludableRouteChild(
      occluded: _occluded,
      child: child,
    );
    return AnimatedBuilder(
      animation: widget.secondaryAnimation,
      child: occludable,
      builder: (context, child) {
        final value = widget.secondaryAnimation.value;
        if (value <= 0.001) {
          return child!;
        }
        final offset = widget.secondaryAnimation.status == AnimationStatus.reverse
            ? _parallaxReverse.evaluate(widget.secondaryAnimation)
            : _parallaxForward.evaluate(widget.secondaryAnimation);
        final effectiveOffset = isRtl ? Offset(-offset.dx, offset.dy) : offset;
        final scrimAlpha = 0.14 * value.clamp(0.0, 1.0);
        return Stack(
          fit: StackFit.passthrough,
          children: [
            FractionalTranslation(
              translation: effectiveOffset,
              child: child!,
            ),
            if (scrimAlpha > 0.001)
              Positioned.fill(
                child: IgnorePointer(
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: scrimAlpha),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
