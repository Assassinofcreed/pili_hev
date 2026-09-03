import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

@immutable
class PiliGlassTheme extends ThemeExtension<PiliGlassTheme> {
  final Color tint;
  final Color strongTint;
  final Color border;
  final Color shadow;
  final Color selectedTint;
  final Color foreground;
  final Color mutedForeground;
  final double blurSigma;
  final double distortion;
  final double distortionWidth;
  final double chromaticAberration;
  final double borderWidth;
  final Duration motionDuration;

  const PiliGlassTheme({
    required this.tint,
    required this.strongTint,
    required this.border,
    required this.shadow,
    required this.selectedTint,
    required this.foreground,
    required this.mutedForeground,
    this.blurSigma = 3,
    this.distortion = 0.06,
    this.distortionWidth = 24,
    this.chromaticAberration = 0.0015,
    this.borderWidth = 1,
    this.motionDuration = const Duration(milliseconds: 260),
  });

  factory PiliGlassTheme.fromColorScheme(ColorScheme colors) {
    final isDark = colors.brightness == Brightness.dark;
    final chromeTint = isDark
        ? const Color(0x440A0A0C)
        : const Color(0x38FFFFFF);
    return PiliGlassTheme(
      // Every chrome surface uses one optical material. Keeping both fields
      // equal also prevents older adapter calls from silently creating a
      // weaker, visibly different sheet of glass.
      tint: chromeTint,
      strongTint: chromeTint,
      border: isDark ? const Color(0x42FFFFFF) : const Color(0x66FFFFFF),
      shadow: isDark ? const Color(0x66000000) : const Color(0x26000000),
      selectedTint: colors.primary.withValues(alpha: isDark ? 0.28 : 0.20),
      foreground: colors.onSurface,
      mutedForeground: colors.onSurfaceVariant,
    );
  }

  static PiliGlassTheme of(BuildContext context) =>
      Theme.of(context).extension<PiliGlassTheme>() ??
      PiliGlassTheme.fromColorScheme(ColorScheme.of(context));

  @override
  PiliGlassTheme copyWith({
    Color? tint,
    Color? strongTint,
    Color? border,
    Color? shadow,
    Color? selectedTint,
    Color? foreground,
    Color? mutedForeground,
    double? blurSigma,
    double? distortion,
    double? distortionWidth,
    double? chromaticAberration,
    double? borderWidth,
    Duration? motionDuration,
  }) {
    return PiliGlassTheme(
      tint: tint ?? this.tint,
      strongTint: strongTint ?? this.strongTint,
      border: border ?? this.border,
      shadow: shadow ?? this.shadow,
      selectedTint: selectedTint ?? this.selectedTint,
      foreground: foreground ?? this.foreground,
      mutedForeground: mutedForeground ?? this.mutedForeground,
      blurSigma: blurSigma ?? this.blurSigma,
      distortion: distortion ?? this.distortion,
      distortionWidth: distortionWidth ?? this.distortionWidth,
      chromaticAberration: chromaticAberration ?? this.chromaticAberration,
      borderWidth: borderWidth ?? this.borderWidth,
      motionDuration: motionDuration ?? this.motionDuration,
    );
  }

  @override
  PiliGlassTheme lerp(covariant PiliGlassTheme? other, double t) {
    if (other == null) return this;
    return PiliGlassTheme(
      tint: Color.lerp(tint, other.tint, t)!,
      strongTint: Color.lerp(strongTint, other.strongTint, t)!,
      border: Color.lerp(border, other.border, t)!,
      shadow: Color.lerp(shadow, other.shadow, t)!,
      selectedTint: Color.lerp(selectedTint, other.selectedTint, t)!,
      foreground: Color.lerp(foreground, other.foreground, t)!,
      mutedForeground: Color.lerp(mutedForeground, other.mutedForeground, t)!,
      blurSigma: lerpDouble(blurSigma, other.blurSigma, t)!,
      distortion: lerpDouble(distortion, other.distortion, t)!,
      distortionWidth: lerpDouble(distortionWidth, other.distortionWidth, t)!,
      chromaticAberration: lerpDouble(
        chromaticAberration,
        other.chromaticAberration,
        t,
      )!,
      borderWidth: lerpDouble(borderWidth, other.borderWidth, t)!,
      motionDuration: Duration(
        microseconds: lerpDouble(
          motionDuration.inMicroseconds,
          other.motionDuration.inMicroseconds,
          t,
        )!.round(),
      ),
    );
  }
}
