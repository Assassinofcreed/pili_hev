import 'dart:io';

import 'package:PiliPlus/build_config.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/pili_playback_diagnostics.dart';
import 'package:flutter/material.dart';
import 'package:media_kit_video/media_kit_video.dart';

/// Reuses unchanged Android video frames while preserving new-frame delivery.
class PiliVideoTexture extends StatelessWidget {
  const PiliVideoTexture({
    super.key,
    required this.controller,
    required this.fill,
    this.aspectRatio,
  });

  final VideoController controller;
  final Color fill;
  final double? aspectRatio;

  Widget _video({bool freeze = false}) => SimpleVideo(
    controller: controller,
    fill: fill,
    aspectRatio: aspectRatio,
    freeze: freeze,
  );

  @override
  Widget build(BuildContext context) {
    if (!BuildConfig.liquidEdition || !Platform.isAndroid) {
      return _video();
    }
    if (!PiliPlaybackDiagnostics.enabled) {
      return _video(freeze: true);
    }
    if (!PiliPlaybackDiagnostics.runtimeControls) {
      return _video(freeze: PiliPlaybackDiagnostics.reuseVideoTexture);
    }
    return ValueListenableBuilder<String>(
      valueListenable: PiliPlaybackDiagnostics.mode,
      builder: (context, _, _) => _video(
        // Flutter 3.47.2 SurfaceTexture::Paint still processes dirty frames.
        // Requires the native plugin to preserve Flutter's markDirty callback.
        freeze: PiliPlaybackDiagnostics.reuseVideoTexture,
      ),
    );
  }
}
