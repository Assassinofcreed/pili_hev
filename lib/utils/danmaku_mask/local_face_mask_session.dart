import 'dart:async';
import 'dart:ui' as ui;

import 'package:PiliPlus/utils/danmaku_mask/local_video_frame.dart';
import 'package:PiliPlus/utils/danmaku_mask/local_mask_session.dart';
import 'package:PiliPlus/utils/danmaku_mask/local_mask_frame_monitor.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

typedef FaceFrameCapture = Future<LocalVideoFrame?> Function();
typedef FaceFrameDetect = Future<List<ui.Rect>> Function(LocalVideoFrame frame);

/// A bounded, single-flight local fallback. Frames stay in memory on device.
class LocalFaceMaskSession implements LocalMaskSession {
  LocalFaceMaskSession({
    required this.capture,
    FaceFrameDetect? detect,
    this.nowMs,
    this.cid,
    bool collectTimings = false,
  }) : detect = detect ?? _detect,
       _usesNativeDetector = detect == null {
    if (collectTimings) {
      _monitor = LocalMaskFrameMonitor(
        onReport: (fields) =>
            _report('render-window', {'mode': 'face-baseline', ...fields}),
      );
    }
  }
  LocalMaskFrameMonitor? _monitor;
  bool _active = false;
  @override
  void setActive(bool value, {bool preservePicture = false}) {
    _monitor?.active = value;
    if (_active == value) return;
    _active = value;
    if (!value) invalidate(preservePicture: preservePicture);
  }

  static const _channel = MethodChannel('piliplus/local_face_mask');
  final FaceFrameCapture capture;
  final FaceFrameDetect detect;
  final bool _usesNativeDetector;
  bool _prepared = false;
  final int Function()? nowMs;
  final int? cid;
  @override
  final ValueNotifier<ui.Image?> picture = ValueNotifier(null);
  final Stopwatch _clock = Stopwatch()..start();
  int _generation = 0;
  int _nextCaptureMs = 0;
  int _pictureAtMs = 0;
  bool _busy = false;
  bool _disposed = false;
  bool _unavailable = false;
  bool _reportedReady = false;
  bool _reportedError = false;
  bool _reportedMissingFrame = false;
  bool _reportedCapture = false;
  bool _reportedStale = false;
  int _nextDiagnosticMs = 0;
  int _nextSampleDiagnosticMs = 0;
  int get _now => nowMs?.call() ?? _clock.elapsedMilliseconds;

  void _report(String stage, [Map<String, Object?> fields = const {}]) {
    unawaited(
      _channel
          .invokeMethod<void>('status', {
            'stage': stage,
            'fields': {'cid': ?cid, ...fields},
          })
          .catchError((Object _) {}),
    );
  }

  static Future<List<ui.Rect>> _detect(LocalVideoFrame frame) async {
    final result = await _channel.invokeListMethod<dynamic>('detect', {
      'width': frame.width,
      'height': frame.height,
      'rgba': frame.rgba,
    });
    return [
      for (final box in result ?? const [])
        if (box is List &&
            box.length == 4 &&
            box.every((e) => e is num && e.isFinite))
          ui.Rect.fromLTRB(
            (box[0] as num).toDouble().clamp(0, 1),
            (box[1] as num).toDouble().clamp(0, 1),
            (box[2] as num).toDouble().clamp(0, 1),
            (box[3] as num).toDouble().clamp(0, 1),
          ),
    ];
  }

  @override
  Future<void> update() async {
    if (_disposed || _unavailable) return;
    if (picture.value != null && _now - _pictureAtMs > 800) {
      _replace(null);
    }
    if (_busy || _now < _nextCaptureMs) return;
    _busy = true;
    final generation = _generation;
    final started = _now;
    _nextCaptureMs = started + 250; // At most four frames per second.
    ui.Image? image;
    try {
      // Never read back video pixels when the detector cannot be constructed.
      if (!_prepared && _usesNativeDetector) {
        await _channel.invokeMethod<void>('prepare');
        _prepared = true;
        if (_disposed || generation != _generation) return;
      }
      if (started >= _nextDiagnosticMs && !_reportedReady) {
        _nextDiagnosticMs = started + 1000;
        _report('capture-start');
      }
      final frame = await capture();
      final captureMs = _now - started;
      if (_disposed || generation != _generation) return;
      if (frame == null) {
        _replace(null);
        _nextCaptureMs = _now + 1000;
        if (!_reportedMissingFrame) {
          _reportedMissingFrame = true;
          _report('capture-unavailable', {'error': 'No video frame'});
          debugPrint('[LocalFaceMask] video frame unavailable');
        }
        return;
      }
      if (!_reportedCapture) {
        _reportedCapture = true;
        _report('capture-ready', {
          'width': frame.width,
          'height': frame.height,
          'captureMs': captureMs,
        });
      }
      final faces = await detect(frame).timeout(const Duration(seconds: 2));
      if (_disposed || generation != _generation) return;
      // Do not paint an old face over a newer scene if inference fell behind.
      if (_now - started > 800) {
        if (!_reportedStale) {
          _reportedStale = true;
          _report('result-stale', {
            'error': 'Result older than 800 ms',
            'elapsedMs': _now - started,
            'faces': faces.length,
          });
        }
        _replace(null);
        return;
      }
      if (faces.any((face) => !face.isEmpty)) {
        image = await rasterize(faces, frame.width, frame.height);
      }
      if (_disposed || generation != _generation) return;
      _replace(image);
      image = null;
      _pictureAtMs = started;
      if (!_reportedReady) {
        _reportedReady = true;
        _report('mask-ready', {
          'width': frame.width,
          'height': frame.height,
          'faces': faces.length,
          'elapsedMs': _now - started,
        });
        debugPrint(
          '[LocalFaceMask] ready faces=${faces.length} '
          'frame=${frame.width}x${frame.height} '
          'elapsedMs=${_now - started}',
        );
      }
      if (_now >= _nextSampleDiagnosticMs) {
        _nextSampleDiagnosticMs = _now + 1000;
        _report('sample-ready', {
          'width': frame.width,
          'height': frame.height,
          'faces': faces.length,
          'captureMs': captureMs,
          'elapsedMs': _now - started,
        });
      }
    } catch (error) {
      if (_disposed || generation != _generation) return;
      _replace(null);
      _unavailable =
          error is MissingPluginException ||
          (error is PlatformException && error.code == 'detect_unavailable');
      _nextCaptureMs =
          _now + (error is LocalVideoFrameUnavailable ? 1000 : 2000);
      if (!_reportedError) {
        _reportedError = true;
        _report('pipeline-failed', {
          'error': error.toString().substring(
            0,
            error.toString().length.clamp(0, 400),
          ),
          'elapsedMs': _now - started,
        });
        debugPrint('[LocalFaceMask] error=${error.runtimeType}');
      }
    } finally {
      image?.dispose();
      final elapsed = _now - started;
      // Slower devices sample less often; no work queue accumulates.
      final next = started + (elapsed * 2).clamp(250, 2000);
      if (next > _nextCaptureMs) _nextCaptureMs = next;
      _busy = false;
    }
  }

  static Future<ui.Image> rasterize(
    List<ui.Rect> faces,
    int width,
    int height,
  ) async {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final paint = ui.Paint()..color = const ui.Color(0xFF000000);
    for (final face in faces.take(16)) {
      if (face.isEmpty || !face.isFinite) continue;
      // Extend the detected face to cover forehead and movement with a soft feathered oval.
      final rect = ui.Rect.fromLTRB(
        (face.left - face.width * .12) * width,
        (face.top - face.height * .26) * height,
        (face.right + face.width * .12) * width,
        (face.bottom + face.height * .10) * height,
      );
      final blurSigma = (rect.shortestSide * .12).clamp(2.0, 12.0);
      paint.maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, blurSigma);
      canvas.drawOval(rect, paint);
    }
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(width, height);
    } finally {
      picture.dispose();
    }
  }

  void _replace(ui.Image? next) {
    final previous = picture.value;
    picture.value = next;
    previous?.dispose();
  }

  /// Called on seek, pause, backgrounding, or when official masking takes over.
  @override
  void invalidate({bool preservePicture = false}) {
    if (_disposed) return;
    _generation++;
    _monitor?.active = false;
    _nextCaptureMs = 0;
    if (!preservePicture) _replace(null);
  }

  @override
  void dispose() {
    if (_disposed) return;
    invalidate();
    _disposed = true;
    _clock.stop();
    _monitor?.dispose();
    picture.dispose();
    unawaited(_channel.invokeMethod<void>('release').catchError((Object _) {}));
  }
}
