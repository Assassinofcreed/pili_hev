import 'dart:async';
import 'dart:ui' as ui;

import 'package:PiliPlus/utils/danmaku_mask/local_face_mask_session.dart';
import 'package:PiliPlus/utils/danmaku_mask/local_video_frame.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('piliplus/local_face_mask');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final frame = LocalVideoFrame(Uint8List(100 * 100 * 4), 100, 100);
  const face = ui.Rect.fromLTRB(.3, .3, .7, .7);

  setUp(() => messenger.setMockMethodCallHandler(channel, (_) async => null));
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  testWidgets('rasterizes face and forehead without masking the whole video', (
    tester,
  ) async {
    final image = (await tester.runAsync(
      () => LocalFaceMaskSession.rasterize([face], 100, 100),
    ))!;
    try {
      final bytes = (await tester.runAsync(image.toByteData))!;
      int alpha(int x, int y) => bytes.getUint8((y * 100 + x) * 4 + 3);
      expect(alpha(50, 50), 255);
      expect(alpha(50, 20), greaterThan(100)); // Expanded feathered forehead region.
      expect(alpha(5, 50), 0);
      expect(alpha(50, 95), 0);
    } finally {
      image.dispose();
    }
  });

  testWidgets('single flight and seek discard pending detections', (
    tester,
  ) async {
    final pending = Completer<List<ui.Rect>>.sync();
    var captures = 0;
    final session = LocalFaceMaskSession(
      capture: () async {
        captures++;
        return frame;
      },
      detect: (_) => pending.future,
    );
    try {
      await tester.runAsync(() async {
        final first = session.update();
        await Future<void>.delayed(Duration.zero);
        await session.update();
        expect(captures, 1);
        session.invalidate();
        pending.complete([face]);
        await first;
        expect(session.picture.value, isNull);
      });
    } finally {
      session.dispose();
    }
  });

  testWidgets('dispose during capture never starts native inference', (
    tester,
  ) async {
    final pending = Completer<LocalVideoFrame?>.sync();
    var detections = 0;
    final session = LocalFaceMaskSession(
      capture: () => pending.future,
      detect: (_) async {
        detections++;
        return [face];
      },
    );
    await tester.runAsync(() async {
      final request = session.update();
      session.dispose();
      pending.complete(frame);
      await request;
      expect(detections, 0);
    });
  });

  testWidgets('missing native plugin fails open and stops further capture', (
    tester,
  ) async {
    var captures = 0;
    final session = LocalFaceMaskSession(
      capture: () async {
        captures++;
        return frame;
      },
      detect: (_) async => throw MissingPluginException(),
    );
    try {
      await tester.runAsync(session.update);
      session.invalidate();
      await tester.runAsync(session.update);
      expect(captures, 1);
      expect(session.picture.value, isNull);
    } finally {
      session.dispose();
    }
  });

  testWidgets('face disappears immediately on a successful empty detection', (
    tester,
  ) async {
    var faces = [face];
    var now = 0;
    final session = LocalFaceMaskSession(
      capture: () async => frame,
      detect: (_) async => faces,
      nowMs: () => now,
    );
    try {
      await tester.runAsync(session.update);
      expect(session.picture.value, isNotNull);
      faces = [];
      now = 250;
      await tester.runAsync(session.update);
      expect(session.picture.value, isNull);
    } finally {
      session.dispose();
    }
  });

  testWidgets(
    'throttles capture and expires stale masks while inference is pending',
    (tester) async {
      var now = 0;
      var captures = 0;
      final pending = Completer<List<ui.Rect>>.sync();
      final session = LocalFaceMaskSession(
        capture: () async {
          captures++;
          return frame;
        },
        detect: (_) => captures == 1 ? Future.value([face]) : pending.future,
        nowMs: () => now,
      );
      try {
        await tester.runAsync(() async {
          await session.update();
          now = 249;
          await session.update();
          expect(captures, 1);
          now = 250;
          final request = session.update();
          await Future<void>.delayed(Duration.zero);
          now = 801;
          await session.update();
          expect(session.picture.value, isNull);
          expect(captures, 2);
          now = 1100;
          pending.complete([face]);
          await request;
          expect(session.picture.value, isNull);
        });
      } finally {
        session.dispose();
      }
    },
  );

  testWidgets('pause preserves the last mask but rejects in-flight results', (
    tester,
  ) async {
    var now = 0;
    var detections = 0;
    final pending = Completer<List<ui.Rect>>.sync();
    final session = LocalFaceMaskSession(
      capture: () async => frame,
      detect: (_) => ++detections == 1 ? Future.value([face]) : pending.future,
      nowMs: () => now,
    );
    try {
      await tester.runAsync(() async {
        await session.update();
        final mask = session.picture.value;
        now = 250;
        final request = session.update();
        await Future<void>.delayed(Duration.zero);
        session.invalidate(preservePicture: true);
        pending.complete([]);
        await request;
        expect(session.picture.value, same(mask));
        session.invalidate();
        expect(session.picture.value, isNull);
      });
    } finally {
      session.dispose();
    }
  });

  testWidgets('native channel uses RGBA frame and accepts only finite boxes', (
    tester,
  ) async {
    MethodCall? sent;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'detect') return null;
      sent = call;
      return [
        [.3, .3, .7, .7],
        [0, double.nan, 1, 1],
        ['invalid'],
      ];
    });
    final session = LocalFaceMaskSession(capture: () async => frame);
    try {
      await tester.runAsync(session.update);
      expect(sent?.method, 'detect');
      expect(sent?.arguments['width'], 100);
      expect(sent?.arguments['rgba'], frame.rgba);
      expect(session.picture.value, isNotNull);
    } finally {
      session.dispose();
    }
  });

  testWidgets('reports the precise capture error without starting inference', (
    tester,
  ) async {
    final events = <Map<dynamic, dynamic>>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'status') events.add(call.arguments as Map);
      return null;
    });
    var detections = 0;
    final session = LocalFaceMaskSession(
      cid: 42,
      capture: () async =>
          throw StateError('screenshot-raw code=-12 nodeType=0'),
      detect: (_) async {
        detections++;
        return [];
      },
    );
    try {
      await tester.runAsync(() async {
        await session.update();
        await Future<void>.delayed(Duration.zero);
      });
      expect(detections, 0);
      expect(events.map((event) => event['stage']), [
        'capture-start',
        'pipeline-failed',
      ]);
      final failure = events.last['fields'] as Map;
      expect(failure['cid'], 42);
      expect(failure['error'], contains('screenshot-raw code=-12 nodeType=0'));
      expect(session.picture.value, isNull);
    } finally {
      session.dispose();
    }
  });

  testWidgets('initialization failure stops before any video capture', (
    tester,
  ) async {
    var captures = 0;
    var prepares = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'prepare') {
        prepares++;
        throw PlatformException(
          code: 'detect_unavailable',
          message: 'model init failed',
        );
      }
      return null;
    });
    final session = LocalFaceMaskSession(
      capture: () async {
        captures++;
        return frame;
      },
    );
    try {
      await tester.runAsync(session.update);
      session.invalidate();
      await tester.runAsync(session.update);
      expect(prepares, 1);
      expect(captures, 0);
      expect(session.picture.value, isNull);
    } finally {
      session.dispose();
    }
  });
}
