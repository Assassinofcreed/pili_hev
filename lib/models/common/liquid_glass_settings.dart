import 'dart:math' as math;

import 'package:PiliPlus/models/common/enum_with_label.dart';

enum LiquidGlassPreset implements EnumWithLabel {
  official('官方'),
  clear('清透'),
  strong('强折射'),
  custom('自定义'),
  ;

  @override
  final String label;

  const LiquidGlassPreset(this.label);

  int get storageValue => index;

  LiquidGlassSettings? get settings => switch (this) {
    official => LiquidGlassSettings.official,
    clear => LiquidGlassSettings.clear,
    strong => LiquidGlassSettings.strong,
    custom => null,
  };

  static LiquidGlassPreset fromStorage(Object? value) {
    if (value case final int index
        when index >= 0 && index < LiquidGlassPreset.values.length) {
      return LiquidGlassPreset.values[index];
    }
    return LiquidGlassPreset.official;
  }

  static LiquidGlassPreset resolve(
    Object? storedValue,
    LiquidGlassSettings settings,
  ) {
    final stored = fromStorage(storedValue);
    final presetSettings = stored.settings;
    if (presetSettings == null || !settings.isEquivalentTo(presetSettings)) {
      return LiquidGlassPreset.custom;
    }
    return stored;
  }
}

class LiquidGlassSettings {
  const LiquidGlassSettings({
    required this.refractionHeight,
    required this.refractionAmount,
    required this.blurRadius,
    required this.tintOpacity,
    required this.saturation,
    required this.chromaticAberration,
    required this.depthEffect,
  });

  static const double minRefractionHeight = 4;
  static const double maxRefractionHeight = 32;
  static const double minRefractionAmount = 0;
  static const double maxRefractionAmount = 36;
  static const double minBlurRadius = 0;
  static const double maxBlurRadius = 16;
  static const double minTintOpacity = 0;
  static const double maxTintOpacity = 0.6;
  static const double minSaturation = 1;
  static const double maxSaturation = 1.8;

  /// Parameters used by Kyant's public bottom-tabs example.
  static const official = LiquidGlassSettings(
    refractionHeight: 24,
    refractionAmount: 24,
    blurRadius: 8,
    tintOpacity: 0.4,
    saturation: 1.5,
    chromaticAberration: true,
    depthEffect: false,
  );

  /// A quieter transparent recipe for text-heavy pages.
  static const clear = LiquidGlassSettings(
    refractionHeight: 14,
    refractionAmount: 14,
    blurRadius: 4,
    tintOpacity: 0.2,
    saturation: 1.2,
    chromaticAberration: false,
    depthEffect: false,
  );

  /// A deliberately pronounced recipe for high-contrast backdrops.
  static const strong = LiquidGlassSettings(
    refractionHeight: 32,
    refractionAmount: 36,
    blurRadius: 10,
    tintOpacity: 0.32,
    saturation: 1.7,
    chromaticAberration: true,
    depthEffect: true,
  );

  final double refractionHeight;
  final double refractionAmount;
  final double blurRadius;
  final double tintOpacity;
  final double saturation;
  final bool chromaticAberration;
  final bool depthEffect;

  factory LiquidGlassSettings.fromStorage({
    Object? refractionHeight,
    Object? refractionAmount,
    Object? blurRadius,
    Object? tintOpacity,
    Object? saturation,
    Object? chromaticAberration,
    Object? depthEffect,
  }) {
    return LiquidGlassSettings(
      refractionHeight: _readDouble(
        refractionHeight,
        official.refractionHeight,
        minRefractionHeight,
        maxRefractionHeight,
      ),
      refractionAmount: _readDouble(
        refractionAmount,
        official.refractionAmount,
        minRefractionAmount,
        maxRefractionAmount,
      ),
      blurRadius: _readDouble(
        blurRadius,
        official.blurRadius,
        minBlurRadius,
        maxBlurRadius,
      ),
      tintOpacity: _readDouble(
        tintOpacity,
        official.tintOpacity,
        minTintOpacity,
        maxTintOpacity,
      ),
      saturation: _readDouble(
        saturation,
        official.saturation,
        minSaturation,
        maxSaturation,
      ),
      chromaticAberration: chromaticAberration is bool
          ? chromaticAberration
          : official.chromaticAberration,
      depthEffect: depthEffect is bool ? depthEffect : official.depthEffect,
    );
  }

  LiquidGlassPreset get matchingPreset {
    for (final preset in LiquidGlassPreset.values) {
      final settings = preset.settings;
      if (settings != null && isEquivalentTo(settings)) return preset;
    }
    return LiquidGlassPreset.custom;
  }

  bool isEquivalentTo(LiquidGlassSettings other) {
    bool near(double a, double b) => (a - b).abs() < 0.000001;
    return near(refractionHeight, other.refractionHeight) &&
        near(refractionAmount, other.refractionAmount) &&
        near(blurRadius, other.blurRadius) &&
        near(tintOpacity, other.tintOpacity) &&
        near(saturation, other.saturation) &&
        chromaticAberration == other.chromaticAberration &&
        depthEffect == other.depthEffect;
  }

  LiquidGlassSettings copyWith({
    double? refractionHeight,
    double? refractionAmount,
    double? blurRadius,
    double? tintOpacity,
    double? saturation,
    bool? chromaticAberration,
    bool? depthEffect,
  }) {
    return LiquidGlassSettings(
      refractionHeight: refractionHeight ?? this.refractionHeight,
      refractionAmount: refractionAmount ?? this.refractionAmount,
      blurRadius: blurRadius ?? this.blurRadius,
      tintOpacity: tintOpacity ?? this.tintOpacity,
      saturation: saturation ?? this.saturation,
      chromaticAberration: chromaticAberration ?? this.chromaticAberration,
      depthEffect: depthEffect ?? this.depthEffect,
    );
  }

  static double _readDouble(
    Object? value,
    double fallback,
    double min,
    double max,
  ) {
    if (value is! num || !value.isFinite) return fallback;
    return math.max(min, math.min(max, value.toDouble()));
  }
}
