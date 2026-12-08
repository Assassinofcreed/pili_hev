import 'package:PiliPlus/common/constants.dart';
import 'package:PiliPlus/http/api.dart';
import 'package:PiliPlus/http/dynamics.dart';
import 'package:PiliPlus/http/init.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/member.dart';
import 'package:PiliPlus/models/common/dynamic/dynamics_type.dart';
import 'package:PiliPlus/models/dynamics/result.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';

void main() {
  final settings = _MemoryBox();
  final requests = <RequestOptions>[];
  final responses = <Map<String, dynamic>>[];

  setUpAll(() async {
    GStorage.setting = settings;
    GStorage.localCache = _MemoryBox();
    await GStorage.localCache.put(
      LocalCacheKey.timeStamp,
      DateTime.now().millisecondsSinceEpoch,
    );
    await GStorage.localCache.put(
      LocalCacheKey.mixinKey,
      '01234567890123456789012345678901',
    );
    Request();
    Request.dio.interceptors
      ..clear()
      ..add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            if (options.path == '/x/frontend/finger/spi') {
              handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 200,
                  data: {
                    'code': 0,
                    'data': {'b_3': 'test-buvid3', 'b_4': 'test-buvid4'},
                  },
                ),
              );
              return;
            }
            requests.add(options);
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: responses.removeAt(0),
              ),
            );
          },
        ),
      );
  });

  setUp(() {
    settings._values.clear();
    requests.clear();
    responses.clear();
    DynamicsDataModel.enableFilter = false;
    DynamicsDataModel.antiGoodsDyn = false;
  });

  tearDownAll(() => Request.dio.close(force: true));

  test('defaults to enabled and reads subsequent preference changes', () async {
    expect(Pref.hideUpowerExclusiveDyn, isTrue);
    await GStorage.setting.put(SettingBoxKey.hideUpowerExclusiveDyn, false);
    expect(Pref.hideUpowerExclusiveDyn, isFalse);
    await GStorage.setting.put(SettingBoxKey.hideUpowerExclusiveDyn, true);
    expect(Pref.hideUpowerExclusiveDyn, isTrue);
  });

  for (final kind in ['archive', 'ugc_season', 'pgc', 'courses']) {
    test('filters the exclusive badge on $kind video cards', () {
      final page = DynamicsDataModel.fromJson(
        _page([
          _video('exclusive', badge: '充电专属', kind: kind),
          _video('normal', kind: kind),
        ])['data'],
        filterUpowerExclusive: true,
      );
      expect(page.items!.map((item) => item.idStr), ['normal']);
    });
  }

  test('removes entire forwards including nested originals', () {
    final page = DynamicsDataModel.fromJson(
      _page([
        _forward('forward', _video('exclusive', badge: '充电专属')),
        _forward(
          'nested',
          _forward('inner', _video('exclusive', badge: '充电专属')),
        ),
        _forward('normal-forward', _video('normal')),
      ])['data'],
      filterUpowerExclusive: true,
    );
    expect(page.items!.map((item) => item.idStr), ['normal-forward']);
  });

  test('preserves ordinary posts mentioning charging and other badges', () {
    final page = DynamicsDataModel.fromJson(
      _page([
        _video('title', title: '聊聊充电专属视频'),
        _video('badge', badge: '会员专享'),
        {
          'id_str': 'text',
          'type': 'DYNAMIC_TYPE_WORD',
          'modules': {
            'module_dynamic': {
              'desc': {'text': '充电专属'},
            },
          },
        },
        {'id_str': 'missing-modules'},
      ])['data'],
      filterUpowerExclusive: true,
    );
    expect(page.items!.map((item) => item.idStr), [
      'title',
      'badge',
      'text',
      'missing-modules',
    ]);
  });

  for (final type in DynamicsTabType.values) {
    test(
      'enables filtering only through the ${type.name} feed request',
      () async {
        responses.add(
          _page([
            _video('exclusive', badge: '充电专属'),
            _video('normal'),
          ]),
        );
        final result = await DynamicsHttp.followDynamic(
          type: type,
          hostMid: 123,
        );
        expect(result, isA<Success<DynamicsDataModel>>());
        expect(result.data.items!.map((item) => item.idStr), ['normal']);
        expect(requests, hasLength(1));
        expect(requests.single.path, Api.followDynamic);
        expect(requests.single.method, 'GET');
        expect(
          requests.single.queryParameters,
          containsPair(
            type == DynamicsTabType.up ? 'host_mid' : 'type',
            type == DynamicsTabType.up ? 123 : type.name,
          ),
        );
      },
    );
  }

  test(
    'disabling the preference restores videos on the next request',
    () async {
      for (final enabled in [true, false, true]) {
        await GStorage.setting.put(
          SettingBoxKey.hideUpowerExclusiveDyn,
          enabled,
        );
        responses.add(
          _page([
            _video('exclusive', badge: '充电专属'),
            _video('normal'),
          ]),
        );
        final result = await DynamicsHttp.followDynamic();
        expect(
          result.data.items!.map((item) => item.idStr),
          enabled ? ['normal'] : ['exclusive', 'normal'],
        );
      }
    },
  );

  test('skips consecutive filtered pages and preserves UP scope', () async {
    responses.addAll([
      _page([_video('one', badge: '充电专属')], offset: 'next-1'),
      _page([_video('two', badge: '充电专属')], offset: 'next-2'),
      _page([_video('normal')], offset: 'next-3'),
    ]);
    final result = await DynamicsHttp.followDynamic(
      type: DynamicsTabType.up,
      hostMid: 123,
    );
    expect(result.data.items!.map((item) => item.idStr), ['normal']);
    expect(result.data.offset, 'next-3');
    expect(requests.map((r) => r.queryParameters['offset']), [
      null,
      'next-1',
      'next-2',
    ]);
    for (final request in requests) {
      expect(request.queryParameters['host_mid'], 123);
      expect(request.path, Api.followDynamic);
    }
  });

  test(
    'keeps existing keyword, goods and author filters across pages',
    () async {
      DynamicsDataModel.enableFilter = true;
      DynamicsDataModel.banWordForDyn = RegExp('blocked title');
      DynamicsDataModel.antiGoodsDyn = true;
      final goods = _video('goods');
      (goods['modules']['module_dynamic'] as Map)['additional'] = {
        'type': 'ADDITIONAL_TYPE_GOODS',
      };
      responses.addAll([
        _page([_video('exclusive', badge: '充电专属')], offset: 'next'),
        _page([
          _video('keyword', title: 'blocked title'),
          goods,
          _video('banned', mid: 42),
          _video('normal', mid: 123),
        ]),
      ]);
      final result = await DynamicsHttp.followDynamic(tempBannedList: {42});
      expect(result.data.items!.map((item) => item.idStr), ['normal']);
    },
  );

  test('returns an empty success when the final page is filtered', () async {
    responses.add(
      _page([_video('exclusive', badge: '充电专属')], hasMore: false),
    );
    final result = await DynamicsHttp.followDynamic();
    expect(result, isA<Success<DynamicsDataModel>>());
    expect(result.data.items, isEmpty);
    expect(result.data.hasMore, isFalse);
    expect(requests, hasLength(1));
  });

  test(
    'preserves a business failure encountered after a filtered page',
    () async {
      responses.addAll([
        _page([_video('exclusive', badge: '充电专属')]),
        {'code': -101, 'message': '账号未登录'},
      ]);
      expect(await DynamicsHttp.followDynamic(), const Error('账号未登录'));
    },
  );

  test('rejects cyclic offsets instead of requesting forever', () async {
    responses.addAll([
      _page([_video('one', badge: '充电专属')], offset: 'a'),
      _page([_video('two', badge: '充电专属')], offset: 'b'),
      _page([_video('three', badge: '充电专属')], offset: 'a'),
    ]);
    expect(
      await DynamicsHttp.followDynamic(),
      const Error('动态分页未推进，请刷新重试'),
    );
    expect(requests, hasLength(3));
  });

  for (final offset in [null, '']) {
    test('rejects a missing continuation offset ($offset)', () async {
      responses.add(
        _page([_video('exclusive', badge: '充电专属')], offset: offset),
      );
      expect(
        await DynamicsHttp.followDynamic(),
        const Error('动态分页未推进，请刷新重试'),
      );
      expect(requests, hasLength(1));
    });
  }

  test('personal-space dynamics and search retain exclusive videos', () async {
    final posts = [_video('exclusive', badge: '充电专属')];
    responses.addAll([
      _page(posts),
      _page(posts),
    ]);
    final space = await MemberHttp.memberDynamic(mid: 123);
    final search = await MemberHttp.dynSearch(
      pn: 1,
      mid: 123,
      offset: '',
      keyword: 'video',
    );
    expect(space.data.items!.single.idStr, 'exclusive');
    expect(search.data.items!.single.idStr, 'exclusive');
    expect(requests.map((request) => request.path), [
      Api.memberDynamic,
      Api.dynSearch,
    ]);
  });

  test('direct dynamic details retain the exclusive video', () async {
    responses.add({
      'code': 0,
      'data': {'item': _video('exclusive', badge: '充电专属')},
    });
    final result = await DynamicsHttp.dynamicDetail(id: 'exclusive');
    expect(result.data.idStr, 'exclusive');
    expect(
      result.data.modules.moduleDynamic!.major!.archive!.badge!.text,
      '充电专属',
    );
    expect(requests.single.path, Api.dynamicDetail);
    expect(
      requests.single.queryParameters['features'],
      Constants.dynDetailFeatures,
    );
  });
}

Map<String, dynamic> _video(
  String id, {
  String? badge,
  String title = 'video',
  String kind = 'archive',
  int mid = 123,
}) => {
  'id_str': id,
  'type': 'DYNAMIC_TYPE_AV',
  'modules': {
    'module_author': {'mid': mid},
    'module_dynamic': {
      'major': {
        'type': 'MAJOR_TYPE_${kind.toUpperCase()}',
        kind: {
          'title': title,
          if (badge != null) 'badge': {'text': badge},
        },
      },
    },
  },
};

Map<String, dynamic> _forward(String id, Map<String, dynamic> original) => {
  'id_str': id,
  'type': 'DYNAMIC_TYPE_FORWARD',
  'orig': original,
};

Map<String, dynamic> _page(
  List<Map<String, dynamic>> items, {
  String? offset = 'next',
  bool hasMore = true,
}) => {
  'code': 0,
  'data': {'items': items, 'offset': offset, 'has_more': hasMore},
};

class _MemoryBox implements Box<dynamic> {
  final _values = <dynamic, dynamic>{};

  @override
  dynamic get(dynamic key, {dynamic defaultValue}) =>
      _values[key] ?? defaultValue;

  @override
  Future<void> put(dynamic key, dynamic value) async => _values[key] = value;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
