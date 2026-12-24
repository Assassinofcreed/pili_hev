import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:PiliPlus/utils/danmaku_mask/local_mask_performance.dart';

/// Identical frame collection for the legacy baseline and the person engine.
class LocalMaskFrameMonitor {
  LocalMaskFrameMonitor({required this.onReport, this.onFrame}) {
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }
  final void Function(Map<String, Object>) onReport;
  final void Function(double uiMs, double rasterMs, double budgetMs)? onFrame;
  final Stopwatch _clock = Stopwatch()..start();
  final List<double> _ui = [], _raster = [];
  int _started = 0, _slowUi = 0, _slowRaster = 0;
  bool _active = false;
  set active(bool value) {
    if (value == _active) return;
    _active = value;
    _clear();
  }

  void _clear() {
    _ui.clear();
    _raster.clear();
    _slowUi = _slowRaster = 0;
    _started = _clock.elapsedMilliseconds;
  }

  void _onTimings(List<ui.FrameTiming> timings) {
    if (!_active) return;
    final views = SchedulerBinding.instance.platformDispatcher.views;
    final hz = views.isEmpty ? 60.0 : views.first.display.refreshRate;
    final budget = 1000 / (hz > 0 ? hz : 60);
    for (final timing in timings) {
      final uiMs = timing.buildDuration.inMicroseconds / 1000;
      final rasterMs = timing.rasterDuration.inMicroseconds / 1000;
      onFrame?.call(uiMs, rasterMs, budget);
      if (_ui.length >= 1000) continue;
      _ui.add(uiMs);
      _raster.add(rasterMs);
      if (uiMs > budget) _slowUi++;
      if (rasterMs > budget) _slowRaster++;
    }
    if (_clock.elapsedMilliseconds - _started >= 2000 && _ui.isNotEmpty) {
      onReport({
        'uiP95Ms': LocalMaskPerformance.percentile(_ui, .95),
        'rasterP95Ms': LocalMaskPerformance.percentile(_raster, .95),
        'slowRatio':
            (_slowUi > _slowRaster ? _slowUi : _slowRaster) / _ui.length,
        'frameCount': _ui.length,
      });
      _clear();
    }
  }

  void dispose() {
    _active = false;
    _clock.stop();
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
  }
}
