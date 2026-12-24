import 'package:PiliPlus/common/widgets/liquid_glass/pili_glass.dart';
import 'package:PiliPlus/models/common/glass_optics_profile.dart';
import 'package:PiliPlus/models/common/liquid_glass_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:material_ui/material_ui.dart';

const _staticKey = ValueKey('lg-selection-pill-static');
final _lens = find.byType(LiquidGlassLens);

Future<TabController> _mount(
  WidgetTester tester, {
  Brightness brightness = Brightness.light,
  bool reduceMotion = false,
}) async {
  final controller = TabController(length: 3, initialIndex: 1, vsync: tester);
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(brightness: brightness),
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: Center(
          child: SizedBox(
            width: 320,
            height: 240,
            child: Column(
              children: [
                PiliGlassTabBar(
                  controller: controller,
                  labels: const ['左', '中', '右'],
                  current: const SizedBox.shrink(),
                ),
                Expanded(
                  child: TabBarView(
                    controller: controller,
                    children: const [
                      ColoredBox(color: Colors.red),
                      ColoredBox(color: Colors.green),
                      ColoredBox(color: Colors.blue),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  return controller;
}

Future<void> _dragPage(WidgetTester tester, double distance) async {
  final gesture = await tester.startGesture(
    tester.getCenter(find.byType(TabBarView)),
  );
  // Resolve the drag arena before measuring actual page travel.
  await gesture.moveBy(Offset(distance.sign * 20, 0));
  await tester.pump(const Duration(milliseconds: 8));
  await gesture.moveBy(Offset(distance / 2, 0));
  await tester.pump(const Duration(milliseconds: 80));
  await gesture.moveBy(Offset(distance / 2, 0));
  await tester.pump(const Duration(milliseconds: 80));
  await gesture.up();
}

void main() {
  setUp(() {
    PiliGlass.debugEnabledOverride = true;
    PiliGlass.debugSettingsOverride = LiquidGlassSettings.official;
  });
  tearDown(() {
    PiliGlass.debugEnabledOverride = null;
    PiliGlass.debugSettingsOverride = null;
    PiliGlass.debugOpticsOverride = null;
  });

  for (final profile in GlassOpticsProfile.values) {
    for (final brightness in Brightness.values) {
      testWidgets('landing matches static fill: $profile / $brightness', (
        tester,
      ) async {
        PiliGlass.debugOpticsOverride = profile;
        final controller = await _mount(tester, brightness: brightness);
        await _dragPage(tester, -260);
        for (var i = 0; i < 120 && controller.offset.abs() > 0.001; i++) {
          await tester.pump(const Duration(milliseconds: 8));
        }
        expect(controller.index, 2);
        expect(controller.offset, closeTo(0, 0.001));
        // Completing the page must not dispose a still-raised glass lens.
        expect(_lens, findsOneWidget);
        final endpoint = tester.widget<LiquidGlassSelectionPill>(
          find.byType(LiquidGlassSelectionPill),
        );
        final targetColor = endpoint.restStyle.appearance.color;
        final mountedLens = tester.element(_lens);
        Rect? lastRect;
        LiquidGlassStyle? lastStyle;
        var frames = 0;
        while (_lens.evaluate().isNotEmpty && frames < 240) {
          expect(tester.element(_lens), same(mountedLens));
          lastRect = tester.getRect(_lens);
          lastStyle = tester.widget<LiquidGlassLens>(_lens).style;
          await tester.pump(const Duration(milliseconds: 8));
          frames++;
        }
        expect(frames, greaterThan(1));
        expect(frames, lessThan(240));
        expect(find.byKey(_staticKey), findsOneWidget);
        final staticRect = tester.getRect(find.byKey(_staticKey));
        expect((lastRect!.center - staticRect.center).distance, lessThan(0.01));
        expect(lastRect.width, closeTo(staticRect.width, 0.1));
        expect(lastRect.height, closeTo(staticRect.height, 0.1));
        expect(
          lastStyle!.shape!.cornerStyle,
          endpoint.restStyle.shape!.cornerStyle,
        );
        expect(lastStyle.shape!.borderWidth, closeTo(0, 0.001));
        expect(
          lastStyle.shape!.cornerRadius,
          closeTo(endpoint.restStyle.shape!.cornerRadius, 0.01),
        );
        expect(lastStyle.appearance.color.a, closeTo(targetColor.a, 1 / 255));
        expect(lastStyle.appearance.color.r, closeTo(targetColor.r, 1 / 255));
        expect(lastStyle.appearance.color.g, closeTo(targetColor.g, 1 / 255));
        expect(lastStyle.appearance.color.b, closeTo(targetColor.b, 1 / 255));
        expect(lastStyle.appearance.blur.sigmaX, closeTo(0, 0.001));
        expect(lastStyle.refraction.distortionWidth, closeTo(0, 0.001));
        expect(lastStyle.refraction.chromaticAberration, closeTo(0, 0.00001));
        if (lastStyle.refraction.refractionType
            case final KyantRefraction refraction) {
          expect(refraction.refractionHeight, closeTo(0, 0.001));
        }
        await tester.pumpAndSettle();
        expect(tester.binding.hasScheduledFrame, isFalse);
        expect(tester.takeException(), isNull);

        // The same lifecycle must work when travelling back to the left.
        await _dragPage(tester, 260);
        await tester.pumpAndSettle();
        expect(controller.index, 1);
        expect(_lens, findsNothing);
        expect(
          tester.getCenter(find.byKey(_staticKey)).dx,
          closeTo(tester.getCenter(find.byType(PiliGlassTabBar)).dx, 0.01),
        );
      });
    }
  }

  testWidgets('landing reverses from its current size and material', (
    tester,
  ) async {
    final controller = await _mount(tester);
    await tester.tap(find.text('右'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    await tester.pump(const Duration(milliseconds: 80));
    expect(controller.indexIsChanging, isFalse);
    final lensElement = tester.element(_lens);
    final sizeBefore = tester.getSize(_lens);
    final tintBefore = tester
        .widget<LiquidGlassLens>(_lens)
        .style
        .appearance
        .color;
    await tester.tap(find.text('左'));
    await tester.pump();
    expect(tester.element(_lens), same(lensElement));
    expect(tester.getSize(_lens), sizeBefore);
    expect(
      tester.widget<LiquidGlassLens>(_lens).style.appearance.color,
      tintBefore,
    );
    await tester.pump(const Duration(milliseconds: 48));
    await tester.tap(find.text('中'));
    await tester.pump();
    expect(tester.element(_lens), same(lensElement));
    await tester.pumpAndSettle();
    expect(controller.index, 1);
    expect(_lens, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cancelled page drag lands on its original capsule', (
    tester,
  ) async {
    final controller = await _mount(tester);
    final originalRect = tester.getRect(find.byKey(_staticKey));
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(TabBarView)),
    );
    await gesture.moveBy(const Offset(-20, 0));
    await tester.pump(const Duration(milliseconds: 8));
    await gesture.moveBy(const Offset(-70, 0));
    await tester.pump(const Duration(milliseconds: 100));
    expect(_lens, findsOneWidget);
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(controller.index, 1);
    expect(tester.getRect(find.byKey(_staticKey)), originalRect);
    expect(_lens, findsNothing);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('reduced motion tracks committed tabs without a lens', (
    tester,
  ) async {
    final controller = await _mount(tester, reduceMotion: true);
    await _dragPage(tester, -260);
    expect(_lens, findsNothing);
    await tester.pumpAndSettle();
    expect(controller.index, 2);
    expect(_lens, findsNothing);
    expect(find.byKey(_staticKey), findsOneWidget);
  });

  testWidgets(
    'replacing controller and disposing during landing releases tickers',
    (
      tester,
    ) async {
      final first = await _mount(tester);
      first.animateTo(2);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(_lens, findsOneWidget);
      final second = await _mount(tester);
      expect(second.index, 1);
      expect(_lens, findsNothing);
      await tester.pumpAndSettle();
      second.animateTo(0);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(tester.binding.hasScheduledFrame, isFalse);
      expect(tester.takeException(), isNull);
    },
  );
}
