import 'package:PiliPlus/models/common/setting_type.dart';
import 'package:PiliPlus/pages/setting/common_setting.dart';
import 'package:PiliPlus/pages/setting/models/model.dart';
import 'package:PiliPlus/pages/settings_search/view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('settings search filtering', () {
    const results = [
      SettingsSearchResult(
        settingType: SettingType.videoSetting,
        itemIndex: 2,
        title: '硬件解码',
        subtitle: '使用 GPU 解码视频',
      ),
      SettingsSearchResult(
        settingType: SettingType.styleSetting,
        itemIndex: 4,
        title: '主题模式',
        subtitle: '跟随系统',
      ),
    ];

    test('matches titles and subtitles without losing target metadata', () {
      final titleMatch = filterSettingsSearchResults(results, '硬件');
      final subtitleMatch = filterSettingsSearchResults(results, 'gpu');

      expect(titleMatch, hasLength(1));
      expect(titleMatch.single.settingType, SettingType.videoSetting);
      expect(titleMatch.single.itemIndex, 2);
      expect(subtitleMatch, hasLength(1));
      expect(subtitleMatch.single.title, '硬件解码');
    });

    test('returns no results for an empty query', () {
      expect(filterSettingsSearchResults(results, ''), isEmpty);
    });
  });

  testWidgets('result tile renders text only and invokes navigation callback', (
    tester,
  ) async {
    var tapped = false;
    const result = SettingsSearchResult(
      settingType: SettingType.playSetting,
      itemIndex: 3,
      title: '自动播放',
      subtitle: '进入视频后自动开始播放',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: SettingsSearchResultTile(
            result: result,
            onTap: () => tapped = true,
          ),
        ),
      ),
    );

    expect(find.text('自动播放'), findsOneWidget);
    expect(find.text('进入视频后自动开始播放'), findsOneWidget);
    expect(find.byType(Switch), findsNothing);
    expect(find.byType(PopupMenuButton<Object?>), findsNothing);
    expect(find.byType(Icon), findsNothing);

    await tester.tap(find.text('自动播放'));
    expect(tapped, isTrue);
  });

  testWidgets('dynamic GetPage route returns a typed search result safely', (
    tester,
  ) async {
    SettingsSearchResult? selected;

    await tester.pumpWidget(
      GetMaterialApp(
        getPages: [
          GetPage(
            name: '/settingsSearchResultTest',
            page: () => const _SettingsSearchResultPage(),
          ),
        ],
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              final Object? result = await Get.toNamed(
                '/settingsSearchResultTest',
              );
              if (result is SettingsSearchResult) selected = result;
            },
            child: const Text('open'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('choose'), findsOneWidget);

    await tester.tap(find.text('choose'));
    await tester.pumpAndSettle();

    expect(selected?.settingType, SettingType.playSetting);
    expect(selected?.itemIndex, 3);
    expect(selected?.title, '自动播放');
  });

  test('focus index falls back to the matching title after list changes', () {
    const settings = <SettingsModel>[
      NormalModel(title: '第一项'),
      NormalModel(title: '目标项'),
      NormalModel(title: '最后一项'),
    ];

    expect(resolveSettingsFocusIndex(settings, 1, '目标项'), 1);
    expect(resolveSettingsFocusIndex(settings, 0, '目标项'), 1);
    expect(resolveSettingsFocusIndex(settings, 20, '不存在'), isNull);
    expect(resolveSettingsFocusIndex(settings, null, null), isNull);
  });

  testWidgets('focused category mounts and scrolls to an offscreen setting', (
    tester,
  ) async {
    final targetKey = GlobalKey();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: buildSettingsCategoryList(
            settingType: SettingType.extraSetting,
            padding: EdgeInsets.zero,
            itemCount: 30,
            focusedIndex: 18,
            focusRequestId: 1,
            itemBuilder: (context, index) => SizedBox(
              key: index == 18 ? targetKey : null,
              height: 48,
              child: Text('setting $index'),
            ),
          ),
        ),
      ),
    );

    final targetContext = targetKey.currentContext;
    expect(targetContext, isNotNull);
    final scrollViewRect = tester.getRect(find.byType(SingleChildScrollView));
    expect(
      tester.getRect(find.byKey(targetKey)).top,
      greaterThan(scrollViewRect.bottom),
    );

    await Scrollable.ensureVisible(
      targetContext!,
      alignment: 0.5,
      duration: Duration.zero,
    );
    await tester.pumpAndSettle();

    final targetRect = tester.getRect(find.byKey(targetKey));
    expect(targetRect.top, greaterThanOrEqualTo(scrollViewRect.top));
    expect(targetRect.bottom, lessThanOrEqualTo(scrollViewRect.bottom));
    expect(targetRect.center.dy, closeTo(scrollViewRect.center.dy, 1));
  });
}

class _SettingsSearchResultPage extends StatelessWidget {
  const _SettingsSearchResultPage();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: TextButton(
      onPressed: () => Get.back(
        result: const SettingsSearchResult(
          settingType: SettingType.playSetting,
          itemIndex: 3,
          title: '自动播放',
        ),
      ),
      child: const Text('choose'),
    ),
  );
}
