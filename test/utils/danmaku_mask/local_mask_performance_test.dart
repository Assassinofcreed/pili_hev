import 'package:PiliPlus/utils/danmaku_mask/local_mask_performance.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ignores two warmup results and requires two bad windows per step', () {
    final p = LocalMaskPerformance()
      ..addResult(0, 900)
      ..addResult(1, 900);
    var now = 10;
    void window(int elapsed) {
      for (var i = 0; i < 5; i++) {
        p.addResult(now, elapsed);
        now += 500;
      }
    }

    window(121);
    expect(p.fps, 6);
    window(121);
    expect(p.fps, 4);
    window(121);
    window(121);
    expect(p.fps, 2);
    window(121);
    window(121);
    expect(p.faceFallback, isTrue);
    window(10);
    expect(p.faceFallback, isTrue);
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
    expect(p.fps, 6);
  });
  test(
    'raster pressure alone reduces rate while warmup frames are ignored',
    () {
      final p = LocalMaskPerformance()
        ..addFrame(100, 100, 16.7)
        ..addResult(0, 0)
        ..addResult(1, 0);
      var now = 2;
      for (var window = 0; window < 2; window++) {
        for (var i = 0; i < 5; i++) {
          p
            ..addFrame(2, 20, 16.7)
            ..addResult(now, 30);
          now += 500;
        }
      }
      expect(p.fps, 4);
      expect(p.lastWindow['slowRatio'], 1);
    },
  );
  test('three stale or failed results cause sticky face fallback', () {
    final p = LocalMaskPerformance();
    expect(p.addFailure(), isFalse);
    expect(p.addFailure(), isFalse);
    expect(p.addFailure(), isTrue);
    p.resetStream();
    expect(p.faceFallback, isTrue);
    expect(p.fps, 4);
  });
  test('successful result breaks the failure streak', () {
    final p = LocalMaskPerformance()
      ..addFailure()
      ..addFailure()
      ..addResult(0, 50)
      ..addFailure();
    expect(p.faceFallback, isFalse);
  });
  test(
    'reset clears historical windows but does not increase a reduced rate',
    () {
      final p = LocalMaskPerformance()
        ..addResult(0, 0)
        ..addResult(1, 0);
      for (var i = 0; i < 10; i++) {
        p.addResult(2 + i * 500, 150);
      }
      expect(p.fps, 4);
      p.resetStream();
      expect(p.fps, 4);
    },
  );
}
