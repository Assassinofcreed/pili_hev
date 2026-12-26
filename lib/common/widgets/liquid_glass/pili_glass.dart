import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:PiliPlus/build_config.dart';
import 'package:PiliPlus/common/theme/pili_glass_theme.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/pili_playback_diagnostics.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/pili_glass_refresh.dart';
import 'package:PiliPlus/common/widgets/scroll_behavior.dart'
    show NoOverscrollIndicator;
import 'package:PiliPlus/models/common/app_visual_style.dart';
import 'package:PiliPlus/models/common/glass_optics_profile.dart';
import 'package:PiliPlus/models/common/liquid_glass_settings.dart';
import 'package:PiliPlus/utils/extension/get_ext.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter/gestures.dart' show kPrimaryButton, kTouchSlop;
import 'package:get/get.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:material_ui/material_ui.dart';

enum PiliGlassMaterialRole { control, panel, navigation }

Widget buildPiliGlassMaterialSurface(
  BuildContext context,
  MaterialUISurfaceDetails details,
  Widget fallback,
) {
  return ValueListenableBuilder<int>(
    valueListenable: piliGlassSurfaceRevision,
    child: fallback,
    builder: (context, _, fallback) {
      if (!PiliGlass.enabled) return fallback!;
      final shape = details.shape;
      final isMenuKind =
          details.kind == MaterialUISurfaceKind.popupMenu ||
          details.kind == MaterialUISurfaceKind.dropdownMenu ||
          details.kind == MaterialUISurfaceKind.menu;
      final fallbackRadius = switch (details.kind) {
        MaterialUISurfaceKind.dialog => 28.0,
        MaterialUISurfaceKind.popupMenu ||
        MaterialUISurfaceKind.dropdownMenu ||
        MaterialUISurfaceKind.menu => 20.0,
        MaterialUISurfaceKind.bottomSheet => 28.0,
      };
      final radius = switch (shape) {
        RoundedRectangleBorder(:final borderRadius) => () {
          final resolved = borderRadius.resolve(Directionality.of(context));
          if (details.kind == MaterialUISurfaceKind.bottomSheet) {
            final topRadius = math.min(resolved.topLeft.x, resolved.topRight.x);
            return topRadius > 0 ? topRadius : fallbackRadius;
          }
          final corners = [
            resolved.topLeft.x,
            resolved.topRight.x,
            resolved.bottomLeft.x,
            resolved.bottomRight.x,
          ];
          final minCorner = corners.reduce(math.min);
          final extracted = minCorner > 0
              ? minCorner
              : () {
                  final positive = corners.where((r) => r > 0);
                  return positive.isNotEmpty
                      ? positive.reduce(math.min)
                      : fallbackRadius;
                }();
          if (isMenuKind && extracted <= 4.0) return fallbackRadius;
          return extracted;
        }(),
        _ => fallbackRadius,
      };
      return RepaintBoundary(
        child: PiliGlassSurface(
          forceEnabled: true,
          radius: radius,
          role: PiliGlassMaterialRole.panel,
          materialSettings: PiliGlass.overlaySettings,
          child: const SizedBox.expand(),
        ),
      );
    },
  );
}

abstract final class PiliGlass {
  static const double navigationHeight = 68;
  static const double navigationGap = 10;
  static const double navigationEdgeExtent = 34;
  static const double playbackBarHeight = 45;
  static const double playbackBarHorizontalMargin = 8;
  static const double playbackBarVerticalMargin = 4;
  static double get playbackBarClearance =>
      playbackBarHeight + playbackBarVerticalMargin * 2;
  static const double floatingActionButtonSize = 56;
  static const double floatingActionButtonRadius = 16;
  static const double railGap = 8;
  static const double navigationRailWidth = 80;
  static const double navigationDrawerWidth = 130;
  static const double appBarVerticalMargin = 5;
  static const double appBarEdgeExtent = 30;

  /// Keep grouped lenses on the package's in-shader blur path.
  ///
  /// The engine-blur path composes a Gaussian [ImageFilter] with the fragment
  /// shader. Some Android Vulkan drivers render that composed backdrop as an
  /// opaque black clip with displaced lens geometry. Solo lenses and the
  /// navigation bar use a different pipeline and are unaffected. Keeping this
  /// false preserves the single shared group pass while avoiding that driver
  /// path.
  static const bool groupEngineBlurEnabled = false;

  /// Test-only visual-style override. Production code leaves this null.
  static bool? debugEnabledOverride;

  /// Test-only optical-profile override. Production code leaves this null.
  static GlassOpticsProfile? debugOpticsOverride;

  /// Test-only material-parameter override. Production code leaves this null.
  static LiquidGlassSettings? debugSettingsOverride;

  static bool get enabled =>
      debugEnabledOverride ??
      (BuildConfig.liquidEdition && Pref.useLiquidGlass);

  static GlassOpticsProfile get opticsProfile =>
      debugOpticsOverride ??
      (BuildConfig.liquidEdition
          ? GlassOpticsProfile.kyant
          : GlassOpticsProfile.current);

  static LiquidGlassSettings get settings =>
      debugSettingsOverride ?? Pref.liquidGlassSettings;

  static LiquidGlassSettings get overlaySettings {
    final base = settings;
    return base.copyWith(
      blurRadius: math.min(
        LiquidGlassSettings.maxBlurRadius,
        base.blurRadius * 1.15,
      ),
      tintOpacity: math.min(
        LiquidGlassSettings.maxTintOpacity,
        base.tintOpacity + 0.08,
      ),
    );
  }

  static double navigationClearance(BuildContext context) =>
      navigationHeight +
      navigationGap +
      MediaQuery.viewPaddingOf(context).bottom;

  /// The system-status-bar area exposed by the Liquid main shell.
  ///
  /// A zero value means an ancestor still reserves that area conventionally.
  static double mainStatusBarInset(BuildContext context) =>
      enabled ? MainChromeInsets.of(context).top : 0;

  /// Routed pages are always primary. A main-tab page becomes primary only
  /// when the Liquid shell lets it draw through the system status bar.
  static bool primaryForMainTab(
    BuildContext context, {
    required bool isMainTab,
  }) => !isMainTab || mainStatusBarInset(context) > 0;

  static double railClearance(
    BuildContext context, {
    required bool drawer,
  }) =>
      (drawer ? navigationDrawerWidth : navigationRailWidth) +
      MediaQuery.viewPaddingOf(context).left +
      railGap * 2;

  static double appBarClearance(
    BuildContext context, {
    double bottomHeight = 0,
    bool primary = true,
    double toolbarHeight = kToolbarHeight,
  }) =>
      (primary ? MediaQuery.viewPaddingOf(context).top : 0) +
      toolbarHeight +
      bottomHeight +
      appBarVerticalMargin;

  static bool reduceMotion(BuildContext context) =>
      MediaQuery.maybeOf(context)?.disableAnimations ?? false;

  static Duration motionDuration(BuildContext context) => reduceMotion(context)
      ? Duration.zero
      : PiliGlassTheme.of(context).motionDuration;

  static LiquidGlassStyle styleFor(
    BuildContext context, {
    double radius = 28,
    PiliGlassMaterialRole role = PiliGlassMaterialRole.control,
    LiquidGlassSettings? materialSettings,
  }) {
    final tokens = PiliGlassTheme.of(context);
    if (opticsProfile == GlassOpticsProfile.kyant) {
      final material = materialSettings ?? settings;
      final colors = ColorScheme.of(context);
      final isDark = colors.brightness == Brightness.dark;
      final isPureBlack = isDark && colors.surface == Colors.black;
      final isControl = role == PiliGlassMaterialRole.control;
      final blur = isControl ? material.blurRadius * 0.25 : material.blurRadius;
      final refractionHeight = isControl
          ? material.refractionHeight * 0.5
          : material.refractionHeight;
      final baseTint = isDark
          ? (isPureBlack
                ? Color.lerp(
                    const Color(0xFF1C1C20),
                    colors.surfaceContainerHigh,
                    0.20,
                  )!
                : Color.lerp(
                    const Color(0xFF141418),
                    colors.surfaceContainerHigh,
                    0.25,
                  )!)
          : Color.lerp(
              const Color(0xFFFAFAFA),
              colors.surfaceContainerHigh,
              0.28,
            )!;
      final staticChromatic = (!isControl && material.chromaticAberration)
          ? (role == PiliGlassMaterialRole.navigation ? 0.22 : 0.18)
          : 0.0;

      return LiquidGlassStyle(
        shape: LiquidGlassShape.continuousRoundedRectangle(
          cornerRadius: radius,
          borderWidth: isDark ? 0.75 : 0.85,
          lightColor: isDark
              ? (isPureBlack
                    ? const Color(0x99FFFFFF)
                    : const Color(0x78FFFFFF))
              : const Color(0xCCFFFFFF),
          lightIntensity: isPureBlack ? 1.1 : 0.95,
          lightDirection: 55,
          borderType: isDark
              ? const OpticalBorder(
                  borderSaturation: 1.2,
                  ambientIntensity: 0.75,
                  borderSolidity: 0.18,
                  lightSpread: 0.58,
                )
              : const OpticalBorder(
                  borderSaturation: 1.15,
                  ambientIntensity: 0.85,
                  borderSolidity: 0.22,
                  lightSpread: 0.60,
                ),
        ),
        appearance: LiquidGlassAppearance(
          saturation: material.saturation,
          blur: LiquidGlassBlur(sigmaX: blur, sigmaY: blur),
          color: isControl
              ? Colors.transparent
              : baseTint.withValues(alpha: material.tintOpacity),
          shadow: LiquidGlassShadow(
            blur: 24,
            opacity: isDark ? 0.22 : 0.14,
            offset: const Offset(0, 4),
          ),
        ),
        refraction: LiquidGlassRefraction(
          chromaticAberration: staticChromatic,
          refractionType: KyantRefraction(
            refractionHeight: refractionHeight,
            refractionAmount: material.refractionAmount,
            depthEffect: material.depthEffect,
          ),
        ),
      );
    }

    return LiquidGlassStyle(
      shape: LiquidGlassShape.continuousRoundedRectangle(
        cornerRadius: radius,
        borderWidth: tokens.borderWidth,
        lightColor: tokens.border,
        lightIntensity: 0.9,
        lightDirection: 80,
        borderType: const OpticalBorder(
          borderSaturation: 1.05,
          ambientIntensity: 0.9,
          borderSolidity: 0.12,
          lightSpread: 0.55,
        ),
      ),
      appearance: LiquidGlassAppearance(
        saturation: 1.04,
        blur: LiquidGlassBlur(
          sigmaX: tokens.blurSigma,
          sigmaY: tokens.blurSigma,
        ),
        color: tokens.strongTint,
      ),
      refraction: LiquidGlassRefraction(
        distortion: tokens.distortion,
        distortionWidth: tokens.distortionWidth,
        chromaticAberration: tokens.chromaticAberration,
      ),
    );
  }

  /// The complete material used by the home bottom navigation capsule.
  ///
  /// Playback chrome that promises to match the home bar must resolve its
  /// optics through this entry point instead of using the scaled [control]
  /// role. Merging the package default here also gives standalone lenses the
  /// same effective fallback facets as [LiquidGlassTabBar].
  static LiquidGlassStyle navigationMaterialStyle(
    BuildContext context, {
    required double radius,
    LiquidGlassSettings? materialSettings,
  }) => LiquidGlassTabBar.defaultStyle.merge(
    styleFor(
      context,
      radius: radius,
      role: PiliGlassMaterialRole.navigation,
      materialSettings: materialSettings,
    ),
  );

  static LiquidGlassRefraction navigationPillRefraction(
    PiliGlassTheme tokens,
  ) {
    if (opticsProfile == GlassOpticsProfile.kyant) {
      final material = settings;
      // Kyant's selected capsule uses 10/24 of the panel refraction height and
      // 14/24 of its refraction amount. Preserve those proportions as the
      // global controls change.
      return LiquidGlassRefraction(
        chromaticAberration: material.chromaticAberration ? 1 : 0,
        refractionType: KyantRefraction(
          refractionHeight: material.refractionHeight * (10 / 24),
          refractionAmount: material.refractionAmount * (14 / 24),
          depthEffect: material.depthEffect,
        ),
      );
    }
    return LiquidGlassRefraction(
      distortion: tokens.distortion,
      distortionWidth: tokens.distortionWidth,
      chromaticAberration: tokens.chromaticAberration,
    );
  }

  static Color selectionPillColor(BuildContext context) {
    final colors = ColorScheme.of(context);
    if (opticsProfile == GlassOpticsProfile.kyant) {
      return colors.brightness == Brightness.dark
          ? const Color(0x1AFFFFFF)
          : const Color(0x1A000000);
    }
    return PiliGlassTheme.of(context).selectedTint;
  }

  static LiquidGlassStyle selectionPillRestStyle(
    BuildContext context, {
    required double radius,
  }) {
    return LiquidGlassStyle(
      shape: LiquidGlassShape.continuousRoundedRectangle(
        cornerRadius: radius,
        borderWidth: 0,
      ),
      appearance: LiquidGlassAppearance(color: selectionPillColor(context)),
    );
  }

  static LiquidGlassStyle selectionPillGlassStyle(
    BuildContext context, {
    required double radius,
  }) {
    final tokens = PiliGlassTheme.of(context);
    final isDark = ColorScheme.of(context).brightness == Brightness.dark;
    final useKyantMaterial = opticsProfile == GlassOpticsProfile.kyant;
    return LiquidGlassStyle(
      shape: useKyantMaterial
          ? LiquidGlassShape.continuousRoundedRectangle(
              cornerRadius: radius,
              borderWidth: 0.65,
              lightColor: isDark
                  ? const Color(0x88FFFFFF)
                  : const Color(0xCCFFFFFF),
              lightIntensity: 1,
              lightDirection: 55,
              borderType: const OpticalBorder(
                borderSaturation: 1.15,
                ambientIntensity: 0.8,
                borderSolidity: 0.18,
                lightSpread: 0.58,
              ),
            )
          : LiquidGlassShape.continuousRoundedRectangle(
              cornerRadius: radius,
              borderWidth: 0.7,
              lightColor: tokens.border,
            ),
      appearance: useKyantMaterial
          ? LiquidGlassAppearance(
              color: isDark ? const Color(0x14FFFFFF) : const Color(0x08000000),
              shadow: LiquidGlassShadow(
                blur: 24,
                opacity: isDark ? 0.18 : 0.12,
                offset: const Offset(0, 4),
              ),
            )
          : LiquidGlassAppearance(
              blur: LiquidGlassBlur(
                sigmaX: tokens.blurSigma,
                sigmaY: tokens.blurSigma,
              ),
              color: tokens.selectedTint.withValues(alpha: 0.12),
            ),
      refraction: navigationPillRefraction(tokens),
    );
  }
}

@immutable
class PiliGlassFrameTimingSummary {
  const PiliGlassFrameTimingSummary({
    required this.p50Ms,
    required this.p95Ms,
    required this.p99Ms,
    required this.overBudgetRatio,
  });

  final double p50Ms;
  final double p95Ms;
  final double p99Ms;
  final double overBudgetRatio;

  factory PiliGlassFrameTimingSummary.fromDurations(
    List<Duration> durations, {
    required Duration frameBudget,
  }) {
    if (durations.isEmpty) {
      throw ArgumentError.value(durations, 'durations', 'must not be empty');
    }
    final micros =
        durations
            .map((duration) => duration.inMicroseconds)
            .toList(growable: false)
          ..sort();
    double percentile(double fraction) {
      final index = (micros.length * fraction).ceil().clamp(1, micros.length);
      return micros[index - 1] / 1000;
    }

    final budgetMicros = frameBudget.inMicroseconds;
    final overBudget = micros.where((value) => value > budgetMicros).length;
    return PiliGlassFrameTimingSummary(
      p50Ms: percentile(0.50),
      p95Ms: percentile(0.95),
      p99Ms: percentile(0.99),
      overBudgetRatio: overBudget / micros.length,
    );
  }
}

/// Performance-build-only frame sampler for the playback detail route.
///
/// The first frames are discarded as warm-up. Subsequent batches emit one
/// aggregate line containing UI/Raster percentiles and over-budget ratios;
/// there is no per-frame logging or rebuild.
class PiliGlassPlaybackPerformanceMonitor extends StatefulWidget {
  const PiliGlassPlaybackPerformanceMonitor({
    super.key,
    required this.label,
    required this.child,
  });

  final String label;
  final Widget child;

  @override
  State<PiliGlassPlaybackPerformanceMonitor> createState() =>
      _PiliGlassPlaybackPerformanceMonitorState();
}

class _PiliGlassPlaybackPerformanceMonitorState
    extends State<PiliGlassPlaybackPerformanceMonitor> {
  static const int _warmUpFrames = 30;
  static const int _batchFrames = 360;

  final List<Duration> _buildDurations = <Duration>[];
  final List<Duration> _rasterDurations = <Duration>[];
  final List<Duration> _vsyncIntervals = <Duration>[];
  ui.FlutterView? _view;
  int? _previousVsync;
  int _remainingWarmUp = _warmUpFrames;
  int _batch = 0;
  double _refreshRate = 60;
  String _runtimeMode = PiliPlaybackDiagnostics.textureFrameReuseMode;

  @override
  void initState() {
    super.initState();
    if (PiliPlaybackDiagnostics.enabled) {
      WidgetsBinding.instance.addTimingsCallback(_onTimings);
    }
    if (PiliPlaybackDiagnostics.runtimeControls) {
      _runtimeMode = PiliPlaybackDiagnostics.mode.value;
      PiliPlaybackDiagnostics.mode.addListener(_onModeChanged);
    }
  }

  void _onModeChanged() {
    _emitBatch(partial: true);
    _runtimeMode = PiliPlaybackDiagnostics.mode.value;
    _remainingWarmUp = _warmUpFrames;
    _previousVsync = null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (PiliPlaybackDiagnostics.enabled) {
      _view = View.of(context);
      _updateRefreshRate();
    }
  }

  void _updateRefreshRate() {
    final refreshRate = _view?.display.refreshRate ?? 0;
    if (refreshRate <= 0 || (refreshRate - _refreshRate).abs() < 0.5) return;
    // Do not label a mixed-rate batch using the budget at route creation.
    _buildDurations.clear();
    _rasterDurations.clear();
    _vsyncIntervals.clear();
    _previousVsync = null;
    _remainingWarmUp = _warmUpFrames;
    _refreshRate = refreshRate;
  }

  void _onTimings(List<ui.FrameTiming> timings) {
    _updateRefreshRate();
    for (final timing in timings) {
      if (_remainingWarmUp > 0) {
        _remainingWarmUp--;
        continue;
      }
      _buildDurations.add(timing.buildDuration);
      _rasterDurations.add(timing.rasterDuration);
      final vsync = timing.timestampInMicroseconds(ui.FramePhase.vsyncStart);
      final previous = _previousVsync;
      if (previous != null && vsync > previous && vsync - previous < 250000) {
        _vsyncIntervals.add(Duration(microseconds: vsync - previous));
      }
      _previousVsync = vsync;
      if (_buildDurations.length >= _batchFrames) _emitBatch();
    }
  }

  void _emitBatch({bool partial = false}) {
    if (_buildDurations.isEmpty) return;
    final budget = Duration(
      microseconds: (Duration.microsecondsPerSecond / _refreshRate).round(),
    );
    final build = PiliGlassFrameTimingSummary.fromDurations(
      _buildDurations,
      frameBudget: budget,
    );
    final raster = PiliGlassFrameTimingSummary.fromDurations(
      _rasterDurations,
      frameBudget: budget,
    );
    _batch++;
    String summary(PiliGlassFrameTimingSummary value) =>
        'p50=${value.p50Ms.toStringAsFixed(2)}ms,'
        'p95=${value.p95Ms.toStringAsFixed(2)}ms,'
        'p99=${value.p99Ms.toStringAsFixed(2)}ms,'
        'over=${(value.overBudgetRatio * 100).toStringAsFixed(1)}%';
    debugPrint(
      '[PILI_PLAYBACK_PERF] variant=${PiliPlaybackDiagnostics.variant} '
      'mode=$_runtimeMode '
      'route=${widget.label} batch=$_batch frames=${_buildDurations.length} '
      'refresh=${_refreshRate.toStringAsFixed(2)}Hz partial=$partial '
      'ui{${summary(build)}} raster{${summary(raster)}} '
      'frameIntervalP50=${_vsyncIntervals.isEmpty ? 'n/a' : PiliGlassFrameTimingSummary.fromDurations(_vsyncIntervals, frameBudget: budget).p50Ms.toStringAsFixed(2)}ms',
    );
    _buildDurations.clear();
    _rasterDurations.clear();
    _vsyncIntervals.clear();
  }

  @override
  void dispose() {
    if (PiliPlaybackDiagnostics.runtimeControls) {
      PiliPlaybackDiagnostics.mode.removeListener(_onModeChanged);
    }
    if (PiliPlaybackDiagnostics.enabled) {
      WidgetsBinding.instance.removeTimingsCallback(_onTimings);
      _emitBatch(partial: true);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!PiliPlaybackDiagnostics.runtimeControls) return widget.child;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        Positioned(
          left: 8,
          bottom: MediaQuery.viewPaddingOf(context).bottom + 8,
          child: ValueListenableBuilder<String>(
            valueListenable: PiliPlaybackDiagnostics.mode,
            builder: (context, mode, _) => Material(
              color: Colors.black,
              borderRadius: BorderRadius.circular(8),
              child: InkWell(
                onTap: PiliPlaybackDiagnostics.nextMode,
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Text(
                    'PERF: $mode',
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A soft transition between floating chrome and scrolling content.
///
/// The package type stays inside this adapter file, and the current-style
/// branch creates neither a backdrop filter nor a shader node.
enum PiliGlassEdge { top, bottom }

class PiliGlassScrollEdge extends StatelessWidget {
  const PiliGlassScrollEdge({
    super.key,
    required this.edge,
    this.height,
  });

  final PiliGlassEdge edge;
  final double? height;

  @override
  Widget build(BuildContext context) {
    if (!PiliGlass.enabled) return const SizedBox.shrink();
    // Kyant samples the raw shared backdrop and applies blur inside each
    // material. Leaving PiliPlus's extra edge-blur underneath would erase the
    // detail the lens needs in order to show refraction.
    if (PiliGlass.opticsProfile == GlassOpticsProfile.kyant) {
      final colors = ColorScheme.of(context);
      final isDark = colors.brightness == Brightness.dark;
      final isTop = edge == PiliGlassEdge.top;
      return IgnorePointer(
        child: SizedBox(
          height: height,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: isTop ? Alignment.topCenter : Alignment.bottomCenter,
                end: isTop ? Alignment.bottomCenter : Alignment.topCenter,
                colors: [
                  colors.surface.withValues(alpha: isDark ? 0.34 : 0.28),
                  colors.surface.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ),
      );
    }
    final tokens = PiliGlassTheme.of(context);
    return LiquidGlassScrollEdge(
      edge: switch (edge) {
        PiliGlassEdge.top => LiquidGlassEdge.top,
        PiliGlassEdge.bottom => LiquidGlassEdge.bottom,
      },
      height: height,
      blur: tokens.blurSigma,
      color: tokens.tint.withValues(alpha: tokens.tint.a * 0.55),
      style: LiquidGlassScrollEdgeStyle.soft,
      curve: Curves.easeOutCubic,
      blurCurve: Curves.easeInOutCubic,
    );
  }
}

class PiliGlassSurface extends StatelessWidget {
  const PiliGlassSurface({
    super.key,
    required this.child,
    this.currentChild,
    this.radius = 28,
    this.role = PiliGlassMaterialRole.control,
    this.materialSettings,
    this.forceEnabled = false,
  });

  final Widget child;
  final Widget? currentChild;
  final double radius;
  final PiliGlassMaterialRole role;
  final LiquidGlassSettings? materialSettings;
  final bool forceEnabled;

  @override
  Widget build(BuildContext context) {
    if (!forceEnabled && !PiliGlass.enabled) return currentChild ?? child;
    return LiquidGlassLens(
      useImpellerBackdrop: true,
      style: PiliGlass.styleFor(
        context,
        radius: radius,
        role: role,
        materialSettings: materialSettings,
      ),
      child: child,
    );
  }
}

class PiliGlassPressable extends StatefulWidget {
  const PiliGlassPressable({
    super.key,
    required this.child,
    this.pressedScale = 0.96,
    this.highlightRadius,
    this.enabled = true,
  });

  final Widget child;
  final double pressedScale;
  final BorderRadius? highlightRadius;
  final bool enabled;

  @override
  State<PiliGlassPressable> createState() => _PiliGlassPressableState();
}

class _PiliGlassPressableState extends State<PiliGlassPressable> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || !PiliGlass.enabled || PiliGlass.reduceMotion(context)) {
      return widget.child;
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    Widget content = widget.child;
    if (widget.highlightRadius case final radius?) {
      content = Stack(
        fit: StackFit.passthrough,
        children: [
          content,
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: _pressed ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 90),
                curve: Curves.easeOut,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    color: isDark
                        ? const Color(0x16FFFFFF)
                        : const Color(0x10000000),
                    border: Border.all(
                      color: isDark
                          ? const Color(0x30FFFFFF)
                          : const Color(0x24FFFFFF),
                      width: 0.75,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: content,
      ),
    );
  }
}

/// A standalone surface with the exact effective material of the home bottom
/// navigation capsule. Geometry may differ, but no optical parameter is
/// scaled or made transparent for the smaller control.
class PiliGlassNavigationSurface extends StatelessWidget {
  const PiliGlassNavigationSurface({
    super.key,
    required this.child,
    required this.radius,
    this.currentChild,
    this.materialSettings,
    this.forceEnabled = false,
  });

  final Widget child;
  final Widget? currentChild;
  final double radius;
  final LiquidGlassSettings? materialSettings;
  final bool forceEnabled;

  @override
  Widget build(BuildContext context) {
    if (!forceEnabled && !PiliGlass.enabled) return currentChild ?? child;
    return LiquidGlassLens(
      useImpellerBackdrop: true,
      style: PiliGlass.navigationMaterialStyle(
        context,
        radius: radius,
        materialSettings: materialSettings,
      ),
      child: child,
    );
  }
}

class PiliGlassGroup extends StatelessWidget {
  const PiliGlassGroup({
    super.key,
    required this.child,
    this.radius = 28,
  });

  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    if (!PiliGlass.enabled) return child;
    return LiquidGlassGroup(
      smoothness: null,
      useImpellerBackdrop: true,
      useEngineBlur: PiliGlass.groupEngineBlurEnabled,
      style: PiliGlass.styleFor(context, radius: radius),
      child: child,
    );
  }
}

class PiliGlassHeader extends StatelessWidget {
  const PiliGlassHeader({
    super.key,
    required this.child,
    this.currentChild,
    this.margin = const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    this.radius = 26,
    this.primary = false,
    this.showScrollEdge = true,
    this.scrollEdgeExtent = PiliGlass.appBarEdgeExtent,
  });

  final Widget child;
  final Widget? currentChild;
  final EdgeInsetsGeometry margin;
  final double radius;
  final bool primary;
  final bool showScrollEdge;
  final double scrollEdgeExtent;

  @override
  Widget build(BuildContext context) {
    if (!PiliGlass.enabled) return currentChild ?? child;
    final topInset = primary ? MediaQuery.viewPaddingOf(context).top : 0.0;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (showScrollEdge)
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            bottom: -scrollEdgeExtent,
            child: const PiliGlassScrollEdge(edge: PiliGlassEdge.top),
          ),
        Padding(
          padding: EdgeInsets.only(top: topInset),
          child: Padding(
            padding: margin,
            child: PiliGlassSurface(
              radius: radius,
              role: PiliGlassMaterialRole.panel,
              child: child,
            ),
          ),
        ),
      ],
    );
  }
}

/// Liquid-only shell for the video page's interaction row.
///
/// [currentChild] remains the complete legacy implementation so disabling the
/// Liquid visual style restores the previous layout and paint path exactly.
class PiliGlassPlaybackBar extends StatelessWidget {
  const PiliGlassPlaybackBar({
    super.key,
    required this.child,
    required this.currentChild,
    this.useLiquidGlass = true,
    this.height = PiliGlass.playbackBarHeight,
  });

  final Widget child;
  final Widget currentChild;
  final bool useLiquidGlass;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (!useLiquidGlass || !PiliGlass.enabled) return currentChild;
    return SizedBox(
      height: height,
      child: PiliGlassNavigationSurface(
        forceEnabled: true,
        radius: height / 2,
        child: child,
      ),
    );
  }
}

/// Places the playback interaction row over the real scrolling content.
///
/// The Liquid branch gives [child] the complete viewport so that content can
/// scroll behind the lens. Callers keep the first frame readable by inserting
/// [PiliGlass.playbackBarHeight] at the start of their actual scroll content.
/// The legacy branch preserves the original bar-above-content geometry.
class PiliGlassPlaybackLayout extends StatelessWidget {
  const PiliGlassPlaybackLayout({
    super.key,
    required this.bar,
    required this.child,
  });

  final Widget bar;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!PiliGlass.enabled) {
      return Column(
        children: [
          bar,
          Expanded(child: child),
        ],
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        Positioned(
          top: PiliGlass.playbackBarVerticalMargin,
          left: PiliGlass.playbackBarHorizontalMargin,
          right: PiliGlass.playbackBarHorizontalMargin,
          child: bar,
        ),
      ],
    );
  }
}

/// A normal-size FAB whose solid fill is replaced by the home navigation
/// material while keeping the legacy control's geometry and interaction.
class PiliGlassFloatingActionButton extends StatelessWidget {
  const PiliGlassFloatingActionButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.tooltip,
    this.heroTag,
    this.useLiquidGlass = false,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final String? tooltip;
  final Object? heroTag;
  final bool useLiquidGlass;

  Widget _legacyButton() {
    return FloatingActionButton(
      heroTag: heroTag,
      onPressed: onPressed,
      tooltip: tooltip,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!useLiquidGlass || !PiliGlass.enabled) {
      return _legacyButton();
    }

    final colors = ColorScheme.of(context);
    final fabTheme = FloatingActionButtonTheme.of(context);
    final foregroundColor =
        fabTheme.foregroundColor ?? colors.onPrimaryContainer;
    final borderRadius = BorderRadius.circular(
      PiliGlass.floatingActionButtonRadius,
    );

    Widget button = PiliGlassPressable(
      highlightRadius: borderRadius,
      child: SizedBox.square(
        dimension: PiliGlass.floatingActionButtonSize,
        child: PiliGlassNavigationSurface(
          forceEnabled: true,
          radius: PiliGlass.floatingActionButtonRadius,
          child: Material(
            type: MaterialType.transparency,
            shape: RoundedRectangleBorder(borderRadius: borderRadius),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              borderRadius: borderRadius,
              child: Center(
                child: IconTheme.merge(
                  data: IconThemeData(color: foregroundColor, size: 24),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (tooltip case final tooltip?) {
      button = Tooltip(message: tooltip, child: button);
    }
    if (heroTag case final heroTag?) {
      button = Hero(tag: heroTag, child: button);
    }

    return Semantics(
      button: true,
      enabled: onPressed != null,
      child: button,
    );
  }
}

/// A top-page selector that keeps Flutter's [TabController] contract while
/// giving Liquid pages the same moving selection material as the bottom bar.
///
/// Travel follows the page controller, while the bottom bar's shared pill
/// finishes its size and material transition before handing over to a matching
/// static fill. Reversing a page mid-landing preserves the live pill's state.
class PiliGlassTabBar extends StatelessWidget {
  const PiliGlassTabBar({
    super.key,
    required this.controller,
    required this.labels,
    required this.current,
    this.onTap,
    this.height = kTextTabBarHeight,
    this.padding = 5,
    this.growHeight = 8,
    this.selectedColor,
    this.unselectedColor,
    this.labelStyle,
    this.unselectedLabelStyle,
    this.compact = false,
  }) : assert(labels.length > 0);

  final TabController controller;
  final List<String> labels;
  final Widget current;
  final ValueChanged<int>? onTap;
  final double height;
  final double padding;
  final double growHeight;
  final Color? selectedColor;
  final Color? unselectedColor;
  final TextStyle? labelStyle;
  final TextStyle? unselectedLabelStyle;

  /// Uses fixed label-width cells in a horizontally scrollable strip.
  ///
  /// Disabled by default so routed pages keep their existing equal-width
  /// behavior. Sidebar main-page headers opt in explicitly.
  final bool compact;

  void _select(BuildContext context, int index) {
    if (index != controller.index) {
      if (PiliGlass.reduceMotion(context)) {
        controller.index = index;
      } else {
        controller.animateTo(
          index,
          duration: PiliGlass.motionDuration(context),
          curve: Curves.easeOutCubic,
        );
      }
    }
    onTap?.call(index);
  }

  @override
  Widget build(BuildContext context) {
    if (!PiliGlass.enabled) return current;
    assert(labels.length == controller.length);

    final colors = ColorScheme.of(context);
    final tabsTheme = TabBarTheme.of(context);
    final selected = selectedColor ?? colors.primary;
    final unselected = unselectedColor ?? PiliGlassTheme.of(context).foreground;
    final selectedTextStyle =
        labelStyle ??
        tabsTheme.labelStyle ??
        Theme.of(context).textTheme.titleSmall ??
        const TextStyle(fontSize: 14);
    final unselectedText =
        unselectedLabelStyle ??
        tabsTheme.unselectedLabelStyle ??
        selectedTextStyle;
    final effectiveSelectedText = selectedTextStyle.copyWith(
      color: selected,
      fontWeight: selectedTextStyle.fontWeight ?? FontWeight.w600,
    );
    final effectiveUnselectedText = unselectedText.copyWith(
      color: unselected,
    );
    final reduceMotion = PiliGlass.reduceMotion(context);

    if (compact) {
      return _PiliGlassCompactTabBar(
        controller: controller,
        labels: labels,
        onTap: onTap,
        height: height,
        padding: padding,
        growHeight: growHeight,
        selectedTextStyle: effectiveSelectedText,
        unselectedTextStyle: effectiveUnselectedText,
        reduceMotion: reduceMotion,
      );
    }

    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final cellWidth = (width - padding * 2) / labels.length;
          if (labels.length >= 5 && cellWidth < 64.0) {
            return _PiliGlassCompactTabBar(
              controller: controller,
              labels: labels,
              onTap: onTap,
              height: height,
              padding: padding,
              growHeight: growHeight,
              selectedTextStyle: effectiveSelectedText,
              unselectedTextStyle: effectiveUnselectedText,
              reduceMotion: reduceMotion,
            );
          }
          final cellHeight = height - padding * 2;
          final maxExtraWidth = growHeight * (cellWidth / cellHeight);
          final maxPillHeight = cellHeight + growHeight;
          final maxPillWidth = cellWidth + maxExtraWidth;
          final movingStyle = PiliGlass.selectionPillGlassStyle(
            context,
            radius: maxPillHeight / 2,
          );
          final restingStyle = PiliGlass.selectionPillRestStyle(
            context,
            radius: cellHeight / 2,
          );

          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: AnimatedBuilder(
                  // Completion can change indexIsChanging without changing
                  // the animation value. Observe both to release the lift.
                  animation: Listenable.merge([
                    controller.animation!,
                    controller,
                  ]),
                  builder: (context, child) {
                    final animatedIndex = reduceMotion
                        ? controller.index.toDouble()
                        : controller.animation!.value.clamp(
                            0.0,
                            labels.length - 1.0,
                          );
                    final distance = (animatedIndex - controller.index).abs();
                    return LiquidGlassSelectionPill(
                      key: ObjectKey(controller),
                      center: Offset(
                        padding + (animatedIndex + 0.5) * cellWidth,
                        height / 2,
                      ),
                      restSize: Size(cellWidth, cellHeight),
                      activeSize: Size(maxPillWidth, maxPillHeight),
                      active:
                          !reduceMotion &&
                          (controller.indexIsChanging || distance > 0.001),
                      disableAnimations: reduceMotion,
                      style: movingStyle,
                      restStyle: restingStyle,
                    );
                  },
                ),
              ),
              Positioned.fill(
                child: AnimatedBuilder(
                  // TabController itself reports committed-index changes but
                  // not every animation tick, so labels avoid rebuilding for
                  // each shader-motion frame.
                  animation: controller,
                  builder: (context, child) => Padding(
                    padding: EdgeInsets.all(padding),
                    child: Row(
                      children: [
                        for (var index = 0; index < labels.length; index++)
                          Expanded(
                            child: Semantics(
                              button: true,
                              selected: controller.index == index,
                              label: labels[index],
                              onTap: () => _select(context, index),
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => _select(context, index),
                                child: Center(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: ExcludeSemantics(
                                      child: Text(
                                        labels[index],
                                        maxLines: 1,
                                        style: controller.index == index
                                            ? effectiveSelectedText
                                            : effectiveUnselectedText,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PiliGlassCompactTabBar extends StatefulWidget {
  const _PiliGlassCompactTabBar({
    required this.controller,
    required this.labels,
    required this.height,
    required this.padding,
    required this.growHeight,
    required this.selectedTextStyle,
    required this.unselectedTextStyle,
    required this.reduceMotion,
    this.onTap,
  });

  final TabController controller;
  final List<String> labels;
  final ValueChanged<int>? onTap;
  final double height;
  final double padding;
  final double growHeight;
  final TextStyle selectedTextStyle;
  final TextStyle unselectedTextStyle;
  final bool reduceMotion;

  @override
  State<_PiliGlassCompactTabBar> createState() =>
      _PiliGlassCompactTabBarState();
}

class _PiliGlassCompactTabBarState extends State<_PiliGlassCompactTabBar> {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _viewportKey = GlobalKey();
  late List<GlobalKey> _itemKeys;
  int? _lastIndex;
  bool _ensureVisibleScheduled = false;
  double? _lastCellWidth;
  double? _lastViewportWidth;

  @override
  void initState() {
    super.initState();
    _itemKeys = List.generate(widget.labels.length, (_) => GlobalKey());
    _lastIndex = widget.controller.index;
    widget.controller.addListener(_handleController);
    _scheduleEnsureVisible();
  }

  @override
  void didUpdateWidget(covariant _PiliGlassCompactTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleController);
      widget.controller.addListener(_handleController);
      _lastIndex = widget.controller.index;
      _scheduleEnsureVisible();
    }
    if (oldWidget.labels.length != widget.labels.length) {
      _itemKeys = List.generate(widget.labels.length, (_) => GlobalKey());
      _scheduleEnsureVisible();
    }
  }

  void _handleController() {
    final index = widget.controller.index;
    if (_lastIndex == index) return;
    _lastIndex = index;
    _scheduleEnsureVisible();
  }

  void _scheduleEnsureVisible() {
    if (_ensureVisibleScheduled) return;
    _ensureVisibleScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _ensureVisibleScheduled = false;
      if (!mounted) return;
      _ensureSelectedItemVisible();
    });
  }

  void _scheduleForLayoutChange(double cellWidth, double viewportWidth) {
    const tolerance = 0.01;
    final layoutChanged =
        _lastCellWidth == null ||
        (_lastCellWidth! - cellWidth).abs() > tolerance ||
        _lastViewportWidth == null ||
        (_lastViewportWidth! - viewportWidth).abs() > tolerance;
    _lastCellWidth = cellWidth;
    _lastViewportWidth = viewportWidth;
    if (layoutChanged) _scheduleEnsureVisible();
  }

  void _ensureSelectedItemVisible() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (!position.hasContentDimensions ||
        !position.hasViewportDimension ||
        position.viewportDimension <= 0 ||
        position.maxScrollExtent <= 0.01) {
      return;
    }

    final index = widget.controller.index;
    if (index < 0 || index >= _itemKeys.length) return;
    final itemRenderObject = _itemKeys[index].currentContext
        ?.findRenderObject();
    final viewportRenderObject = _viewportKey.currentContext
        ?.findRenderObject();
    if (itemRenderObject is! RenderBox ||
        viewportRenderObject is! RenderBox ||
        !itemRenderObject.attached ||
        !viewportRenderObject.attached ||
        !itemRenderObject.hasSize ||
        !viewportRenderObject.hasSize) {
      return;
    }

    final itemRect = MatrixUtils.transformRect(
      itemRenderObject.getTransformTo(viewportRenderObject),
      Offset.zero & itemRenderObject.size,
    );
    const visibilityTolerance = 0.5;
    final visibleLeft = itemRect.left >= -visibilityTolerance;
    final visibleRight =
        itemRect.right <= viewportRenderObject.size.width + visibilityTolerance;
    if (visibleLeft && visibleRight) return;

    position.ensureVisible(
      itemRenderObject,
      duration: widget.reduceMotion
          ? Duration.zero
          : PiliGlass.motionDuration(context),
      curve: Curves.easeOutCubic,
      alignmentPolicy: itemRect.left < 0
          ? ScrollPositionAlignmentPolicy.keepVisibleAtStart
          : ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
  }

  void _select(int index) {
    if (index != widget.controller.index) {
      if (widget.reduceMotion) {
        widget.controller.index = index;
      } else {
        widget.controller.animateTo(
          index,
          duration: PiliGlass.motionDuration(context),
          curve: Curves.easeOutCubic,
        );
      }
    }
    widget.onTap?.call(index);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleController);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    var widest = 0.0;
    for (final label in widget.labels) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: widget.selectedTextStyle),
        maxLines: 1,
        textDirection: direction,
        textScaler: textScaler,
      )..layout();
      widest = math.max(widest, painter.width);
    }
    final cellWidth = math.max(72.0, widest + 32);
    final stripWidth = cellWidth * widget.labels.length + widget.padding * 2;
    final cellHeight = widget.height - widget.padding * 2;
    final maxExtraWidth = widget.growHeight * (cellWidth / cellHeight);
    final maxPillHeight = cellHeight + widget.growHeight;
    final movingStyle = PiliGlass.selectionPillGlassStyle(
      context,
      radius: maxPillHeight / 2,
    );
    final restingStyle = PiliGlass.selectionPillRestStyle(
      context,
      radius: cellHeight / 2,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : stripWidth;
        _scheduleForLayoutChange(cellWidth, viewportWidth);
        return SizedBox(
          key: _viewportKey,
          height: widget.height,
          child: ScrollConfiguration(
            behavior: const NoOverscrollIndicator(),
            child: SingleChildScrollView(
              controller: _scrollController,
              scrollDirection: Axis.horizontal,
              physics: const ClampingScrollPhysics(),
              child: SizedBox(
              width: stripWidth,
              height: widget.height,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: AnimatedBuilder(
                      animation: Listenable.merge([
                        widget.controller.animation!,
                        widget.controller,
                      ]),
                      builder: (context, child) {
                        final animatedIndex = widget.reduceMotion
                            ? widget.controller.index.toDouble()
                            : widget.controller.animation!.value.clamp(
                                0.0,
                                widget.labels.length - 1.0,
                              );
                        final distance =
                            (animatedIndex - widget.controller.index).abs();
                        return LiquidGlassSelectionPill(
                          key: ObjectKey(widget.controller),
                          center: Offset(
                            widget.padding + (animatedIndex + 0.5) * cellWidth,
                            widget.height / 2,
                          ),
                          restSize: Size(cellWidth, cellHeight),
                          activeSize: Size(
                            cellWidth + maxExtraWidth,
                            maxPillHeight,
                          ),
                          active:
                              !widget.reduceMotion &&
                              (widget.controller.indexIsChanging ||
                                  distance > 0.001),
                          disableAnimations: widget.reduceMotion,
                          style: movingStyle,
                          restStyle: restingStyle,
                        );
                      },
                    ),
                  ),
                  Positioned.fill(
                    child: AnimatedBuilder(
                      animation: widget.controller,
                      builder: (context, child) => Padding(
                        padding: EdgeInsets.all(widget.padding),
                        child: Row(
                          children: [
                            for (
                              var index = 0;
                              index < widget.labels.length;
                              index++
                            )
                              SizedBox(
                                key: _itemKeys[index],
                                width: cellWidth,
                                child: Semantics(
                                  button: true,
                                  selected: widget.controller.index == index,
                                  label: widget.labels[index],
                                  onTap: () => _select(index),
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => _select(index),
                                    child: Center(
                                      child: ExcludeSemantics(
                                        child: Text(
                                          widget.labels[index],
                                          maxLines: 1,
                                          style:
                                              widget.controller.index == index
                                              ? widget.selectedTextStyle
                                              : widget.unselectedTextStyle,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            ),
          ),
        );
      },
    );
  }
}

class PiliGlassRail extends StatelessWidget {
  const PiliGlassRail({
    super.key,
    required this.child,
    this.margin = const EdgeInsets.all(PiliGlass.railGap),
    this.radius = 30,
  });

  final Widget child;
  final EdgeInsetsGeometry margin;
  final double radius;

  @override
  Widget build(BuildContext context) {
    if (!PiliGlass.enabled) return child;
    final viewPadding = MediaQuery.viewPaddingOf(context);
    final resolved = margin.resolve(Directionality.of(context));
    final effectivePadding = EdgeInsets.fromLTRB(
      resolved.left,
      resolved.top + viewPadding.top,
      resolved.right,
      resolved.bottom + viewPadding.bottom,
    );
    return Padding(
      padding: effectivePadding,
      child: PiliGlassSurface(
        radius: radius,
        role: PiliGlassMaterialRole.panel,
        child: MediaQuery.removePadding(
          context: context,
          removeTop: true,
          removeBottom: true,
          child: child,
        ),
      ),
    );
  }
}

class PiliGlassNavigationItem {
  const PiliGlassNavigationItem({
    required this.label,
    required this.iconBuilder,
  });

  final String label;
  final Widget Function(bool selected) iconBuilder;
}

class PiliGlassBottomNavigation extends StatefulWidget {
  const PiliGlassBottomNavigation({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onChanged,
  });

  final List<PiliGlassNavigationItem> items;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  State<PiliGlassBottomNavigation> createState() =>
      _PiliGlassBottomNavigationState();
}

class _PiliGlassBottomNavigationState extends State<PiliGlassBottomNavigation> {
  static const double _itemPadding = 5;

  /// `liquid_glass_easy` starts its hold-to-grab gesture after 100 ms.
  /// A longer press belongs to that interaction and must not refresh a tab.
  static const Duration _holdToGrabDelay = Duration(milliseconds: 100);

  int? _activePointer;
  int? _downIndex;
  Offset? _downPosition;
  Timer? _holdTimer;
  bool _holdToGrabElapsed = false;
  bool _movedBeyondTapSlop = false;

  int? _indexAt(Offset position, Rect hitRect) {
    if (!hitRect.contains(position)) return null;
    final cellWidth = hitRect.width / widget.items.length;
    return ((position.dx - hitRect.left) / cellWidth).floor().clamp(
      0,
      widget.items.length - 1,
    );
  }

  void _handlePointerDown(PointerDownEvent event, Rect hitRect) {
    if (_activePointer != null || event.buttons != kPrimaryButton) return;
    final index = _indexAt(event.localPosition, hitRect);
    if (index == null) return;

    _activePointer = event.pointer;
    _downIndex = index;
    _downPosition = event.localPosition;
    _holdToGrabElapsed = false;
    _movedBeyondTapSlop = false;
    _holdTimer = Timer(_holdToGrabDelay, () {
      if (_activePointer == event.pointer) _holdToGrabElapsed = true;
    });
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (event.pointer != _activePointer || _movedBeyondTapSlop) return;
    final downPosition = _downPosition;
    if (downPosition != null &&
        (event.localPosition - downPosition).distance > kTouchSlop) {
      _movedBeyondTapSlop = true;
    }
  }

  void _handlePointerUp(PointerUpEvent event, Rect hitRect) {
    if (event.pointer != _activePointer) return;
    final pointer = event.pointer;
    final downIndex = _downIndex;
    final upIndex = _indexAt(event.localPosition, hitRect);
    final isQuickReselect =
        downIndex != null &&
        !_holdToGrabElapsed &&
        !_movedBeyondTapSlop &&
        upIndex == downIndex &&
        downIndex == widget.selectedIndex;

    // Keep the pointer active until the event dispatch completes. The package's
    // Skia fallback reports a selected-item tap itself, while its Impeller path
    // drops it. Deferring lets [_handlePackageChanged] suppress the former so
    // both renderers expose exactly one callback through this adapter.
    scheduleMicrotask(() {
      if (!mounted || _activePointer != pointer) return;
      _clearPointer();
      if (isQuickReselect && widget.selectedIndex == downIndex) {
        widget.onChanged(downIndex);
      }
    });
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    if (event.pointer == _activePointer) _clearPointer();
  }

  void _clearPointer() {
    _activePointer = null;
    _downIndex = null;
    _downPosition = null;
    _holdTimer?.cancel();
    _holdTimer = null;
    _holdToGrabElapsed = false;
    _movedBeyondTapSlop = false;
  }

  void _handlePackageChanged(int index) {
    if (index == widget.selectedIndex && _activePointer != null) return;
    widget.onChanged(index);
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = PiliGlassTheme.of(context);
    final colors = ColorScheme.of(context);
    final media = MediaQuery.of(context);
    final maxWidth = (media.size.width - media.viewPadding.horizontal - 24)
        .clamp(1.0, double.infinity);
    final minWidth = maxWidth < 220 ? maxWidth : 220.0;
    final width = (widget.items.length * 74.0 + 16).clamp(
      minWidth,
      maxWidth,
    );
    final reduceMotion = media.disableAnimations;
    final useKyantMaterial =
        PiliGlass.opticsProfile == GlassOpticsProfile.kyant;
    final restingPillColor = PiliGlass.selectionPillColor(context);
    final barStyle = PiliGlass.navigationMaterialStyle(
      context,
      radius: PiliGlass.navigationHeight / 2,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final hitRect = Rect.fromLTWH(
          (constraints.maxWidth - width) / 2 + _itemPadding,
          constraints.maxHeight -
              media.padding.bottom -
              PiliGlass.navigationGap -
              PiliGlass.navigationHeight +
              _itemPadding,
          width - _itemPadding * 2,
          PiliGlass.navigationHeight - _itemPadding * 2,
        );

        return Listener(
          onPointerDown: (event) => _handlePointerDown(event, hitRect),
          onPointerMove: _handlePointerMove,
          onPointerUp: (event) => _handlePointerUp(event, hitRect),
          onPointerCancel: _handlePointerCancel,
          child: LiquidGlassTabBar.withImpeller(
            items: widget.items
                .map(
                  (item) => LiquidGlassTabBarItem(
                    label: item.label,
                    iconBuilder: (context, glyph) => SizedBox.square(
                      dimension: glyph.size,
                      child: IconTheme(
                        data: IconThemeData(
                          color: glyph.color,
                          size: glyph.size,
                        ),
                        child: Center(
                          child: item.iconBuilder(glyph.selected),
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
            selectedIndex: widget.selectedIndex,
            onChanged: _handlePackageChanged,
            width: width,
            height: PiliGlass.navigationHeight,
            margin: const EdgeInsets.only(bottom: PiliGlass.navigationGap),
            itemPadding: _itemPadding,
            style: barStyle,
            itemStyle: LiquidGlassTabItemStyle(
              selectedColor: colors.primary,
              unselectedColor: colors.onSurface.withValues(
                alpha: colors.brightness == Brightness.dark ? 0.78 : 0.72,
              ),
              iconSize: 22,
              underGlassIconSize: reduceMotion
                  ? 22
                  : useKyantMaterial
                  ? (widget.items.length >= 5 ? 24.5 : 26.4)
                  : 23,
              labelFontSize: 10.5,
              underGlassLabelFontSize: reduceMotion
                  ? 10.5
                  : useKyantMaterial
                  ? (widget.items.length >= 5 ? 11.4 : 12.2)
                  : 11,
              iconLabelGap: 2,
            ),
            pillStyle: LiquidGlassTabPillStyle(
              mode: reduceMotion
                  ? LiquidGlassPillMode.none
                  : LiquidGlassPillMode.impellerOnly,
              animated: !reduceMotion,
              animationDuration: tokens.motionDuration,
              growHeight: useKyantMaterial
                  ? (widget.items.length >= 5 ? 14 : 20)
                  : 6,
              distortion: tokens.distortion,
              distortionWidth: tokens.distortionWidth,
              travelStiffness: 300,
              travelDamping: 34,
              color: restingPillColor,
              rest: PiliGlass.selectionPillRestStyle(
                context,
                radius: useKyantMaterial ? 28 : 24,
              ),
              glassStyle: PiliGlass.selectionPillGlassStyle(
                context,
                radius: 28,
              ),
              magnifierPill: LiquidGlassTabMagnifierPillStyle(
                enabled: !useKyantMaterial,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Shared one-line floating header for Liquid main pages in sidebar mode.
class PiliGlassSidebarPageHeader extends StatelessWidget
    implements PreferredSizeWidget {
  const PiliGlassSidebarPageHeader({
    super.key,
    this.title,
    this.categories,
    this.leading,
    this.actions,
    this.showScrollEdge = true,
  }) : assert(title != null || categories != null);

  static const double panelHeight = 56;
  static const double verticalMargin = 6;
  static const double contentClearance = panelHeight + verticalMargin * 2 + 8;

  final Widget? title;
  final Widget? categories;
  final Widget? leading;
  final List<Widget>? actions;
  final bool showScrollEdge;

  @override
  Size get preferredSize => const Size.fromHeight(
    panelHeight + verticalMargin * 2,
  );

  @override
  Widget build(BuildContext context) {
    final foreground = PiliGlassTheme.of(context).foreground;
    final titleStyle =
        Theme.of(context).appBarTheme.titleTextStyle ??
        Theme.of(context).textTheme.titleMedium ??
        const TextStyle(fontSize: 16);
    return PiliGlassHeader(
      margin: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: verticalMargin,
      ),
      radius: 28,
      showScrollEdge: showScrollEdge,
      child: SizedBox(
        height: panelHeight,
        child: Material(
          type: MaterialType.transparency,
          child: IconTheme(
            data: IconThemeData(color: foreground),
            child: Row(
              children: [
                if (leading case final leading?)
                  SizedBox.square(
                    dimension: panelHeight,
                    child: Center(child: leading),
                  ),
                Expanded(
                  child:
                      categories ??
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Semantics(
                          header: true,
                          child: DefaultTextStyle(
                            style: titleStyle.copyWith(color: foreground),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            child: title!,
                          ),
                        ),
                      ),
                ),
                if (actions case final actions? when actions.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: actions,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class PiliGlassAppBar extends StatelessWidget implements PreferredSizeWidget {
  const PiliGlassAppBar({
    super.key,
    required this.title,
    this.leading,
    this.actions,
    this.current,
    this.primary = true,
    this.centerTitle = false,
    this.toolbarHeight = kToolbarHeight,
    this.titleSpacing,
    this.leadingWidth,
    this.automaticallyImplyLeading = true,
    this.bottom,
    this.bottomHeight = 0,
    this.showScrollEdge = true,
  });

  final Widget title;
  final Widget? leading;
  final List<Widget>? actions;
  final PreferredSizeWidget? current;
  final bool primary;
  final bool centerTitle;
  final double toolbarHeight;
  final double? titleSpacing;
  final double? leadingWidth;
  final bool automaticallyImplyLeading;
  final Widget? bottom;
  final double bottomHeight;
  final bool showScrollEdge;

  @override
  Size get preferredSize => Size.fromHeight(toolbarHeight + bottomHeight);

  @override
  Widget build(BuildContext context) {
    if (!PiliGlass.enabled) {
      return current ??
          AppBar(
            primary: primary,
            centerTitle: centerTitle,
            toolbarHeight: toolbarHeight,
            titleSpacing: titleSpacing,
            leadingWidth: leadingWidth,
            automaticallyImplyLeading: automaticallyImplyLeading,
            title: title,
            leading: leading,
            actions: actions,
            bottom: bottom == null
                ? null
                : PreferredSize(
                    preferredSize: Size.fromHeight(bottomHeight),
                    child: bottom!,
                  ),
          );
    }
    final topInset = primary ? MediaQuery.viewPaddingOf(context).top : 0.0;
    final canPop = Navigator.maybeOf(context)?.canPop() ?? false;
    final effectiveLeading =
        leading ??
        (automaticallyImplyLeading && canPop ? const BackButton() : null);
    final titleStyle =
        Theme.of(context).appBarTheme.titleTextStyle ??
        Theme.of(context).textTheme.titleMedium ??
        const TextStyle(fontSize: 16);
    final foreground = PiliGlassTheme.of(context).foreground;
    final height =
        topInset + preferredSize.height + PiliGlass.appBarVerticalMargin;

    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // SimpleScaffold leaves floating chrome unconstrained, whereas
          // Flutter's Scaffold tightens it to preferredSize. Preserve the
          // decorative margin when it fits without shrinking toolbar content.
          final availableHeight = constraints.hasBoundedHeight
              ? constraints.maxHeight
              : height;
          final availableMargin =
              (availableHeight - topInset - preferredSize.height).clamp(
                0.0,
                PiliGlass.appBarVerticalMargin,
              );
          final topMargin = availableMargin * 0.4;
          final bottomMargin = availableMargin - topMargin;

          return Stack(
            clipBehavior: Clip.none,
            children: [
              if (showScrollEdge)
                const Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  bottom: -PiliGlass.appBarEdgeExtent,
                  child: PiliGlassScrollEdge(edge: PiliGlassEdge.top),
                ),
              Positioned.fill(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    8,
                    topInset + topMargin,
                    8,
                    bottomMargin,
                  ),
                  child: PiliGlassSurface(
                    radius: 28,
                    role: PiliGlassMaterialRole.panel,
                    child: Material(
                      type: MaterialType.transparency,
                      child: IconTheme(
                        data: IconThemeData(color: foreground),
                        child: Column(
                          children: [
                            SizedBox(
                              height: toolbarHeight,
                              child: NavigationToolbar(
                                leading: effectiveLeading == null
                                    ? null
                                    : SizedBox(
                                        width: leadingWidth ?? toolbarHeight,
                                        child: Center(
                                          child: PiliGlassPressable(
                                            pressedScale: 0.94,
                                            child: effectiveLeading,
                                          ),
                                        ),
                                      ),
                                middle: Semantics(
                                  header: true,
                                  child: DefaultTextStyle(
                                    style: titleStyle.copyWith(
                                      color: foreground,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    child: title,
                                  ),
                                ),
                                trailing: actions == null || actions!.isEmpty
                                    ? null
                                    : Padding(
                                        padding: const EdgeInsets.only(
                                          right: 4,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: actions!
                                              .map(
                                                (action) => PiliGlassPressable(
                                                  pressedScale: 0.94,
                                                  child: action,
                                                ),
                                              )
                                              .toList(growable: false),
                                        ),
                                      ),
                                centerMiddle: centerTitle,
                                middleSpacing:
                                    titleSpacing ??
                                    NavigationToolbar.kMiddleSpacing,
                              ),
                            ),
                            if (bottom case final bottom?)
                              SizedBox(height: bottomHeight, child: bottom),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// A title/selection-state template that swaps content inside one lens.
class PiliGlassSelectableAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  const PiliGlassSelectableAppBar({
    super.key,
    required this.selecting,
    required this.title,
    required this.selectionTitle,
    required this.onCancel,
    required this.onSelectAll,
    required this.onRemove,
    this.actions,
    this.selectionActions,
    this.current,
    this.primary = true,
    this.titleSpacing,
    this.automaticallyImplyLeading = true,
    this.bottom,
    this.bottomHeight = 0,
  });

  final bool selecting;
  final Widget title;
  final Widget selectionTitle;
  final VoidCallback onCancel;
  final VoidCallback onSelectAll;
  final VoidCallback onRemove;
  final List<Widget>? actions;
  final List<Widget>? selectionActions;
  final PreferredSizeWidget? current;
  final bool primary;
  final double? titleSpacing;
  final bool automaticallyImplyLeading;
  final Widget? bottom;
  final double bottomHeight;

  @override
  Size get preferredSize => Size.fromHeight(kToolbarHeight + bottomHeight);

  @override
  Widget build(BuildContext context) {
    final compact = TextButton.styleFrom(visualDensity: VisualDensity.compact);
    final selectionButtons = <Widget>[
      TextButton(
        style: compact,
        onPressed: onSelectAll,
        child: const Text('全选'),
      ),
      ...?selectionActions,
      TextButton(
        style: compact,
        onPressed: onRemove,
        child: Text(
          '移除',
          style: TextStyle(color: ColorScheme.of(context).error),
        ),
      ),
      const SizedBox(width: 6),
    ];

    return PiliGlassAppBar(
      current: current,
      primary: primary,
      titleSpacing: titleSpacing,
      automaticallyImplyLeading: automaticallyImplyLeading,
      leading: selecting
          ? IconButton(
              tooltip: '取消',
              onPressed: onCancel,
              icon: const Icon(Icons.close_outlined),
            )
          : null,
      title: selecting ? selectionTitle : title,
      actions: selecting ? selectionButtons : actions,
      bottom: bottom,
      bottomHeight: bottomHeight,
    );
  }
}

/// Keeps main-page content separate from the floating navigation decoration.
class PiliGlassMainBody extends StatelessWidget {
  const PiliGlassMainBody({
    super.key,
    required this.insets,
    required this.showBottomEdge,
    required this.child,
  });

  final EdgeInsets insets;
  final bool showBottomEdge;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final content = MainChromeInsets(insets: insets, child: child);
    if (!PiliGlass.enabled) return content;
    // Navigation changes must not reparent the page subtree during rotation.
    return Stack(
      fit: StackFit.expand,
      children: [
        content,
        if (showBottomEdge)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height:
                PiliGlass.navigationClearance(context) +
                PiliGlass.navigationEdgeExtent,
            child: const PiliGlassScrollEdge(edge: PiliGlassEdge.bottom),
          ),
      ],
    );
  }
}

class MainChromeInsets extends InheritedWidget {
  const MainChromeInsets({
    super.key,
    required this.insets,
    required super.child,
  });

  final EdgeInsets insets;

  static EdgeInsets of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MainChromeInsets>()?.insets ??
      EdgeInsets.zero;

  static EdgeInsets merge(EdgeInsets first, EdgeInsets second) =>
      EdgeInsets.fromLTRB(
        math.max(first.left, second.left),
        math.max(first.top, second.top),
        math.max(first.right, second.right),
        math.max(first.bottom, second.bottom),
      );

  static EdgeInsets resolve(
    BuildContext context, {
    EdgeInsets minimum = EdgeInsets.zero,
  }) => merge(of(context), minimum);

  /// Keeps the current branch byte-for-byte compatible while allowing the
  /// Liquid branch to inherit floating chrome clearances.
  static EdgeInsets resolveScrollPadding(
    BuildContext context, {
    required EdgeInsets current,
    EdgeInsets liquidMinimum = EdgeInsets.zero,
    bool includeHorizontal = false,
  }) {
    if (!PiliGlass.enabled) return current;
    final bottomSafe = MediaQuery.viewPaddingOf(context).bottom;
    final inherited = of(context);
    final chrome = EdgeInsets.fromLTRB(
      includeHorizontal ? inherited.left : 0,
      inherited.top,
      includeHorizontal ? inherited.right : 0,
      inherited.bottom,
    );
    return merge(
      chrome,
      merge(liquidMinimum, EdgeInsets.only(bottom: bottomSafe)),
    );
  }

  @override
  bool updateShouldNotify(MainChromeInsets oldWidget) =>
      oldWidget.insets != insets;
}

/// Reserves only interactive page content from floating main chrome. The
/// page material itself remains full-size underneath the rail.
class MainChromeSafeArea extends StatelessWidget {
  const MainChromeSafeArea({
    super.key,
    required this.child,
    this.left = true,
    this.right = true,
  });

  final Widget child;
  final bool left;
  final bool right;

  @override
  Widget build(BuildContext context) {
    if (!PiliGlass.enabled) return child;
    final insets = MainChromeInsets.of(context);
    // Keep this wrapper even at zero insets so sidebar changes retain State.
    return Padding(
      padding: EdgeInsets.only(
        left: left ? insets.left : 0,
        right: right ? insets.right : 0,
      ),
      child: child,
    );
  }
}

abstract final class PiliGlassSupport {
  static Future<({bool supported, Object? error})>? _prepareFuture;
  static bool _warningOpen = false;
  static bool _unsupportedAccepted = false;

  static Future<({bool supported, Object? error})> _prepare() {
    return _prepareFuture ??= () async {
      Object? loadError;
      try {
        await LiquidGlassShaders.ensureLoaded(true);
      } catch (error) {
        loadError = error;
      }
      return (
        supported: ui.ImageFilter.isShaderFilterSupported && loadError == null,
        error: loadError,
      );
    }();
  }

  /// Warms the fragment programs before the first Liquid frame is built.
  /// The standard edition and Liquid's current-style branch never call into
  /// the package shader loader.
  static Future<void> preloadIfNeeded() async {
    if (!PiliGlass.enabled) return;
    await _prepare();
  }

  /// Checks support while the old style is still active. Returning false
  /// means the user chose to keep the current style.
  static Future<bool> confirmEnable(BuildContext context) async {
    if (!BuildConfig.liquidEdition) return false;
    final result = await _prepare();
    if (result.supported || _unsupportedAccepted) return true;
    if (!context.mounted) return false;
    return _showWarning(context, result.error);
  }

  static Future<void> ensureReadyAndWarn(BuildContext context) async {
    if (!PiliGlass.enabled || _warningOpen || _unsupportedAccepted) return;
    final result = await _prepare();
    if (result.supported || !context.mounted) return;
    final enabled = await _showWarning(context, result.error);
    if (!enabled) {
      await GStorage.setting.put(
        SettingBoxKey.appVisualStyle,
        AppVisualStyle.current.storageValue,
      );
      Get.updateMyAppTheme();
    }
  }

  static Future<bool> _showWarning(
    BuildContext context,
    Object? loadError,
  ) async {
    if (_warningOpen) return false;
    _warningOpen = true;
    bool? enabled;
    try {
      enabled = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: const Text('液态玻璃兼容性警告'),
          content: Text(
            loadError == null
                ? '当前渲染环境未报告 ShaderFilter 支持。继续启用可能出现黑色或不可见控件。'
                : '液态玻璃着色器加载失败。继续启用可能出现黑色或不可见控件。\n\n$loadError',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('切回当前风格'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('仍然启用'),
            ),
          ],
        ),
      );
    } finally {
      _warningOpen = false;
    }
    if (enabled == true) _unsupportedAccepted = true;
    return enabled == true;
  }
}
