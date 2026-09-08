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
  static const List<String> modes = <String>[
    originalTextureMode,
    textureFrameReuseMode,
  ];

  static final ValueNotifier<String> mode = ValueNotifier<String>(
    _initialMode == originalTextureMode
        ? originalTextureMode
        : textureFrameReuseMode,
  );

  static bool get reuseVideoTexture =>
      !runtimeControls || mode.value == textureFrameReuseMode;

  static void nextMode() {
    if (!runtimeControls) return;
    mode.value = mode.value == originalTextureMode
        ? textureFrameReuseMode
        : originalTextureMode;
  }
}
