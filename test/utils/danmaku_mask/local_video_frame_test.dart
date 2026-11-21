import 'package:PiliPlus/utils/danmaku_mask/local_video_frame.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.alexmercerind/media_kit_video');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test(
    'copies the requested video output and retains RGBA channel order',
    () async {
      final bytes = Uint8List.fromList([255, 7, 3, 255]);
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'VideoOutputManager.CaptureFrame');
        expect(call.arguments, {'handle': '42'});
        return {'width': 1, 'height': 1, 'rgba': bytes};
      });
      final frame = (await LocalVideoFrame.capture(42))!;
      expect(frame.rgba, bytes);
      expect(frame.width, 1);
      expect(frame.height, 1);
    },
  );

  test('rejects incomplete or oversized native frames', () async {
    for (final result in [
      {'width': 2, 'height': 1, 'rgba': Uint8List(4)},
      {'width': 641, 'height': 1, 'rgba': Uint8List(641 * 4)},
      {'width': 0, 'height': 1, 'rgba': Uint8List(0)},
    ]) {
      messenger.setMockMethodCallHandler(channel, (_) async => result);
      await expectLater(
        LocalVideoFrame.capture(42),
        throwsA(isA<LocalVideoFrameUnavailable>()),
      );
    }
  });

  test(
    'propagates PixelCopy failures without a synchronous screenshot fallback',
    () async {
      var calls = 0;
      messenger.setMockMethodCallHandler(channel, (_) {
        calls++;
        throw PlatformException(
          code: 'capture_unavailable',
          message: 'PixelCopy code=3',
        );
      });
      await expectLater(
        LocalVideoFrame.capture(42),
        throwsA(
          predicate(
            (error) =>
                error is LocalVideoFrameUnavailable &&
                error.reason.contains('PixelCopy code=3'),
          ),
        ),
      );
      expect(calls, 1);
    },
  );
}
