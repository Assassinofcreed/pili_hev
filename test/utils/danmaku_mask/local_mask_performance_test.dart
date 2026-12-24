import 'package:PiliPlus/utils/danmaku_mask/local_mask_performance.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ignores two warmup results and steps down through four tiers to face fallback', () {
    final p = LocalMaskPerformance()
      ..addResult(0, 900)
      ..addResult(1, 900);
    expect(p.fps, 20);
    expect(p.maxDimension, 384);

    var now = 10;
    void window(int elapsed) {
      for (var i = 0; i < 5; i++) {
        p.addResult(now, elapsed);
        now += 500;
      }
    }

    // 3 bad windows step 20fps/384 -> 15fps/320
    window(210);
    window(210);
    expect(p.fps, 20);
    window(210);
    expect(p.fps, 15);
    expect(p.maxDimension, 320);

    // -> 10fps/256
    window(210);
    window(210);
    window(210);
    expect(p.fps, 10);
    expect(p.maxDimension, 256);

    // -> 6fps/224
    window(210);
    window(210);
    window(210);
    expect(p.fps, 6);
    expect(p.maxDimension, 224);

    // -> face fallback (sticky)
    window(210);
    window(210);
    window(210);
    expect(p.faceFallback, isTrue);
    expect(p.fps, 4);
    expect(p.maxDimension, 640);
    window(10);
    expect(p.faceFallback, isTrue);
  });

  test('recovers to higher tier after four consecutive healthy windows', () {
    final p = LocalMaskPerformance()
      ..addResult(0, 0)
      ..addResult(1, 0);
    var now = 10;
    void window(int elapsed) {
      for (var i = 0; i < 5; i++) {
        p.addResult(now, elapsed);
        now += 500;
      }
    }

    // Step down from 20fps -> 15fps
    window(120);
    window(120);
    window(120);
    expect(p.fps, 15);

    // 3 healthy windows not yet enough
    for (var i = 0; i < 3; i++) {
      window(20);
    }
    expect(p.fps, 15);

    // 4th healthy window steps back up to 20fps
    window(20);
    expect(p.fps, 20);
    expect(p.maxDimension, 384);
  });

  test('healthy windows break the pressure streak', () {
    final p = LocalMaskPerformance()
      ..addResult(0, 0)
      ..addResult(1, 0);
    var now = 2;
    for (final ms in [130, 20, 130, 20]) {
      for (var i = 0; i < 5; i++) {
        p.addResult(now, ms);
        now += 500;
      }
    }
    expect(p.fps, 20);
  });

  test('UI-only jank does not downgrade while severe raster pressure does', () {
    final p = LocalMaskPerformance()
      ..addFrame(100, 100, 16.7)
      ..addResult(0, 0)
      ..addResult(1, 0);
    var now = 2;
    // UI slow only, raster fast -> should NOT downgrade
    for (var window = 0; window < 2; window++) {
      for (var i = 0; i < 5; i++) {
        p
          ..addFrame(40, 5, 16.7)
          ..addResult(now, 25);
        now += 500;
      }
    }
    expect(p.fps, 20);

    // Severe sustained raster pressure -> downgrades after 3 windows
    for (var window = 0; window < 3; window++) {
      for (var i = 0; i < 5; i++) {
        p
          ..addFrame(2, 28, 16.7)
          ..addResult(now, 25);
        now += 500;
      }
    }
    expect(p.fps, 15);
  });

  test('five consecutive failures cause sticky face fallback', () {
    final p = LocalMaskPerformance();
    for (var i = 0; i < 4; i++) {
      expect(p.addFailure(), isFalse);
    }
    expect(p.addFailure(), isTrue);
    p.resetStream();
    expect(p.faceFallback, isTrue);
    expect(p.fps, 4);
  });

  test('successful result breaks the failure streak', () {
    final p = LocalMaskPerformance()
      ..addFailure()
      ..addFailure()
      ..addFailure()
      ..addFailure()
      ..addResult(0, 30)
      ..addFailure();
    expect(p.faceFallback, isFalse);
  });
}
