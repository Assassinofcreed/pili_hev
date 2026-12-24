import 'dart:math' as math;

import 'package:liquid_glass_easy/src/widgets/utils/liquid_glass_spring.dart';

/// The nav pill's lift and glass-to-fill handover, independent of travel.
/// Both navigation bars and externally positioned selectors use this model.
class LiquidGlassPillTransition {
  double liftX = 0;
  double liftY = 0;
  double material = 0;
  double handover = 1;
  double _velocityX = 0;
  double _velocityY = 0;
  double _materialVelocity = 0;

  bool get liftAtRest => liftX == 0 && liftY == 0 && material == 0;
  bool get isAtRest => liftAtRest && handover == 1;
  double get morphProgress => material.clamp(0.0, 1.0);
  double get glassPresence => (1 - handover).clamp(0.0, 1.0);

  bool isSettled({required bool active}) {
    final target = active ? 1.0 : 0.0;
    return liftX == target &&
        liftY == target &&
        material == target &&
        handover == 1 - target;
  }

  void reset() {
    liftX = liftY = material = 0;
    _velocityX = _velocityY = _materialVelocity = 0;
    handover = 1;
  }

  void step({
    required bool active,
    required double dt,
    double handoverTau = 0.09,
    double glassReturnTau = 0.05,
  }) {
    if (dt <= 0) return;
    final target = active ? 1.0 : 0.0;
    // The bottom bar's authored springs: geometry bounces, material does not.
    final x = _step(liftX, _velocityX, target, dt, 250, 19.0);
    liftX = x.$1;
    _velocityX = x.$2;
    final y = _step(liftY, _velocityY, target, dt, 250, 22.1);
    liftY = y.$1;
    _velocityY = y.$2;
    final m = _step(material, _materialVelocity, target, dt, 1000, 63.3);
    material = m.$1;
    _materialVelocity = m.$2;

    final handoverTarget = 1 - target;
    final tau = handoverTarget > handover ? handoverTau : glassReturnTau;
    handover += (handoverTarget - handover) * (1 - math.exp(-dt / tau));
    if ((handoverTarget - handover).abs() < 0.002) handover = handoverTarget;
  }

  static (double, double) _step(
    double value,
    double velocity,
    double target,
    double dt,
    double stiffness,
    double damping,
  ) {
    final result = liquidGlassSpringStep(
      x: value,
      vel: velocity,
      target: target,
      dt: dt,
      stiffness: stiffness,
      damping: damping,
    );
    if ((result.$1 - target).abs() < 0.0008 && result.$2.abs() < 0.01) {
      return (target, 0);
    }
    return result;
  }
}
