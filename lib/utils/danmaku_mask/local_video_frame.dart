import 'package:flutter/services.dart';

class LocalVideoFrameUnavailable implements Exception {
  const LocalVideoFrameUnavailable(this.reason);
  final String reason;

  @override
  String toString() => 'LocalVideoFrameUnavailable: $reason';
}

class LocalVideoFrame {
  const LocalVideoFrame(this.rgba, this.width, this.height);
  final Uint8List rgba;
  final int width;
  final int height;

  static const _channel = MethodChannel('com.alexmercerind/media_kit_video');

  /// Android copies a downscaled video Surface on its worker thread. No mpv
  /// screenshot command, full-size Dart pixel buffer, or per-frame isolate.
  static Future<LocalVideoFrame?> capture(int playerHandle) async {
    final Map<dynamic, dynamic>? result;
    try {
      result = await _channel.invokeMapMethod<dynamic, dynamic>(
        'VideoOutputManager.CaptureFrame',
        {'handle': playerHandle.toString()},
      );
    } on PlatformException catch (error) {
      throw LocalVideoFrameUnavailable('${error.code}: ${error.message}');
    }
    final width = result?['width'];
    final height = result?['height'];
    final rgba = result?['rgba'];
    if (width is! int ||
        height is! int ||
        width < 1 ||
        width > 640 ||
        height < 1 ||
        height > 640 ||
        rgba is! Uint8List ||
        rgba.length != width * height * 4) {
      throw const LocalVideoFrameUnavailable('Invalid copied RGBA video frame');
    }
    return LocalVideoFrame(rgba, width, height);
  }
}
