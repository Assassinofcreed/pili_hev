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

  testWidgets('liquid navigation supports two through six labelled items', (
    tester,
  ) async {
    for (final count in <int>[2, 3, 4, 5, 6]) {
      var selected = 0;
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
                  onChanged: (value) => selected = value,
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
      await tester.tap(find.text('入口${count - 1}'));
      expect(selected, count - 1);
    }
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
