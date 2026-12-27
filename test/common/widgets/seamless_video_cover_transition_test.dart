import 'dart:ui' as ui;

import 'package:PiliPlus/common/widgets/seamless_video_transition.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:piliplus_share/resize_image/resize_image_provider.dart';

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

  testWidgets(
    'stacked cardContainer entry keeps the growing top strip black above lower cards',
    (tester) async {
      const viewport = Size(360, 800);
      const cardRect = Rect.fromLTWH(180, 420, 168, 190);
      const coverRect = Rect.fromLTWH(180, 420, 168, 105);
      const stackedPlayerRect = Rect.fromLTWH(0, 44, 360, 202.5);
      final boundary = GlobalKey();
      final navigator = GlobalKey<NavigatorState>();

      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = viewport;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            navigatorKey: navigator,
            home: Scaffold(
              backgroundColor: Colors.white,
              body: Stack(
                fit: StackFit.expand,
                children: [
                  Positioned.fromRect(
                    rect: cardRect,
                    child: SeamlessVideoCardSource(
                      key: _sourceKey,
                      cover: _cover,
                      borderRadius: const BorderRadius.all(Radius.circular(12)),
                      mode: SeamlessTransitionMode.cardContainer,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            height: coverRect.height,
                            child: const DecodedTestVideoCover(
                              cover: _cover,
                              color: _coverColor,
                            ),
                          ),
                          const Expanded(
                            child: ColoredBox(color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final tag = await _prepare(tester);
      expect(tag, isNotNull);

      navigator.currentState!.push<void>(
        SeamlessVideoPageRoute<void>(
          settings: const RouteSettings(name: '/videoV'),
          transitionTag: tag!,
          pageBuilder: () {
            SeamlessVideoTransitionCoordinator.instance.updateEntryPlayerRect(
              tag,
              stackedPlayerRect,
            );
            return Scaffold(
              backgroundColor: Colors.white,
              body: Stack(
                fit: StackFit.expand,
                children: [
                  const Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 44,
                    child: ColoredBox(color: Colors.black),
                  ),
                  Positioned.fromRect(
                    rect: stackedPlayerRect,
                    child: Builder(
                      builder: (context) => SeamlessVideoTransitionCoordinator
                          .instance
                          .entryCoverImage(
                            context,
                            tag,
                            stackedPlayerRect.size,
                          ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );
      await tester.pump();
      const elapsed = Duration(milliseconds: 90);
      await tester.pump(elapsed);

      final progress = seamlessVideoTransitionCurve.transform(
        elapsed.inMilliseconds / seamlessVideoTransitionDuration.inMilliseconds,
      );
      final expandedCard = Rect.lerp(cardRect, Offset.zero & viewport, progress)!;
      final inFlightCover = Rect.lerp(coverRect, stackedPlayerRect, progress)!;
      final topStripSample = Offset(
        expandedCard.center.dx,
        (expandedCard.top + inFlightCover.top) / 2,
      );
      expect(inFlightCover.top, greaterThan(expandedCard.top));
      expect(await _sample(tester, boundary, topStripSample), Colors.black);
      expect(
        await _sample(tester, boundary, inFlightCover.center),
        _coverColor,
      );

      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'coverToPlayer gates dark status bar style on opacity and keeps top edge pinned on reverse',
    (tester) async {
      const viewport = Size(360, 800);
      const listCoverRect = Rect.fromLTWH(12, 320, 160, 100);
      const stackedPlayerRect = Rect.fromLTWH(0, 44, 360, 202.5);
      final navigator = GlobalKey<NavigatorState>();
      final observedDarkStatusBar = <bool>[];
      const topBarKey = ValueKey('top-bar-probe');

      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = viewport;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          home: Scaffold(
            body: Stack(
              fit: StackFit.expand,
              children: [
                Positioned.fromRect(
                  rect: listCoverRect,
                  child: const SeamlessVideoCardSource(
                    key: _sourceKey,
                    cover: _cover,
                    borderRadius: BorderRadius.all(Radius.circular(8)),
                    mode: SeamlessTransitionMode.coverToPlayer,
                    child: DecodedTestVideoCover(
                      cover: _cover,
                      color: _coverColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final tag = await _prepare(tester);
      expect(tag, isNotNull);

      navigator.currentState!.push<void>(
        SeamlessVideoPageRoute<void>(
          settings: const RouteSettings(name: '/videoV'),
          transitionTag: tag!,
          pageBuilder: () {
            SeamlessVideoTransitionCoordinator.instance.updateEntryPlayerRect(
              tag,
              stackedPlayerRect,
            );
            return Scaffold(
              body: Stack(
                fit: StackFit.expand,
                children: [
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 44,
                    child: Builder(
                      builder: (context) {
                        observedDarkStatusBar.add(
                          SeamlessVideoTransitionCoordinator
                              .shouldUseDarkStatusBarStyle(context),
                        );
                        return const ColoredBox(
                          key: topBarKey,
                          color: Colors.black,
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );

      // Early in entry fade: opacity < 0.5 -> dark status bar style is false.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 24));
      expect(observedDarkStatusBar.last, isFalse);

      // Later in entry fade: opacity >= 0.5 -> dark status bar style is true.
      await tester.pump(const Duration(milliseconds: 120));
      expect(observedDarkStatusBar.last, isTrue);

      await tester.pumpAndSettle();
      expect(observedDarkStatusBar.last, isTrue);

      // Reverse: verify top bar stays pinned at y = 0 and remains visible past p = 0.42.
      navigator.currentState!.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 180));
      final topBarRect = tester.getRect(find.byKey(topBarKey));
      expect(topBarRect.top, 0.0);
      final opacityWidget = tester.widget<Opacity>(
        find.ancestor(
          of: find.byKey(topBarKey),
          matching: find.byType(Opacity),
        ),
      );
      expect(opacityWidget.opacity, greaterThan(0.0));
      expect(observedDarkStatusBar.last, isFalse);

      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'cardContainer entry matches displayCornerRadii near full expansion and respects uiScale DPR',
    (tester) async {
      const viewport = Size(360, 800);
      const cardRect = Rect.fromLTWH(12, 260, 168, 190);
      const coverRect = Rect.fromLTWH(12, 260, 168, 105);
      const stackedPlayerRect = Rect.fromLTWH(0, 44, 360, 202.5);
      const displayRadii = BorderRadius.all(Radius.circular(50));

      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = viewport;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      Future<double> measureTopLeftRadius({required double mqDpr}) async {
        final navigator = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(
              size: viewport,
              devicePixelRatio: mqDpr,
              displayCornerRadii: displayRadii,
            ),
            child: MaterialApp(
              navigatorKey: navigator,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  devicePixelRatio: mqDpr,
                ),
                child: child!,
              ),
              home: Scaffold(
                body: Stack(
                  fit: StackFit.expand,
                  children: [
                    Positioned.fromRect(
                      rect: cardRect,
                      child: SeamlessVideoCardSource(
                        key: UniqueKey(),
                        cover: _cover,
                        borderRadius: const BorderRadius.all(
                          Radius.circular(12),
                        ),
                        mode: SeamlessTransitionMode.cardContainer,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SizedBox(
                              height: coverRect.height,
                              child: const DecodedTestVideoCover(
                                cover: _cover,
                                color: _coverColor,
                              ),
                            ),
                            const Expanded(
                              child: ColoredBox(color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final tag = await _prepare(tester);
        expect(tag, isNotNull);

        navigator.currentState!.push<void>(
          SeamlessVideoPageRoute<void>(
            settings: const RouteSettings(name: '/videoV'),
            transitionTag: tag!,
            pageBuilder: () {
              SeamlessVideoTransitionCoordinator.instance.updateEntryPlayerRect(
                tag,
                stackedPlayerRect,
              );
              return const Scaffold(body: SizedBox.expand());
            },
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 260));

        final clipRRect = tester.widget<ClipRRect>(find.byType(ClipRRect));
        final rrect = clipRRect.clipper!.getClip(viewport);
        await tester.pumpAndSettle();
        return rrect.tlRadiusX;
      }

      final unscaledRadius = await measureTopLeftRadius(mqDpr: 1.0);
      expect(unscaledRadius, closeTo(50.0, 1.5));

      final scaledRadius = await measureTopLeftRadius(mqDpr: 2.0);
      // Note: In tests view.displayCornerRadii is null so mqRadii is returned
      // directly; verify unscaled stays aligned with displayCornerRadii and
      // never collapses to 0 or clamps at 38.
      expect(scaledRadius, closeTo(50.0, 1.5));

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'landscape coverToPlayer reverse flies from resolved landscape playerRect back to thumbnail',
    (tester) async {
      const viewport = Size(1238, 826);
      const listCoverRect = Rect.fromLTWH(80, 320, 180, 112);
      const landscapePlayerRect = Rect.fromLTWH(0, 38, 867, 488);
      const topBarKey = ValueKey('landscape-top-bar');
      final navigator = GlobalKey<NavigatorState>();

      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = viewport;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          home: Scaffold(
            body: Stack(
              fit: StackFit.expand,
              children: [
                Positioned.fromRect(
                  rect: listCoverRect,
                  child: const SeamlessVideoCardSource(
                    key: _sourceKey,
                    cover: _cover,
                    borderRadius: BorderRadius.all(Radius.circular(10)),
                    mode: SeamlessTransitionMode.coverToPlayer,
                    child: DecodedTestVideoCover(
                      cover: _cover,
                      color: _coverColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final tag = await _prepare(tester);
      expect(tag, isNotNull);

      navigator.currentState!.push<void>(
        SeamlessVideoPageRoute<void>(
          settings: const RouteSettings(name: '/videoV'),
          transitionTag: tag!,
          pageBuilder: () {
            SeamlessVideoTransitionCoordinator.instance.updateEntryPlayerRect(
              tag,
              landscapePlayerRect,
            );
            return const Scaffold(
              body: Stack(
                fit: StackFit.expand,
                children: [
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 38,
                    child: ColoredBox(key: topBarKey, color: Colors.black),
                  ),
                ],
              ),
            );
          },
        ),
      );
      await tester.pumpAndSettle();

      SeamlessVideoTransitionCoordinator.instance.updatePlayerRect(
        tag,
        landscapePlayerRect,
      );

      navigator.currentState!.pop();
      await tester.pump();
      const elapsed = Duration(milliseconds: 80);
      await tester.pump(elapsed);

      final expectedProgress =
          1.0 -
          seamlessVideoTransitionReverseCurve.transform(
            elapsed.inMilliseconds /
                seamlessVideoTransitionReverseDuration.inMilliseconds,
          );
      final expectedRect = Rect.lerp(
        listCoverRect,
        landscapePlayerRect,
        expectedProgress,
      )!;

      final flyingCover = find.byWidgetPredicate(
        (widget) =>
            widget is RawImage && widget.filterQuality == FilterQuality.low,
      );
      expect(flyingCover, findsOneWidget);
      final flyingRect = tester.getRect(flyingCover);
      expect(flyingRect.left, closeTo(expectedRect.left, 1.0));
      expect(flyingRect.top, closeTo(expectedRect.top, 1.0));
      expect(flyingRect.width, closeTo(expectedRect.width, 1.0));
      expect(flyingRect.height, closeTo(expectedRect.height, 1.0));
      expect(flyingRect.width, lessThan(viewport.width));

      expect(tester.getRect(find.byKey(topBarKey)).top, 0.0);
      expect(
        find.ancestor(
          of: find.byKey(topBarKey),
          matching: find.byType(Opacity),
        ),
        findsOneWidget,
      );

      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'landscape cardContainer entry hides static player backdrop while in flight and restores it on arrival',
    (tester) async {
      const viewport = Size(1238, 826);
      const cardRect = Rect.fromLTWH(320, 260, 280, 240);
      const coverRect = Rect.fromLTWH(320, 260, 280, 175);
      const landscapePlayerRect = Rect.fromLTWH(0, 38, 867, 488);
      final boundary = GlobalKey();
      final navigator = GlobalKey<NavigatorState>();
      final observedHideBackdrop = <bool>[];

      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = viewport;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            navigatorKey: navigator,
            home: Scaffold(
              backgroundColor: Colors.white,
              body: Stack(
                fit: StackFit.expand,
                children: [
                  Positioned.fromRect(
                    rect: cardRect,
                    child: SeamlessVideoCardSource(
                      key: _sourceKey,
                      cover: _cover,
                      borderRadius: const BorderRadius.all(Radius.circular(12)),
                      mode: SeamlessTransitionMode.cardContainer,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            height: coverRect.height,
                            child: const DecodedTestVideoCover(
                              cover: _cover,
                              color: _coverColor,
                            ),
                          ),
                          const Expanded(
                            child: ColoredBox(color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final tag = await _prepare(tester);
      expect(tag, isNotNull);

      navigator.currentState!.push<void>(
        SeamlessVideoPageRoute<void>(
          settings: const RouteSettings(name: '/videoV'),
          transitionTag: tag!,
          pageBuilder: () {
            SeamlessVideoTransitionCoordinator.instance.updateEntryPlayerRect(
              tag,
              landscapePlayerRect,
            );
            return Scaffold(
              backgroundColor: Colors.white,
              body: Stack(
                fit: StackFit.expand,
                children: [
                  Positioned.fromRect(
                    rect: landscapePlayerRect,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Builder(
                          builder: (context) {
                            final hide = SeamlessVideoTransitionCoordinator
                                .shouldHideEntryPlayerBackdrop(context);
                            observedHideBackdrop.add(hide);
                            return hide
                                ? const SizedBox.shrink()
                                : const ColoredBox(color: Colors.black);
                          },
                        ),
                        Builder(
                          builder: (context) =>
                              SeamlessVideoTransitionCoordinator.instance
                                  .entryCoverImage(
                                    context,
                                    tag,
                                    landscapePlayerRect.size,
                                  ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );
      await tester.pump();
      const elapsed = Duration(milliseconds: 90);
      await tester.pump(elapsed);

      final progress = seamlessVideoTransitionCurve.transform(
        elapsed.inMilliseconds / seamlessVideoTransitionDuration.inMilliseconds,
      );
      final expandedCard = Rect.lerp(cardRect, Offset.zero & viewport, progress)!;
      final inFlightCover = Rect.lerp(
        coverRect,
        landscapePlayerRect,
        progress,
      )!;
      final overlapBottom = expandedCard.bottom < landscapePlayerRect.bottom
          ? expandedCard.bottom
          : landscapePlayerRect.bottom;
      final lowerCardSample = Offset(
        expandedCard.center.dx,
        (inFlightCover.bottom + overlapBottom) / 2,
      );
      expect(observedHideBackdrop.last, isTrue);
      expect(overlapBottom, greaterThan(inFlightCover.bottom));
      expect(landscapePlayerRect.contains(lowerCardSample), isTrue);
      expect(
        await _sample(tester, boundary, lowerCardSample),
        Colors.white,
      );
      expect(
        await _sample(tester, boundary, inFlightCover.center),
        _coverColor,
      );

      await tester.pumpAndSettle();
      expect(observedHideBackdrop.last, isFalse);
      expect(
        await _sample(tester, boundary, landscapePlayerRect.center),
        _coverColor,
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final cacheWidth in [true, false]) {
    for (final adaptive in [true, false]) {
      testWidgets(
        'matches ResizeImageExt cache key (cacheWidth=$cacheWidth, adaptive=$adaptive)',
        (tester) async {
          tester.view.devicePixelRatio = 2;
          tester.view.physicalSize = const Size(720, 480);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);

          const baseProvider = _TestImageProvider(_coverColor);
          const cardSize = Size(160, 100);
          final cachedProvider = ResizeImageExt(
            baseProvider,
            width: cacheWidth ? cardSize.width : null,
            height: cacheWidth ? null : cardSize.height,
          );
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Center(
                  child: SizedBox.fromSize(
                    size: cardSize,
                    child: SeamlessVideoCardSource(
                      cover: _cover,
                      borderRadius: BorderRadius.zero,
                      child: SeamlessVideoCoverSource(
                        cover: _cover,
                        provider: baseProvider,
                        imageSize: adaptive ? Size.zero : cardSize,
                        resizeCacheWidth: cacheWidth,
                        fit: BoxFit.cover,
                        alignment: Alignment.center,
                        borderRadius: BorderRadius.zero,
                        child: Image(
                          image: cachedProvider,
                          width: adaptive ? null : cardSize.width,
                          height: adaptive ? null : cardSize.height,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final tag = await _prepare(tester);
          expect(tag, isNotNull);
          coordinator.complete(tag);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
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
