import 'package:PiliPlus/common/theme/pili_glass_theme.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/pili_glass.dart';
import 'package:PiliPlus/common/widgets/main_layout.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/models/common/app_visual_style.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  tearDown(() => PiliGlass.debugEnabledOverride = null);

  test('visual style labels are stable', () {
    expect(AppVisualStyle.current.label, '当前风格');
    expect(AppVisualStyle.liquidGlass.label, '液态玻璃');
  });

  test('standard edition always resolves the current style', () {
    expect(
      AppVisualStyle.fromStorage(
        AppVisualStyle.liquidGlass.storageValue,
        liquidEdition: false,
      ),
      AppVisualStyle.current,
    );
  });

  test('liquid edition defaults invalid or missing values to glass', () {
    for (final value in <Object?>[null, -1, 999, 'liquidGlass']) {
      expect(
        AppVisualStyle.fromStorage(value, liquidEdition: true),
        AppVisualStyle.liquidGlass,
      );
    }
  });

  test('liquid edition restores a persisted current-style selection', () {
    final stored = AppVisualStyle.current.storageValue;
    expect(
      AppVisualStyle.fromStorage(stored, liquidEdition: true),
      AppVisualStyle.current,
    );
  });

  test('glass theme keeps the restrained optical defaults', () {
    final theme = PiliGlassTheme.fromColorScheme(
      ColorScheme.fromSeed(seedColor: Colors.blue),
    );

    expect(theme.blurSigma, 3);
    expect(theme.distortion, 0.06);
    expect(theme.distortionWidth, 24);
    expect(theme.chromaticAberration, 0.0015);
    expect(theme.borderWidth, 1);
    expect(theme.motionDuration, const Duration(milliseconds: 260));
    expect(theme.tint, theme.strongTint);
  });

  test('grouped glass avoids Android composed-backdrop black blocks', () {
    expect(PiliGlass.groupEngineBlurEnabled, isFalse);
  });

  test('main chrome insets merge each edge without dropping its parent', () {
    expect(
      MainChromeInsets.merge(
        const EdgeInsets.only(left: 96, bottom: 104),
        const EdgeInsets.only(top: 112, bottom: 16),
      ),
      const EdgeInsets.fromLTRB(96, 112, 0, 104),
    );
  });

  testWidgets('standard build passes a glass surface through unchanged', (
    tester,
  ) async {
    const childKey = ValueKey('current-child');
    await tester.pumpWidget(
      const MaterialApp(
        home: PiliGlassSurface(
          child: SizedBox(key: childKey, width: 40, height: 40),
        ),
      ),
    );

    expect(find.byKey(childKey), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == 'LiquidGlassLens',
      ),
      findsNothing,
    );
  });

  testWidgets('unified header is one finite glass surface', (tester) async {
    PiliGlass.debugEnabledOverride = true;

    await tester.pumpWidget(
      const MaterialApp(
        home: Align(
          alignment: Alignment.topCenter,
          child: PiliGlassHeader(
            child: SizedBox(
              height: 96,
              child: Column(
                children: [
                  Text('搜索与操作'),
                  Text('统一标签栏'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(
      find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == 'LiquidGlassLens',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'primary unified header keeps controls below the system status bar',
    (tester) async {
      PiliGlass.debugEnabledOverride = true;
      const childKey = ValueKey('primary-header-controls');

      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(400, 800),
              viewPadding: EdgeInsets.only(top: 32),
            ),
            child: Align(
              alignment: Alignment.topCenter,
              child: PiliGlassHeader(
                primary: true,
                margin: EdgeInsets.zero,
                child: SizedBox(key: childKey, width: 200, height: 50),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(tester.getTopLeft(find.byKey(childKey)).dy, 32);
      expect(tester.getSize(find.byType(PiliGlassHeader)).height, 82);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('current style does not build a scroll-edge backdrop pass', (
    tester,
  ) async {
    PiliGlass.debugEnabledOverride = false;

    await tester.pumpWidget(
      const MaterialApp(
        home: PiliGlassScrollEdge(edge: PiliGlassEdge.top, height: 60),
      ),
    );

    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets(
    'liquid scroll padding inherits only vertical chrome by default',
    (
      tester,
    ) async {
      PiliGlass.debugEnabledOverride = true;
      EdgeInsets? resolved;

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(400, 800),
              viewPadding: EdgeInsets.only(bottom: 12),
            ),
            child: MainChromeInsets(
              insets: const EdgeInsets.fromLTRB(96, 112, 8, 104),
              child: Builder(
                builder: (context) {
                  resolved = MainChromeInsets.resolveScrollPadding(
                    context,
                    current: const EdgeInsets.only(bottom: 100),
                    liquidMinimum: const EdgeInsets.only(top: 7, bottom: 16),
                  );
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ),
      );

      expect(resolved, const EdgeInsets.fromLTRB(0, 112, 0, 104));
    },
  );

  testWidgets(
    'main chrome safe area reserves rail interactions only in liquid',
    (
      tester,
    ) async {
      const childKey = ValueKey('safe-main-content');

      Future<Rect> pump(bool liquid) async {
        PiliGlass.debugEnabledOverride = liquid;
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(liquid),
            home: const Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 400,
                height: 300,
                child: MainChromeInsets(
                  insets: EdgeInsets.only(left: 96, right: 8),
                  child: MainChromeSafeArea(
                    child: SizedBox.expand(key: childKey),
                  ),
                ),
              ),
            ),
          ),
        );
        return tester.getRect(find.byKey(childKey));
      }

      final currentRect = await pump(false);
      expect(currentRect.left, 0);
      expect(currentRect.width, 400);

      final liquidRect = await pump(true);
      expect(liquidRect.left, 96);
      expect(liquidRect.width, 296);
    },
  );

  testWidgets('overlay glass app bar keeps the body laid out and visible', (
    tester,
  ) async {
    PiliGlass.debugEnabledOverride = true;
    const bodyKey = ValueKey('settings-body');

    await tester.pumpWidget(
      const MaterialApp(
        home: SimpleScaffold(
          extendBodyBehindAppBar: true,
          appBar: PiliGlassAppBar(
            title: Text('设置'),
            bottomHeight: 46,
            bottom: Center(child: Text('搜索')),
          ),
          body: ColoredBox(
            key: bodyKey,
            color: Colors.blue,
            child: SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.getSize(find.byKey(bodyKey)), const Size(800, 600));
    expect(find.text('设置'), findsOneWidget);
    expect(find.text('搜索'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == 'LiquidGlassLens',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('selection state swaps inside one glass app bar lens', (
    tester,
  ) async {
    PiliGlass.debugEnabledOverride = true;

    await tester.pumpWidget(
      MaterialApp(
        home: SimpleScaffold(
          extendBodyBehindAppBar: true,
          appBar: PiliGlassSelectableAppBar(
            selecting: true,
            title: const Text('普通标题'),
            selectionTitle: const Text('已选: 2'),
            onCancel: () {},
            onSelectAll: () {},
            onRemove: () {},
            current: AppBar(title: const Text('当前风格')),
            bottomHeight: kTextTabBarHeight,
            bottom: const Text('统一标签栏'),
          ),
          body: const SizedBox.expand(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('已选: 2'), findsOneWidget);
    expect(find.text('统一标签栏'), findsOneWidget);
    expect(find.text('当前风格'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == 'LiquidGlassLens',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion disables chrome deformation duration', (
    tester,
  ) async {
    Duration? duration;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(
            builder: (context) {
              duration = PiliGlass.motionDuration(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    expect(duration, Duration.zero);
  });

  testWidgets('liquid navigation supports two through six labelled items', (
    tester,
  ) async {
    for (final count in <int>[2, 3, 4, 5, 6]) {
      var selected = 0;
      final callbacks = <int>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(disableAnimations: true),
              child: Align(
                alignment: Alignment.bottomCenter,
                child: PiliGlassBottomNavigation(
                  selectedIndex: selected,
                  onChanged: (value) {
                    selected = value;
                    callbacks.add(value);
                  },
                  items: List.generate(
                    count,
                    (index) => PiliGlassNavigationItem(
                      label: '入口$index',
                      iconBuilder: (_) => const Icon(Icons.circle_outlined),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      for (var index = 0; index < count; index++) {
        expect(find.text('入口$index'), findsOneWidget);
      }

      await tester.tap(find.text('入口0'));
      await tester.pump();
      expect(callbacks, <int>[0]);
      callbacks.clear();

      await tester.tap(find.text('入口${count - 1}'));
      await tester.pump();
      expect(selected, count - 1);
      expect(callbacks, <int>[count - 1]);
    }
  });

  testWidgets('liquid navigation keeps selected holds for pill dragging', (
    tester,
  ) async {
    final callbacks = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.bottomCenter,
          child: PiliGlassBottomNavigation(
            selectedIndex: 0,
            onChanged: callbacks.add,
            items: List.generate(
              3,
              (index) => PiliGlassNavigationItem(
                label: '入口$index',
                iconBuilder: (_) => const Icon(Icons.circle_outlined),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('入口0').first),
    );
    await tester.pump(const Duration(milliseconds: 120));
    await gesture.up();
    await tester.pump();

    expect(callbacks, isEmpty);
  });

  testWidgets('liquid navigation fits a window narrower than 220dp', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(200, 400),
            disableAnimations: true,
          ),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: PiliGlassBottomNavigation(
              selectedIndex: 0,
              onChanged: (_) {},
              items: List.generate(
                6,
                (index) => PiliGlassNavigationItem(
                  label: '窄入口$index',
                  iconBuilder: (_) => const Icon(Icons.circle_outlined),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    final tabBar = find.byWidgetPredicate(
      (widget) => widget.runtimeType.toString() == 'LiquidGlassTabBar',
    );
    final dynamic tabBarWidget = tester.widget(tabBar);
    expect(tabBarWidget.width as double, lessThanOrEqualTo(176));
  });

  testWidgets('overlay sidebar keeps the body full width and wins hit tests', (
    tester,
  ) async {
    var sideTaps = 0;
    var bodyTaps = 0;
    const bodyKey = ValueKey('body');
    const sideKey = ValueKey('side');

    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox(
          width: 400,
          height: 300,
          child: MainLayout(
            overlaySideBar: true,
            sideBar: SizedBox(
              key: sideKey,
              width: 80,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => sideTaps++,
              ),
            ),
            bottomNav: null,
            body: GestureDetector(
              key: bodyKey,
              behavior: HitTestBehavior.opaque,
              onTap: () => bodyTaps++,
            ),
          ),
        ),
      ),
    );

    final layoutRect = tester.getRect(find.byType(MainLayout));
    expect(tester.getSize(find.byKey(bodyKey)).width, layoutRect.width);
    expect(tester.getTopLeft(find.byKey(bodyKey)).dx, layoutRect.left);

    await tester.tapAt(layoutRect.topLeft + const Offset(20, 20));
    expect(sideTaps, 1);
    expect(bodyTaps, 0);
  });

  testWidgets('reserved sidebar mode still offsets the body', (tester) async {
    const bodyKey = ValueKey('reserved-body');
    await tester.pumpWidget(
      const MaterialApp(
        home: SizedBox(
          width: 400,
          height: 300,
          child: MainLayout(
            sideBar: SizedBox(width: 80),
            bottomNav: null,
            body: SizedBox(key: bodyKey),
          ),
        ),
      ),
    );

    final layoutRect = tester.getRect(find.byType(MainLayout));
    expect(tester.getSize(find.byKey(bodyKey)).width, layoutRect.width - 80);
    expect(tester.getTopLeft(find.byKey(bodyKey)).dx, layoutRect.left + 80);
  });

  testWidgets('main chrome insets are inherited', (tester) async {
    EdgeInsets? value;
    await tester.pumpWidget(
      MainChromeInsets(
        insets: const EdgeInsets.only(left: 92, bottom: 104),
        child: Builder(
          builder: (context) {
            value = MainChromeInsets.of(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(value, const EdgeInsets.only(left: 92, bottom: 104));
  });
}
