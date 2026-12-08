/// Adaptive hysteresis for the local person matting engine.
/// Supports stepping down under sustained latency/raster pressure and
/// stepping back up once performance recovers.
class LocalMaskPerformance {
  static const _rates = [20, 15, 10, 6];
  static const _maxDimensions = [384, 320, 256, 224];

  int _level = 0;
  int _warmup = 2;
  int _badWindows = 0;
  int _goodWindows = 0;
  int _stale = 0;
  int? _windowStart;
  double _budgetMs = 16.7;
  bool faceFallback = false;
  final List<int> _processing = [];
  final List<double> _ui = [];
  final List<double> _raster = [];
  int _slowUi = 0, _slowRaster = 0;
  Map<String, Object> lastWindow = const {};

  int get level => _level;
  int get fps => faceFallback ? 4 : _rates[_level];
  int get maxDimension => faceFallback ? 640 : _maxDimensions[_level];
  int get intervalMs => (1000 / fps).ceil();

  void addFrame(double uiMs, double rasterMs, double budgetMs) {
    if (budgetMs > 0) _budgetMs = budgetMs;
    if (_warmup > 0 || faceFallback || _ui.length >= 1000) return;
    _ui.add(uiMs);
    _raster.add(rasterMs);
    if (uiMs > budgetMs) _slowUi++;
    if (rasterMs > budgetMs) _slowRaster++;
  }

  bool addResult(int nowMs, int processingMs) {
    if (faceFallback) return false;
    _stale = 0;
    if (_warmup > 0) {
      _warmup--;
      return false;
    }
    _windowStart ??= nowMs;
    _processing.add(processingMs);
    if (nowMs - _windowStart! < 2000 || _processing.length < 4) return false;

    final p95 = percentile(_processing.map((v) => v.toDouble()).toList(), .95);
    final uiP95 = percentile(_ui, .95);
    final rasterP95 = percentile(_raster, .95);
    final slowRaster = _raster.isEmpty ? 0.0 : _slowRaster / _raster.length;
    final slowRatio = _ui.isEmpty
        ? 0.0
        : (_slowUi > _slowRaster ? _slowUi : _slowRaster) / _ui.length;

    lastWindow = {
      'elapsedMs': p95,
      'uiP95Ms': uiP95,
      'rasterP95Ms': rasterP95,
      'slowRatio': slowRatio,
      'frameCount': _ui.length,
      'fps': fps,
      'maxDimension': maxDimension,
    };

    final latencyBudgetMs = (intervalMs * 1.4).round().clamp(85, 200);
    final rasterOverloaded =
        slowRaster > 0.25 && rasterP95 > _budgetMs * 1.35;

    _clearWindow();

    if (p95 > latencyBudgetMs || rasterOverloaded) {
      _goodWindows = 0;
      _badWindows++;
      if (_badWindows < 3) return false;
      _badWindows = 0;
      if (_level < _rates.length - 1) {
        _level++;
      } else {
        faceFallback = true;
      }
      return true;
    }

    _badWindows = 0;
    if (_level > 0) {
      final nextInterval = (1000 / _rates[_level - 1]).ceil();
      final upgradeTargetMs = (nextInterval * 0.70).round().clamp(35, 110);
      if (p95 <= upgradeTargetMs && slowRaster <= 0.08) {
        _goodWindows++;
        if (_goodWindows >= 4) {
          _goodWindows = 0;
          _level--;
          return true;
        }
      } else {
        _goodWindows = 0;
      }
    }
    return false;
  }

  bool addFailure() {
    if (faceFallback || ++_stale < 5) return false;
    faceFallback = true;
    return true;
  }

  void resetStream() {
    _warmup = 2;
    _stale = 0;
    _badWindows = 0;
    _goodWindows = 0;
    _clearWindow();
  }

  void _clearWindow() {
    _windowStart = null;
    _processing.clear();
    _ui.clear();
    _raster.clear();
    _slowUi = _slowRaster = 0;
  }

  static double percentile(List<double> samples, double fraction) {
    if (samples.isEmpty) return 0;
    final sorted = [...samples]..sort();
    return sorted[(sorted.length * fraction).ceil().clamp(1, sorted.length) -
        1];
  }
}
