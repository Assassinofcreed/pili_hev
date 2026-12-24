import 'dart:math' show min, sqrt;
import 'dart:ui' as ui;

import 'package:flutter_svg/flutter_svg.dart';

abstract final class WebMaskImage {
  static const _maxPixels = 1000000;
  static const _maxDimension = 4096;

  static Future<ui.Image> decode(String svg) async {
    PictureInfo? source;
    ui.Picture? raster;
    try {
      source = await vg.loadPicture(SvgStringLoader(svg), null);
      final width = source.size.width;
      final height = source.size.height;
      if (!width.isFinite || !height.isFinite || width <= 0 || height <= 0) {
        throw const FormatException('Invalid webmask image dimensions');
      }
      final scale = min(
        1.0,
        min(
          sqrt(_maxPixels / (width * height)),
          min(_maxDimension / width, _maxDimension / height),
        ),
      );
      final rasterWidth = (width * scale).round().clamp(1, _maxDimension);
      final rasterHeight = (height * scale).round().clamp(1, _maxDimension);
      final recorder = ui.PictureRecorder();
      final bounds = ui.Rect.fromLTWH(
        0,
        0,
        rasterWidth.toDouble(),
        rasterHeight.toDouble(),
      );
      // Official webmask alpha describes where danmaku remains visible.
      // Convert it to person occlusion alpha so a decal shader also preserves
      // danmaku outside the fitted video, including letterboxing.
      // toImage sets the output bounds; scaling the drawing prevents cropping
      // SVGs whose original dimensions exceed the raster budget.
      ui.Canvas(recorder, bounds)
        ..drawRect(bounds, ui.Paint()..color = const ui.Color(0xFF000000))
        ..saveLayer(bounds, ui.Paint()..blendMode = ui.BlendMode.dstOut)
        ..scale(rasterWidth / width, rasterHeight / height)
        ..drawPicture(source.picture)
        ..restore();
      raster = recorder.endRecording();
      return await raster.toImage(rasterWidth, rasterHeight);
    } finally {
      raster?.dispose();
      source?.picture.dispose();
    }
  }
}
