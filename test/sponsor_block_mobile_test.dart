import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:PiliPlus/pages/sponsor_block/skip_settings.dart';
import 'package:PiliPlus/pages/sponsor_block/block_mixin.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/models/common/sponsor_block/action_type.dart';
import 'package:PiliPlus/models/common/sponsor_block/segment_model.dart';
import 'package:PiliPlus/models/common/sponsor_block/segment_type.dart';
import 'package:PiliPlus/models/common/sponsor_block/skip_type.dart';
import 'package:PiliPlus/models_new/sponsor_block/segment_item.dart';
import 'package:PiliPlus/pages/sponsor_block/skip_engine.dart';
import 'package:PiliPlus/pages/sponsor_block/skip_options.dart';
import 'package:PiliPlus/http/sponsor_block.dart';
import 'package:PiliPlus/http/sponsor_block_label.dart';

SegmentModel seg(
  int a,
  int b, {
  ActionType action = ActionType.skip,
  SkipType policy = SkipType.alwaysSkip,
}) => SegmentModel(
  uuid: '$a-$b',
  segmentType: SegmentType.sponsor,
  action: action,
  skipType: policy,
  segment: (a, b),
);

class _Config with BlockConfigMixin {}

void main() {
  setUpAll(() async {
    GStorage.setting = await Hive.openBox('skiptest', bytes: Uint8List(0));
  });
  tearDownAll(() => GStorage.setting.close());
  test('old category indices and colors survive appended categories', () async {
    await GStorage.setting.putAll({
      'blockSettings': [0, 2],
      'blockColor': ['112233'],
      'blockLimit': 0.5,
    });
    expect(Pref.blockSettings.first.second, SkipType.alwaysSkip);
    expect(Pref.blockSettings[1].second, SkipType.skipManually);
    expect(Pref.blockSettings.last.second, SkipType.skipOnce);
    expect(Pref.blockColor.first.toARGB32(), 0xff112233);
    expect(Pref.blockColor.last, SegmentType.aigc.color);
    final short = SegmentItemModel.fromJson({
      'UUID': 'short',
      'category': 'sponsor',
      'actionType': 'mute',
      'segment': [1.1, 1.2],
    });
    final result = SegmentModel.fromItemModel(short, _Config());
    expect(result.action, ActionType.mute);
    expect(result.skipType, SkipType.showOnly);
  });
  test(
    'public sponsor interval in BV1Yo3sz6EbG uses millisecond boundaries',
    () {
      final s = SegmentItemModel.fromJson({
        'UUID': 'sample',
        'category': 'sponsor',
        'actionType': 'skip',
        'segment': [30, 45.979],
        'videoDuration': 141.233,
        'cid': '30808542485',
      });
      final engine = SkipEngine()
        ..index([SegmentModel.fromItemModel(s, _Config())]);
      expect(engine.tick(29999), isNull);
      expect(engine.tick(30000)?.end, 45979);
      expect(engine.saved(141233), 15979);
    },
  );
  testWidgets('phone and tablet skip settings retain user toggles', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(360, 740));
    await tester.pumpWidget(const MaterialApp(home: SkipSettings()));
    await tester.tap(find.text('以倍速播放代替跳过'));
    await tester.pumpAndSettle();
    expect(SkipOptions.read().enabled('speed'), isTrue);
    expect(find.textContaining('播放倍速'), findsOneWidget);
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
  test('regular full label wins over group label', () {
    expect(
      SponsorBlockLabelService.parseFullSegmentList([
        {'category': 'aigc_script', 'actionType': 'full'},
        {'category': 'exclusive_access', 'actionType': 'full'},
      ]),
      SegmentType.exclusive_access,
    );
  });
  test('short intervals, overlap, adjacency, effective duration', () {
    final e = SkipEngine()
      ..index([
        seg(210, 320),
        seg(300, 700),
        seg(700, 750),
        seg(400, 450),
        seg(820, 890, policy: SkipType.showOnly),
      ]);
    expect(e.tick(209), isNull);
    expect(e.tick(210)?.end, 750);
    expect(e.tick(750), isNull);
    expect(e.saved(1000), 540);
    expect(e.saved(500), 290);
  });
  test('undo suppresses group until exit', () {
    final e = SkipEngine()..index([seg(100, 250), seg(240, 500)]);
    final j = e.tick(130)!;
    e.undo(j);
    expect(e.tick(130), isNull);
    expect(e.tick(300), isNull);
    e.tick(510);
    expect(e.tick(150)?.end, 500);
  });
  test('manual seek and once per session', () {
    final e = SkipEngine()..index([seg(0, 500, policy: SkipType.skipOnce)]);
    expect(e.tick(120, seek: true), isNull);
    expect(e.notice, isNotNull);
    e
      ..tick(600)
      ..skipOnSeek = true;
    expect(e.tick(120, seek: true)?.end, 500);
    e.tick(600);
    expect(e.tick(20), isNull);
  });
  test('manual prompt, warning, labels and points do not seek', () {
    final e = SkipEngine()
      ..advance = 100
      ..index([
        seg(500, 700),
        seg(0, 400, policy: SkipType.skipManually),
        seg(0, 800, action: ActionType.full),
        seg(0, 0, action: ActionType.poi),
      ]);
    expect(e.tick(20), isNull);
    expect(e.notice, isNotNull);
    e.tick(21);
    expect(e.notice, isNull);
    e.tick(410);
    expect(e.warning, isNotNull);
    e.tick(430);
    expect(e.warning, isNull);
  });
  test('temporary mute and speed preserve manual change', () {
    final e = SkipEngine()
      ..speed = true
      ..index([
        seg(100, 300),
        seg(200, 400, action: ActionType.mute, policy: SkipType.skipOnce),
      ]);
    expect(e.tick(210), isNull);
    expect(e.fast && e.mute, isTrue);
    e.tick(301);
    expect(e.fast, isFalse);
    expect(e.mute, isTrue);
    e.tick(400);
    expect(e.mute, isFalse);
    final v = TemporaryValue();
    expect(v.update(80, 0), 0);
    expect(v.update(0, null), 80);
    expect(v.update(1.5, 2), 2);
    expect(v.update(1.25, null), isNull);
    expect(v.update(1.25, 2), 2);
    expect(v.update(2, null), 1.25);
  });
  test('default settings, UID exemptions and intro merging', () {
    final opt = SkipOptions({});
    expect(opt.enabled('auto'), isFalse);
    expect(opt.number('rate', 2), 2);
    opt.data['uploaders'] = {'123': -1, '999': 1.5};
    final e = SkipEngine()
      ..exempt = opt.exempt('123')
      ..index([seg(0, opt.intro('999')), seg(1000, 3000)]);
    expect(e.tick(0), isNull);
    expect(e.saved(5000), 0);
    e.exempt = false;
    expect(e.tick(10)?.end, 3000);
  });
  test(
    'danmaku absolute, offset, malformed, backwards and beyond duration',
    () {
      final opt = SkipOptions({});
      expect(opt.target('空降 01：15', 1000, 90000), 75000);
      expect(opt.target('右滑3下', 1000, 90000), 16000);
      expect(opt.target('快进10秒', 1000, 90000), 11000);
      expect(opt.target('0:01', 2000, 90000), isNull);
      expect(opt.target('1:30', 1000, 90000), isNull);
      expect(opt.target('广告', 1000, 90000), isNull);
      expect(SkipOptions({'pattern': '['}).target('右2', 0, 90000), isNull);
    },
  );
  test('network seconds to offline milliseconds, AIGC raw IDs and POI', () {
    for (final sub in ['voiceover', 'script', 'video', 'overall']) {
      final s = SegmentItemModel.fromJson({
        'category': 'aigc_$sub',
        'cid': 123,
        'segment': [0, 0],
        'actionType': 'full',
        'UUID': 'abc',
      });
      expect(s.category, 'aigc');
      expect(
        SegmentItemModel.fromCache([s.toJson()])!.first.rawCategory,
        'aigc_$sub',
      );
    }
    final s = SegmentItemModel.fromJson({
      'category': 'poi_highlight',
      'segment': [1.234],
      'actionType': 'poi',
      'UUID': 'poi',
    });
    expect(SegmentItemModel.fromCache([s.toJson()])!.first.segment, [
      1234,
      1234,
    ]);
  });
  test('eligibleCategoryVotes filters by actionType and excludes aigc', () {
    expect(
      BlockMixin.eligibleCategoryVotes(seg(0, 0, action: ActionType.full)),
      isEmpty,
    );
    final poi = BlockMixin.eligibleCategoryVotes(
      seg(1000, 1000, action: ActionType.poi),
    );
    expect(poi, [SegmentType.poi_highlight]);
    final skip = BlockMixin.eligibleCategoryVotes(
      seg(0, 5000, action: ActionType.skip),
    );
    expect(skip.length, greaterThan(1));
    expect(skip, isNot(contains(SegmentType.aigc)));
    final mute = BlockMixin.eligibleCategoryVotes(
      seg(0, 5000, action: ActionType.mute),
    );
    expect(mute.length, greaterThan(1));
    expect(mute, isNot(contains(SegmentType.aigc)));
  });
  test('parseMirrorNodes filters offline, normalizes, deduplicates and orders primaries first', () {
    final parsed = SponsorBlock.parseMirrorNodes({
      'nodes': [
        {
          'url': 'https://mirror.example/',
          'name': 'Mirror A',
          'type': 'mirror',
          'online': true,
          'ready': true,
        },
        {
          'url': 'https://offline.example',
          'type': 'mirror',
          'online': false,
          'ready': true,
        },
        {
          'url': 'https://unready.example',
          'type': 'primary',
          'online': true,
          'ready': false,
        },
        {
          'url': 'https://mirror.example',
          'name': 'Promoted Primary',
          'type': 'primary',
          'online': true,
          'ready': true,
        },
        {
          'url': 'https://user:pass@bad.example',
          'type': 'mirror',
          'online': true,
          'ready': true,
        },
        {
          'url': 'https://bad.example/api?x=1',
          'type': 'mirror',
          'online': true,
          'ready': true,
        },
        {
          'url': 'https://backup.example///',
          'name': 'Mirror B',
          'type': 'mirror',
          'online': true,
          'ready': true,
        },
      ],
    });
    expect(parsed.map((n) => n.url).toList(), [
      'https://mirror.example',
      'https://backup.example',
    ]);
    expect(parsed.first.isPrimary, isTrue);
    expect(parsed.last.isPrimary, isFalse);
  });
}
