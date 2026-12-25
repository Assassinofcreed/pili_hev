import 'dart:ui' as ui;

import 'package:PiliPlus/common/widgets/seamless_video_transition.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

const _cover = 'https://example.test/cover';
const _coverColor = Color(0xFF0089DB);
const _sourceRect = Rect.fromLTWH(12, 340, 96, 64);
const _playerRect = Rect.fromLTWH(300, 30, 320, 180);
const _sourceKey = ValueKey('video source');
const _posterKey = ValueKey('player cover');

void main() {
  final coordinator = SeamlessVideoTransitionCoordinator.instance;

  setUp(() => coordinator.debugEnabledOverride = true);
  tearDown(coordinator.debugReset);

  for (final mode in SeamlessTransitionMode.values) {
    testWidgets('moves the decoded cover and parks it on the player in $mode', (
      tester,
    ) async {
      final boundary = GlobalKey();
      final navigator = GlobalKey<NavigatorState>();
      await _showSource(tester, boundary, navigator, mode: mode);
      final tag = await _prepare(tester);
      expect(tag, isNotNull);

      navigator.currentState!.push<void>(
        SeamlessVideoPageRoute<void>(
          settings: const RouteSettings(name: '/videoV'),
          transitionTag: tag!,
          pageBuilder: () => _Destination(tag),
        ),
      );
      await tester.pump();
      const elapsed = Duration(milliseconds: 90);
      await tester.pump(elapsed);
      final progress = seamlessVideoTransitionCurve.transform(
        elapsed.inMilliseconds / seamlessVideoTransitionDuration.inMilliseconds,
      );
      final inFlight = Rect.lerp(_sourceRect, _playerRect, progress)!;
      expect(await _sample(tester, boundary, inFlight.center), _coverColor);
      expect(
        await _sample(tester, boundary, _playerRect.center),
        isNot(_coverColor),
      );

      await tester.pumpAndSettle();
      expect(tester.getRect(find.byKey(_posterKey)), _playerRect);
      expect(await _sample(tester, boundary, _playerRect.center), _coverColor);

      // Without a player frame, pumping well past the route duration leaves
      // the same image parked at the target.
      await tester.pump(const Duration(seconds: 1));
      expect(await _sample(tester, boundary, _playerRect.center), _coverColor);

      navigator.currentState!.pop();
      await tester.pumpAndSettle();
      expect(await _sample(tester, boundary, _sourceRect.center), _coverColor);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('reverses an interrupted flight from the current cover bounds', (
    tester,
  ) async {
    final boundary = GlobalKey();
    final navigator = GlobalKey<NavigatorState>();
    await _showSource(tester, boundary, navigator);
    final tag = await _prepare(tester);
    expect(tag, isNotNull);
    navigator.currentState!.push<void>(
      SeamlessVideoPageRoute<void>(
        settings: const RouteSettings(name: '/videoV'),
        transitionTag: tag!,
        pageBuilder: () => _Destination(tag),
      ),
    );
    await tester.pump();
    const elapsed = Duration(milliseconds: 92);
    await tester.pump(elapsed);
    final progress = seamlessVideoTransitionCurve.transform(
      elapsed.inMilliseconds / seamlessVideoTransitionDuration.inMilliseconds,
    );
    final movingCenter = Rect.lerp(_sourceRect, _playerRect, progress)!.center;

    navigator.currentState!.pop();
    await tester.pump();
    expect(await _sample(tester, boundary, movingCenter), _coverColor);
    await tester.pumpAndSettle();
    expect(await _sample(tester, boundary, _sourceRect.center), _coverColor);
    expect(tester.takeException(), isNull);
  });

  testWidgets('falls back while the source cover has no decoded image', (
    tester,
  ) async {
    await _showSource(
      tester,
      GlobalKey(),
      GlobalKey<NavigatorState>(),
      decoded: false,
    );
    expect(await _prepare(tester), isNull);
    final visibility = find.descendant(
      of: find.byKey(_sourceKey),
      matching: find.byType(Visibility),
    );
    expect(tester.widget<Visibility>(visibility).visible, isTrue);
  });

  testWidgets('a parked cover accepts manual play and stays until handoff', (
    tester,
  ) async {
    final boundary = GlobalKey();
    final navigator = GlobalKey<NavigatorState>();
    await _showSource(tester, boundary, navigator);
    final tag = await _prepare(tester);
    expect(tag, isNotNull);
    final waitingForFrame = ValueNotifier<bool>(true);
    addTearDown(waitingForFrame.dispose);
    var playCount = 0;
    navigator.currentState!.push<void>(
      SeamlessVideoPageRoute<void>(
        settings: const RouteSettings(name: '/videoV'),
        transitionTag: tag!,
        pageBuilder: () => ValueListenableBuilder<bool>(
          valueListenable: waitingForFrame,
          builder: (context, waiting, _) => _Destination(
            tag,
            onPlay: () => playCount++,
            showCover: waiting,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tapAt(_playerRect.center);
    await tester.pump();
    expect(playCount, 1);
    expect(await _sample(tester, boundary, _playerRect.center), _coverColor);

    waitingForFrame.value = false;
    await tester.pump();
    expect(
      await _sample(tester, boundary, _playerRect.center),
      isNot(_coverColor),
    );
  });
}

Future<void> _showSource(
  WidgetTester tester,
  GlobalKey boundary,
  GlobalKey<NavigatorState> navigator, {
  SeamlessTransitionMode mode = SeamlessTransitionMode.cardContainer,
  bool decoded = true,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(720, 480);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundary,
      child: MaterialApp(
        navigatorKey: navigator,
        home: Scaffold(
          body: Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fromRect(
                rect: _sourceRect,
                child: SeamlessVideoCardSource(
                  key: _sourceKey,
                  cover: _cover,
                  borderRadius: BorderRadius.zero,
                  mode: mode,
                  child: decoded
                      ? const DecodedTestVideoCover(
                          cover: _cover,
                          color: _coverColor,
                        )
                      : const ColoredBox(color: Colors.grey),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<String?> _prepare(WidgetTester tester) async {
  final result = SeamlessVideoTransitionCoordinator.instance.prepare(_cover);
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  return result;
}

Future<Color?> _sample(WidgetTester tester, GlobalKey boundary, Offset point) {
  final box = tester.renderObject<RenderRepaintBoundary>(find.byKey(boundary));
  final image = box.toImageSync();
  return tester.runAsync(() async {
    try {
      final ByteData data = (await image.toByteData())!;
      final index = 4 * (point.dy.floor() * image.width + point.dx.floor());
      return Color.fromARGB(
        data.getUint8(index + 3),
        data.getUint8(index),
        data.getUint8(index + 1),
        data.getUint8(index + 2),
      );
    } finally {
      image.dispose();
    }
  });
}

class _Destination extends StatelessWidget {
  const _Destination(this.tag, {this.onPlay, this.showCover = true});

  final String tag;
  final VoidCallback? onPlay;
  final bool showCover;

  @override
  Widget build(BuildContext context) {
    final coordinator = SeamlessVideoTransitionCoordinator.instance
      ..updateEntryPlayerRect(tag, _playerRect);
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fromRect(
            rect: _playerRect,
            child: SizedBox.expand(
              key: _posterKey,
              child: showCover
                  ? coordinator.entryCoverImage(
                      context,
                      tag,
                      _playerRect.size,
                      onPlay: onPlay,
                    )
                  : const ColoredBox(color: Colors.green),
            ),
          ),
        ],
      ),
    );
  }
}

class DecodedTestVideoCover extends StatelessWidget {
  const DecodedTestVideoCover({
    super.key,
    required this.cover,
    required this.color,
  });

  final String cover;
  final Color color;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = constraints.biggest;
      final provider = _TestImageProvider(color);
      return SeamlessVideoCoverSource(
        cover: cover,
        imageSize: size,
        provider: provider,
        fit: BoxFit.cover,
        alignment: Alignment.center,
        borderRadius: BorderRadius.zero,
        child: Image(
          image: provider,
          width: size.width,
          height: size.height,
          fit: BoxFit.cover,
        ),
      );
    },
  );
}

class _TestImageProvider extends ImageProvider<Color> {
  const _TestImageProvider(this.color);

  final Color color;

  @override
  Future<Color> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(color);

  @override
  ImageStreamCompleter loadImage(Color key, ImageDecoderCallback decode) {
    final recorder = ui.PictureRecorder();
    Canvas(recorder)
        .drawRect(const Rect.fromLTWH(0, 0, 16, 9), Paint()..color = key);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(16, 9);
    picture.dispose();
    return OneFrameImageStreamCompleter(
      SynchronousFuture(ImageInfo(image: image)),
    );
  }
}
