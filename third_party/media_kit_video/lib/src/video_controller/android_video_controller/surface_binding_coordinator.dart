import 'dart:async';

typedef AndroidSurfaceAction = FutureOr<void> Function();
typedef AndroidSurfaceFactory = FutureOr<int?> Function();
typedef AndroidSurfaceBindAction = FutureOr<void> Function(int wid);

final class AndroidSurfaceBindingResult {
  const AndroidSurfaceBindingResult._({
    required this.applied,
    required this.wid,
  });

  const AndroidSurfaceBindingResult.stale() : this._(applied: false, wid: null);

  const AndroidSurfaceBindingResult.applied(int wid)
    : this._(applied: true, wid: wid);

  final bool applied;
  final int? wid;
}

/// Serializes the SurfaceProducer replacement contract without owning mpv or
/// Android objects. Each asynchronous update is guarded by a monotonically
/// increasing generation so a disposed controller or superseded callback can
/// never rebind an old Surface.
final class AndroidSurfaceBindingCoordinator {
  int _generation = 0;
  int? _width;
  int? _height;
  bool _disposed = false;

  int get generation => _generation;
  bool get disposed => _disposed;

  bool needsSize(int width, int height) => _width != width || _height != height;

  /// `vo=null` briefly exposes mpv's RGBA fallback output while the Android
  /// Surface is being replaced. That output describes the temporary render
  /// target rather than a new decoded-video size. Feeding it back into
  /// SurfaceProducer would replace the Surface again and create an endless
  /// RGBA/hardware-decoder resize loop.
  bool shouldIgnoreTransitionalSize({
    required int width,
    required int height,
    required String? pixelFormat,
    required bool needsInitialBind,
  }) {
    return !needsInitialBind &&
        _width != null &&
        _height != null &&
        needsSize(width, height) &&
        pixelFormat == 'rgba';
  }

  int beginUpdate() {
    if (_disposed) {
      throw StateError('Android surface binding is disposed.');
    }
    return ++_generation;
  }

  void invalidate() {
    if (!_disposed) {
      _generation++;
    }
  }

  bool isCurrent(int generation) => !_disposed && generation == _generation;

  Future<AndroidSurfaceBindingResult> apply({
    required int generation,
    required int width,
    required int height,
    required AndroidSurfaceAction stopOutput,
    required AndroidSurfaceFactory acquireSurface,
    required AndroidSurfaceBindAction bindOutput,
  }) async {
    if (!isCurrent(generation)) {
      return const AndroidSurfaceBindingResult.stale();
    }

    await stopOutput();
    if (!isCurrent(generation)) {
      return const AndroidSurfaceBindingResult.stale();
    }

    final wid = await acquireSurface();
    if (!isCurrent(generation)) {
      return const AndroidSurfaceBindingResult.stale();
    }
    if (wid == null || wid == 0) {
      throw StateError('SurfaceProducer returned an invalid JNI reference.');
    }

    await bindOutput(wid);
    if (!isCurrent(generation)) {
      return const AndroidSurfaceBindingResult.stale();
    }

    _width = width;
    _height = height;
    return AndroidSurfaceBindingResult.applied(wid);
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _generation++;
  }
}
