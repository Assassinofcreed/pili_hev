/// Hysteresis for the person engine. Downgrades last for this video session.
class LocalMaskPerformance {
  static const _rates = [6, 4, 2];
  int _level = 0;
  int _warmup = 2;
  int _badWindows = 0;
  int _stale = 0;
  int? _windowStart;
  bool faceFallback = false;
  final List<int> _processing = [];
  final List<double> _ui = [];
  final List<double> _raster = [];
  int _slowUi = 0, _slowRaster = 0;
  Map<String, Object> lastWindow = const {};

  int get fps => faceFallback ? 4 : _rates[_level];
  int get intervalMs => (1000 / fps).ceil();

  void addFrame(double uiMs, double rasterMs, double budgetMs) {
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
    final slow = _ui.isEmpty
        ? 0.0
        : (_slowUi > _slowRaster ? _slowUi : _slowRaster) / _ui.length;
    lastWindow = {
      'elapsedMs': p95,
      'uiP95Ms': percentile(_ui, .95),
      'rasterP95Ms': percentile(_raster, .95),
      'slowRatio': slow,
      'frameCount': _ui.length,
      'fps': fps,
    };
    _badWindows = p95 > 120 || slow > .10 ? _badWindows + 1 : 0;
    _clearWindow();
    if (_badWindows < 2) return false;
    _badWindows = 0;
    if (_level < _rates.length - 1) {
      _level++;
    } else {
      faceFallback = true;
    }
    return true;
  }

  bool addFailure() {
    if (faceFallback || ++_stale < 3) return false;
    faceFallback = true;
    return true;
  }

  void resetStream() {
    _warmup = 2;
    _stale = 0;
    _badWindows = 0;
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
