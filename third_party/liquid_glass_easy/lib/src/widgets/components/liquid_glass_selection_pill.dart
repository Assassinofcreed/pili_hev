import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'package:liquid_glass_easy/src/widgets/liquid_glass_style.dart';
import 'package:liquid_glass_easy/src/widgets/utils/liquid_glass_pill_transition.dart';
import 'package:liquid_glass_easy/src/widgets/components/bottom_nav_bar/liquid_glass_nav_bar_motion_pill.dart';
import 'package:liquid_glass_easy/src/widgets/components/bottom_nav_bar/liquid_glass_nav_bar_pill.dart';
import 'package:liquid_glass_easy/src/widgets/components/bottom_nav_bar/liquid_glass_nav_bar_style.dart';

/// A selection pill positioned by its host, with the bottom nav's landing.
/// Travel can stop before the glass and size finish settling. A new movement
/// reverses those same springs, without replacing the lens in between.
class LiquidGlassSelectionPill extends StatefulWidget {
  const LiquidGlassSelectionPill({
    super.key,
    required this.center,
    required this.restSize,
    required this.activeSize,
    required this.active,
    required this.style,
    required this.restStyle,
    this.disableAnimations = false,
  });

  final Offset center;
  final Size restSize;
  final Size activeSize;
  final bool active;
  final LiquidGlassStyle style;
  final LiquidGlassStyle restStyle;
  final bool disableAnimations;

  @override
  State<LiquidGlassSelectionPill> createState() =>
      _LiquidGlassSelectionPillState();
}

class _LiquidGlassSelectionPillState extends State<LiquidGlassSelectionPill>
    with SingleTickerProviderStateMixin {
  final _transition = LiquidGlassPillTransition();
  late final Ticker _ticker = createTicker(_onTick);
  Duration? _lastTick;

  @override
  void initState() {
    super.initState();
    _updateTicker();
  }

  @override
  void didUpdateWidget(LiquidGlassSelectionPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateTicker();
  }

  void _updateTicker() {
    if (widget.disableAnimations) {
      _transition.reset();
      _ticker.stop();
    } else if (!_transition.isSettled(active: widget.active) &&
        !_ticker.isActive) {
      _lastTick = null;
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    final last = _lastTick ?? elapsed;
    _lastTick = elapsed;
    final dt = (elapsed - last).inMicroseconds / 1e6;
    if (dt <= 0) return;
    setState(() => _transition.step(active: widget.active, dt: dt));
    if (_transition.isSettled(active: widget.active)) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rest = widget.restSize;
    // Use the nav bar's inert endpoint, including zero refraction. Style's
    // default refraction is nonzero even when only a fill was specified.
    final restStyle =
        LiquidGlassTabPillStyle(rest: widget.restStyle).effectiveRest;
    final flat =
        widget.disableAnimations || (!widget.active && _transition.isAtRest);
    return IgnorePointer(
      child: flat
          ? Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  key: const ValueKey('lg-selection-pill-static'),
                  left: widget.center.dx - rest.width / 2,
                  top: widget.center.dy - rest.height / 2,
                  child: LiquidGlassBottomNavPillStatic(
                    width: rest.width,
                    height: rest.height,
                    color: restStyle.appearance.color,
                    shape: restStyle.shape,
                  ),
                ),
              ],
            )
          : LiquidGlassNavBarMotionPill(
              key: const ValueKey('lg-selection-pill-moving'),
              center: widget.center,
              active: widget.active,
              restSize: rest,
              activeSize: widget.activeSize,
              envelopeSize: Size(
                rest.width +
                    (widget.activeSize.width - rest.width) * _transition.liftX,
                rest.height +
                    (widget.activeSize.height - rest.height) *
                        _transition.liftY,
              ),
              morphProgress: _transition.morphProgress,
              glassPresence: _transition.glassPresence,
              // Travel stays exactly with the page; no second position model.
              deviation: 0,
              style: widget.style,
              restStyle: restStyle,
              shadow: widget.style.appearance.shadow,
              honorBackdropAlpha: false,
            ),
    );
  }
}
