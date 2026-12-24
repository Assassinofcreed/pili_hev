import 'dart:ui' as ui;

import 'package:PiliPlus/pages/danmaku/danmaku_mask_layer.dart';
import 'package:PiliPlus/utils/danmaku_mask/webmask_image.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('raw person mask follows portrait crop and vertical flip', (
    tester,
  ) async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawRect(
      const Rect.fromLTWH(0, 0, 5, 10),
      ui.Paint()..color = const Color(0xFF000000),
    );
    final drawing = recorder.endRecording();
    final mask = (await tester.runAsync(() => drawing.toImage(10, 20)))!;
    drawing.dispose();
    final key = GlobalKey();
    Widget scene(bool flipY, BoxFit fit) => Center(
      child: RepaintBoundary(
        key: key,
        child: SizedBox(
          width: 100,
          height: 100,
          child: Stack(
            alignment: Alignment.center,
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: Color(0xFF00FF00)),
              DanmakuMaskLayer(
                image: mask,
                sourceSize: const Size(10, 20),
                fit: fit,
                flipX: false,
                flipY: flipY,
                transform: null,
                topOffset: 0,
                child: const ColoredBox(color: Color(0xFFFF0000)),
              ),
            ],
          ),
        ),
      ),
    );
    Future<List<int>> sample() async => (await tester.runAsync(() async {
      final image =
          await (key.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary)
              .toImage();
      final pixels = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      image.dispose();
      return [
        for (final (x, y) in [(30, 25), (70, 25), (30, 75), (10, 25)])
          pixels.getUint32((y * 100 + x) * 4),
      ];
    }))!;
    try {
      await tester.pumpWidget(scene(false, BoxFit.contain));
      expect(await sample(), [0x00FF00FF, 0xFF0000FF, 0xFF0000FF, 0xFF0000FF]);
      await tester.pumpWidget(scene(true, BoxFit.contain));
      expect(await sample(), [0xFF0000FF, 0xFF0000FF, 0x00FF00FF, 0xFF0000FF]);
      await tester.pumpWidget(scene(false, BoxFit.cover));
      expect(await sample(), [0x00FF00FF, 0xFF0000FF, 0xFF0000FF, 0x00FF00FF]);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      mask.dispose();
    }
  });
  testWidgets(
    'masks composited danmaku while preserving the video and black bars',
    (
      tester,
    ) async {
      final mask = (await tester.runAsync(
        () => WebMaskImage.decode(
          '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10">'
          '<path d="M5 0h5v10H5z"/></svg>',
        ),
      ))!;
      final transform = TransformationController();
      final captureKey = GlobalKey();
      Widget scene({
        bool enabled = true,
        bool flipX = false,
        Size sourceSize = const Size(10, 10),
        BoxFit fit = BoxFit.fill,
      }) => Center(
        child: RepaintBoundary(
          key: captureKey,
          child: SizedBox(
            width: 100,
            height: 100,
            child: Stack(
              alignment: Alignment.center,
              fit: StackFit.expand,
              children: [
                const ColoredBox(color: Color(0xFF00FF00)),
                DanmakuMaskLayer(
                  image: enabled ? mask : null,
                  sourceSize: sourceSize,
                  fit: fit,
                  flipX: flipX,
                  flipY: false,
                  transform: transform,
                  topOffset: 0,
                  child: const AnimatedOpacity(
                    opacity: 1,
                    duration: Duration(milliseconds: 100),
                    child: RepaintBoundary(
                      child: ColoredBox(color: Color(0xFFFF0000)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      Future<List<int>> sample() async => (await tester.runAsync(() async {
        final boundary =
            captureKey.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final output = await boundary.toImage();
        final pixels = (await output.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        output.dispose();
        return [
          for (final (x, y) in [(25, 50), (75, 50), (25, 10), (25, 90)])
            pixels.getUint32((y * 100 + x) * 4),
        ];
      }))!;
      const background = 0x00FF00FF;
      const danmaku = 0xFF0000FF;

      await tester.pumpWidget(scene());
      expect(await sample(), [background, danmaku, background, background]);

      await tester.pumpWidget(scene(flipX: true));
      expect(await sample(), [danmaku, background, danmaku, danmaku]);

      await tester.pumpWidget(
        scene(sourceSize: const Size(20, 10), fit: BoxFit.contain),
      );
      expect(await sample(), [background, danmaku, danmaku, danmaku]);

      transform.value = Matrix4.identity()..translateByDouble(50, 0, 0, 1);
      await tester.pump();
      expect(await sample(), [danmaku, background, danmaku, danmaku]);

      await tester.pumpWidget(scene(enabled: false));
      expect(await sample(), [danmaku, danmaku, danmaku, danmaku]);

      await tester.pumpWidget(const SizedBox.shrink());
      transform.dispose();
      mask.dispose();
    },
  );
}
