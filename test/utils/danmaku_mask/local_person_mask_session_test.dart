import 'dart:async';
import 'dart:ui' as ui;

import 'package:PiliPlus/utils/danmaku_mask/local_person_mask_session.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Map<dynamic, dynamic> mask(
  int id,
  String mode, {
  bool empty = false,
  bool emptyFlag = false,
}) => {
  'requestId': id,
  'mode': mode,
  'width': 384,
  'height': 216,
  if (mode == 'person') ...{
    'maskWidth': 3,
    'maskHeight': 1,
    if (emptyFlag) 'empty': true,
    'rgba': emptyFlag
        ? Uint8List(0)
        : Uint8List.fromList([
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            empty ? 0 : 128,
            0,
            0,
            0,
            empty ? 0 : 255,
          ]),
  } else
    'boxes': [
      [.3, .2, .7, .6],
    ],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('piliplus/local_face_mask');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUp(() => messenger.setMockMethodCallHandler(channel, (_) async => null));
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  testWidgets(
    'native protocol carries handle and maxDimension and returns raw feathered mask',
    (tester) async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method != 'infer') return null;
        expect(
          call.arguments.keys,
          unorderedEquals(['handle', 'requestId', 'mode', 'maxDimension']),
        );
        expect(call.arguments['handle'], '42');
        expect(call.arguments['maxDimension'], 384);
        return mask(call.arguments['requestId'] as int, 'person');
      });
      final session = LocalPersonMaskSession(
        playerHandle: () => 42,
        collectTimings: false,
      );
      try {
        await tester.runAsync(session.update);
        final bytes = (await tester.runAsync(
          () => session.picture.value!.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ),
        ))!;
        expect(
          [bytes.getUint8(3), bytes.getUint8(7), bytes.getUint8(11)],
          [0, 128, 255],
        );
      } finally {
        session.dispose();
      }
    },
  );

  testWidgets('single flight discards an old result after seek', (
    tester,
  ) async {
    final pending = Completer<Map<dynamic, dynamic>?>.sync();
    var calls = 0;
    final session = LocalPersonMaskSession(
      playerHandle: () => 42,
      collectTimings: false,
      infer: (_, id, mode, _) {
        calls++;
        return pending.future;
      },
    );
    await tester.runAsync(() async {
      final first = session.update();
      await session.update();
      expect(calls, 1);
      session.invalidate();
      pending.complete(mask(1, 'person'));
      await first;
      expect(session.picture.value, isNull);
    });
    session.dispose();
  });

  testWidgets('person engine starts at most twenty requests per second at tier 0', (
    tester,
  ) async {
    var now = 0, calls = 0;
    final session = LocalPersonMaskSession(
      playerHandle: () => 42,
      collectTimings: false,
      nowMs: () => now,
      infer: (_, id, mode, _) async {
        calls++;
        return mask(id, mode);
      },
    );
    try {
      await tester.runAsync(() async {
        await session.update();
        now = 49;
        await session.update();
        expect(calls, 1);
        now = 50;
        await session.update();
        expect(calls, 2);
      });
    } finally {
      session.dispose();
    }
  });

  testWidgets('empty fast-path clears picture without requiring rgba bytes', (
    tester,
  ) async {
    var now = 0, calls = 0;
    final session = LocalPersonMaskSession(
      playerHandle: () => 42,
      collectTimings: false,
      nowMs: () => now,
      infer: (_, id, mode, _) async {
        calls++;
        return mask(id, mode, emptyFlag: calls > 1);
      },
    );
    try {
      await tester.runAsync(() async {
        await session.update();
        expect(session.picture.value, isNotNull);
        now = 60;
        await session.update();
        expect(session.picture.value, isNull);
      });
    } finally {
      session.dispose();
    }
  });

  testWidgets(
    'transient timeout preserves fresh mask while repeated timeouts trigger face fallback',
    (tester) async {
      var now = 0, notifications = 0, calls = 0;
      final modes = <String>[];
      final session = LocalPersonMaskSession(
        playerHandle: () => 42,
        collectTimings: false,
        nowMs: () => now,
        onFallback: () => notifications++,
        infer: (_, id, mode, _) async {
          calls++;
          modes.add(mode);
          if (calls == 1) return mask(id, mode); // warm up
          if (mode == 'person') now += 360; // exceed 350ms steady timeout
          return mask(id, mode);
        },
      );
      try {
        await tester.runAsync(() async {
          // 1st call succeeds and sets a fresh picture at t=0
          await session.update();
          final initial = session.picture.value;
          expect(initial, isNotNull);

          // 2nd call times out at t=410 (<= 450ms grace) -> keeps fresh mask without flicker
          now = 50;
          await session.update();
          expect(session.picture.value, same(initial));

          // 4 more timeouts -> 5 consecutive failures -> face fallback
          for (var i = 0; i < 4; i++) {
            now += 1000;
            await session.update();
          }
          expect(session.picture.value, isNull);
          expect(session.mode, 'face');
          now += 1000;
          await session.update();
          expect(session.picture.value, isNotNull);
          expect(modes.last, 'face');
          expect(notifications, 1);
        });
      } finally {
        session.dispose();
      }
    },
  );

  testWidgets(
    'pause preserves mask while rejecting pending frame and empty result clears it',
    (tester) async {
      var now = 0;
      final pending = Completer<Map<dynamic, dynamic>?>.sync();
      var calls = 0;
      final session = LocalPersonMaskSession(
        playerHandle: () => 42,
        collectTimings: false,
        nowMs: () => now,
        infer: (_, id, mode, _) {
          calls++;
          return calls == 2
              ? pending.future
              : Future.value(mask(id, mode, empty: calls > 2));
        },
      );
      try {
        await tester.runAsync(() async {
          await session.update();
          final image = session.picture.value;
          now = 60;
          final request = session.update();
          session.invalidate(preservePicture: true);
          pending.complete(mask(2, 'person', empty: true));
          await request;
          expect(session.picture.value, same(image));
          now = 120;
          await session.update();
          expect(session.picture.value, isNull);
        });
      } finally {
        session.dispose();
      }
    },
  );

  testWidgets('stale native results during seek do not trigger face fallback', (
    tester,
  ) async {
    var now = 0;
    final session = LocalPersonMaskSession(
      playerHandle: () => 42,
      collectTimings: false,
      nowMs: () => now,
      infer: (_, id, mode, _) async => {'stale': true},
    );
    try {
      await tester.runAsync(() async {
        for (var i = 0; i < 8; i++) {
          now += 60;
          await session.update();
        }
        expect(session.mode, 'person');
        expect(session.performance.faceFallback, isFalse);
      });
    } finally {
      session.dispose();
    }
  });

  testWidgets('dispose drops late result and malformed packets fail open', (
    tester,
  ) async {
    final pending = Completer<Map<dynamic, dynamic>?>.sync();
    final session = LocalPersonMaskSession(
      playerHandle: () => 42,
      collectTimings: false,
      infer: (_, id, mode, _) => pending.future,
    );
    await tester.runAsync(() async {
      final request = session.update();
      session.dispose();
      pending.complete(mask(1, 'person'));
      await request;
    });
    final invalid = LocalPersonMaskSession(
      playerHandle: () => 42,
      collectTimings: false,
      infer: (_, id, mode, _) async => {...mask(id, mode), 'rgba': Uint8List(1)},
    );
    await tester.runAsync(invalid.update);
    expect(invalid.picture.value, isNull);
    invalid.dispose();
  });
}
