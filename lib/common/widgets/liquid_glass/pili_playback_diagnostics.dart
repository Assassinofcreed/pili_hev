import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

/// Application-side playback profiling controls.
///
/// Normal builds compile with [enabled] and [runtimeControls] false. Diagnostic
/// builds compare only the original texture path with unchanged-frame reuse;
/// neither mode changes the glass material.
abstract final class PiliPlaybackDiagnostics {
  static const bool enabled = bool.fromEnvironment('pili.playbackPerf');
  static const bool runtimeControls =
      enabled && bool.fromEnvironment('pili.playbackPerf.runtimeControls');
  static const String variant = String.fromEnvironment(
    'pili.playbackPerf.variant',
    defaultValue: 'normal',
  );
  static const String originalTextureMode = 'original-texture';
  static const String textureFrameReuseMode = 'texture-frame-reuse';
  static const String _initialMode = String.fromEnvironment(
    'pili.playbackPerf.initialVideoMode',
    defaultValue: textureFrameReuseMode,
  );
  static const bool fullscreenTextureOverlay = bool.fromEnvironment(
    'pili.playbackPerf.fullscreenTextureOverlay',
    defaultValue: true,
  );
  static const bool surfaceBackendComparison = bool.fromEnvironment(
    'pili.fullscreenSurfaceBackendDiag',
  );
  static const String androidVideoOutputBackend = String.fromEnvironment(
    'pili.androidVideoOutputBackend',
    defaultValue: 'surface-texture',
  );
  static const bool rendererComparison = bool.fromEnvironment(
    'pili.rendererDiag',
  );
  static const String requestedRendererBackend = String.fromEnvironment(
    'pili.rendererDiag.backend',
    defaultValue: '',
  );
  static const bool fullscreenScaleComparison = bool.fromEnvironment(
    'pili.fullscreenScaleDiag',
  );
  static const String fullscreenScaleMode = String.fromEnvironment(
    'pili.fullscreenScaleMode',
    defaultValue: 'layout-scale',
  );
  static const bool fullscreenDrawComparison = bool.fromEnvironment(
    'pili.fullscreenDrawDiag',
  );
  static const String fullscreenDrawMode = String.fromEnvironment(
    'pili.fullscreenDrawMode',
    defaultValue: 'filtered-overlay-only',
  );
  static const List<String> modes = <String>[
    originalTextureMode,
    textureFrameReuseMode,
  ];

  static final ValueNotifier<String> mode = ValueNotifier<String>(
    _initialMode == originalTextureMode
        ? originalTextureMode
        : textureFrameReuseMode,
  );

  static bool get reuseVideoTexture => mode.value == textureFrameReuseMode;

  /// Explicit diagnostics keep ownership of the video drawing strategy so
  /// their historical baselines remain reproducible after the production fix.
  static bool get overridesVideoDrawStrategy =>
      enabled ||
      surfaceBackendComparison ||
      rendererComparison ||
      fullscreenScaleComparison ||
      fullscreenDrawComparison;

  static bool get disableSeamlessEntry =>
      surfaceBackendComparison ||
      rendererComparison ||
      fullscreenScaleComparison ||
      fullscreenDrawComparison;

  static bool get useFilteredFullscreenScale =>
      (fullscreenScaleComparison && fullscreenScaleMode == 'filtered-scale') ||
      fullscreenDrawComparison;

  static bool get useFilteredAllStates =>
      fullscreenDrawComparison && fullscreenDrawMode == 'filtered-all-states';

  static void logRendererStartup() {
    if (!rendererComparison) return;
    debugPrint(
      '[PILI_RENDERER_DIAG] requested=$requestedRendererBackend '
      'profile=$kProfileMode videoBackend=$androidVideoOutputBackend '
      'shaderFilterSupported=${ui.ImageFilter.isShaderFilterSupported}',
    );
  }

  static void logFullscreen(String event, [String details = '']) {
    if (!enabled) return;
    debugPrint(
      '[PILI_FULLSCREEN_DIAG] variant=$variant event=$event '
      'reuse=$reuseVideoTexture overlay=$fullscreenTextureOverlay'
      ' backend=$androidVideoOutputBackend'
      '${details.isEmpty ? '' : ' $details'}',
    );
  }

  static void nextMode() {
    if (!runtimeControls) return;
    mode.value = mode.value == originalTextureMode
        ? textureFrameReuseMode
        : originalTextureMode;
  }
}
