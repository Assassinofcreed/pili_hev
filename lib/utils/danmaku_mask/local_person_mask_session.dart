import 'dart:async';
import 'dart:ui' as ui;

import 'package:PiliPlus/utils/danmaku_mask/local_face_mask_session.dart';
import 'package:PiliPlus/utils/danmaku_mask/local_mask_performance.dart';
import 'package:PiliPlus/utils/danmaku_mask/local_mask_session.dart';
import 'package:PiliPlus/utils/danmaku_mask/local_mask_frame_monitor.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

typedef NativeMaskInfer = Future<Map<dynamic, dynamic>?> Function(
  int handle,
  int requestId,
  String mode,
);

/// Native Bitmap -> inference -> small mask. Video pixels never cross Dart.
class LocalPersonMaskSession implements LocalMaskSession {
  LocalPersonMaskSession({
    required this.playerHandle,
    this.cid,
    this.onFallback,
    this.nowMs,
    NativeMaskInfer? infer,
    this.collectTimings = true,
  }) : infer = infer ?? _infer {
    if (collectTimings) {
      _monitor = LocalMaskFrameMonitor(
        onReport: (fields) => _report('render-window', fields),
        onFrame: performance.addFrame,
      );
    }
  }

  static const _channel = MethodChannel('piliplus/local_face_mask');
  final int? Function() playerHandle;
  final int? cid;
  final VoidCallback? onFallback;
  final int Function()? nowMs;
  final NativeMaskInfer infer;
  final bool collectTimings;
  LocalMaskFrameMonitor? _monitor;
  final performance = LocalMaskPerformance();
  @override
  final ValueNotifier<ui.Image?> picture = ValueNotifier(null);
  final Stopwatch _clock = Stopwatch()..start();
  int _generation = 0,
      _request = 0,
      _nextMs = 0,
      _pictureAt = 0,
      _nextReport = 0;
  bool _busy = false, _disposed = false, _active = false, _notified = false;
  int get _now => nowMs?.call() ?? _clock.elapsedMilliseconds;
  String get mode => performance.faceFallback ? 'face' : 'person';

  static Future<Map<dynamic, dynamic>?> _infer(
    int handle,
    int requestId,
    String mode,
  ) => _channel.invokeMapMethod<dynamic, dynamic>('infer', {
    'handle': handle.toString(),
    'requestId': requestId,
    'mode': mode,
  });

  void _report(String stage, Map<String, Object?> fields) {
    unawaited(
      _channel
          .invokeMethod<void>('status', {
            'stage': stage,
            'fields': {'cid': ?cid, 'mode': mode, ...fields},
          })
          .catchError((Object _) {}),
    );
  }

  @override
  void setActive(bool value, {bool preservePicture = false}) {
    if (_active == value) return;
    _active = value;
    _monitor?.active = value;
    if (!value) invalidate(preservePicture: preservePicture);
  }

  void _changedPerformance() {
    _report('performance-change', {
      ...performance.lastWindow,
      'fps': performance.fps,
    });
    if (!performance.faceFallback || _notified) return;
    _notified = true;
    _replace(null);
    unawaited(_channel.invokeMethod<void>('reset').catchError((Object _) {}));
    onFallback?.call();
  }

  @override
  Future<void> update() async {
    if (_disposed) return;
    if (picture.value != null &&
        _now - _pictureAt > (mode == 'person' ? 500 : 800)) {
      _replace(null);
    }
    if (_busy || _now < _nextMs) return;
    final handle = playerHandle();
    if (handle == null) return;
    _busy = true;
    final generation = _generation;
    final request = ++_request;
    final requestedMode = mode;
    final started = _now;
    _nextMs = started + performance.intervalMs;
    ui.Image? image;
    try {
      final result = await infer(
        handle,
        request,
        requestedMode,
      ).timeout(const Duration(milliseconds: 250));
      if (_disposed || generation != _generation) return;
      if (_now - started > 250) {
        throw TimeoutException('Mask result older than 250 ms');
      }
      if (result == null ||
          result['requestId'] != request ||
          result['stale'] == true ||
          result['mode'] != requestedMode) {
        throw const FormatException('Stale or mismatched native mask result');
      }
      final width = result['width'], height = result['height'];
      if (width is! int ||
          height is! int ||
          width < 1 ||
          width > 640 ||
          height < 1 ||
          height > 640) {
        throw const FormatException('Invalid source dimensions');
      }
      final displayStarted = _now;
      if (requestedMode == 'person') {
        final w = result['maskWidth'],
            h = result['maskHeight'],
            rgba = result['rgba'];
        if (w is! int ||
            h is! int ||
            w < 1 ||
            w > 1024 ||
            h < 1 ||
            h > 1024 ||
            rgba is! Uint8List ||
            rgba.length != w * h * 4) {
          throw const FormatException('Invalid raw person mask');
        }
        var foreground = false;
        for (var i = 3; i < rgba.length; i += 4) {
          if (rgba[i] != 0) {
            foreground = true;
            break;
          }
        }
        if (foreground) {
          final ready = Completer<ui.Image>();
          ui.decodeImageFromPixels(
            rgba,
            w,
            h,
            ui.PixelFormat.rgba8888,
            ready.complete,
          );
          image = await ready.future;
        }
      } else {
        final boxes = <ui.Rect>[];
        for (final box in result['boxes'] as List? ?? const []) {
          if (box is List &&
              box.length == 4 &&
              box.every((v) => v is num && v.isFinite)) {
            boxes.add(
              ui.Rect.fromLTRB(
                (box[0] as num).toDouble().clamp(0, 1),
                (box[1] as num).toDouble().clamp(0, 1),
                (box[2] as num).toDouble().clamp(0, 1),
                (box[3] as num).toDouble().clamp(0, 1),
              ),
            );
          }
        }
        if (boxes.isNotEmpty) {
          image = await LocalFaceMaskSession.rasterize(boxes, width, height);
        }
      }
      if (_disposed || generation != _generation) return;
      if (_now - started > 250) {
        throw TimeoutException('Mask upload older than 250 ms');
      }
      final previousWindow = performance.lastWindow;
      final changed = performance.addResult(_now, _now - started);
      if (!identical(previousWindow, performance.lastWindow)) {
        _report('performance-window', performance.lastWindow);
      }
      if (changed) _changedPerformance();
      if (mode != requestedMode) return;
      _replace(image);
      image = null;
      _pictureAt = started;
      if (_now >= _nextReport) {
        _report('mask-ready', {
          'width': width,
          'height': height,
          'maskWidth': result['maskWidth'],
          'maskHeight': result['maskHeight'],
          'captureMs': result['captureMs'],
          'inferenceMs': result['inferenceMs'],
          'encodeMs': result['encodeMs'],
          'displayMs': _now - displayStarted,
          'elapsedMs': _now - started,
          'surfaceGeneration': result['surfaceGeneration'],
          'fps': performance.fps,
        });
        _nextReport = _now + 1000;
      }
    } catch (error) {
      if (_disposed || generation != _generation) return;
      if (error is PlatformException && error.code == 'busy') {
        _nextMs = _now + performance.intervalMs;
      } else {
        _replace(null);
        if (error is TimeoutException ||
            error is FormatException ||
            error is PlatformException &&
                (error.code == 'model_unavailable' ||
                    error.code == 'infer_failed')) {
          if (performance.addFailure()) _changedPerformance();
        }
        _report('pipeline-failed', {
          'error': error.toString().substring(
            0,
            error.toString().length.clamp(0, 400),
          ),
          'elapsedMs': _now - started,
        });
        _nextMs = _now + performance.intervalMs;
      }
    } finally {
      image?.dispose();
      _nextMs = _nextMs < started + performance.intervalMs
          ? started + performance.intervalMs
          : _nextMs;
      if (mode == 'face') {
        final adaptive = started + ((_now - started) * 2).clamp(250, 2000);
        if (adaptive > _nextMs) _nextMs = adaptive;
      }
      _busy = false;
    }
  }

  void _replace(ui.Image? next) {
    final old = picture.value;
    picture.value = next;
    old?.dispose();
  }

  @override
  void invalidate({bool preservePicture = false}) {
    if (_disposed) return;
    _generation++;
    _active = false;
    _monitor?.active = false;
    _nextMs = 0;
    performance.resetStream();
    if (!preservePicture) _replace(null);
    unawaited(_channel.invokeMethod<void>('reset').catchError((Object _) {}));
  }

  @override
  void dispose() {
    if (_disposed) return;
    invalidate();
    _disposed = true;
    _active = false;
    _clock.stop();
    _monitor?.dispose();
    picture.dispose();
    unawaited(_channel.invokeMethod<void>('release').catchError((Object _) {}));
  }
}
