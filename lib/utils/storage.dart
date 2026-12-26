import 'dart:convert';
import 'dart:typed_data';

import 'package:PiliPlus/models/model_owner.dart';
import 'package:PiliPlus/models/user/danmaku_rule_adapter.dart';
import 'package:PiliPlus/models/user/danmaku_rule.dart';
import 'package:PiliPlus/models/user/info.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/accounts/account.dart';
import 'package:PiliPlus/utils/accounts/account_adapter.dart';
import 'package:PiliPlus/utils/accounts/account_type_adapter.dart';
import 'package:PiliPlus/utils/accounts/cookie_jar_adapter.dart';
import 'package:PiliPlus/utils/path_utils.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/set_int_adapter.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/utils/utils.dart';
import 'package:hive_ce/hive.dart';
import 'package:path/path.dart' as path;

abstract final class GStorage {
  static const _localCustomSettingsKey = '_piliLocalSettings';
  static const _upstreamNavigationBarCount = 3;

  static const exportableLocalCacheKeys = <String>[
    LocalCacheKey.historyPause,
    LocalCacheKey.blackMids,
    LocalCacheKey.dynamicsBlockedMids,
    LocalCacheKey.whitelistMids,
    LocalCacheKey.recommendBlockedMids,
    LocalCacheKey.replyBlockedMids,
    LocalCacheKey.danmakuFilterRules,
  ];
  static late final Box<UserInfoData> userInfo;
  static late final Box<dynamic> historyWord;
  static late final Box<dynamic> localCache;
  static late final Box<dynamic> setting;
  static late final Box<dynamic> video;
  static late final Box<int> watchProgress;
  static late final Box<Uint8List>? reply;

  static Future<void> init() async {
    Hive.init(path.join(appSupportDirPath, 'hive'));
    regAdapter();

    await Future.wait([
      // 登录用户信息
      Hive.openBox<UserInfoData>(
        'userInfo',
        compactionStrategy: (int entries, int deletedEntries) {
          return deletedEntries > 2;
        },
      ).then((res) => userInfo = res),
      // 本地缓存
      Hive.openBox(
        'localCache',
        compactionStrategy: (int entries, int deletedEntries) {
          return deletedEntries > 4;
        },
      ).then((res) => localCache = res),
      // 设置
      Hive.openBox('setting').then((res) => setting = res),
      // 搜索历史
      Hive.openBox(
        'historyWord',
        compactionStrategy: (int entries, int deletedEntries) {
          return deletedEntries > 10;
        },
      ).then((res) => historyWord = res),
      // 视频设置
      Hive.openBox('video').then((res) => video = res),
      Accounts.init(),
      Hive.openBox<int>(
        'watchProgress',
        keyComparator: _intStrDescKeyComparator,
        compactionStrategy: (entries, deletedEntries) {
          return deletedEntries > 4;
        },
      ).then((res) => watchProgress = res),
    ]);

    for (final account in Accounts.account.values) {
      account
        ..cookieJar.setBuvid3()
        ..refreshTokenIfNeeded();
    }

    if (Pref.saveReply) {
      reply = await Hive.openBox<Uint8List>(
        'reply',
        keyComparator: _intStrDescKeyComparator,
        compactionStrategy: (entries, deletedEntries) {
          return deletedEntries > 10;
        },
      );
    } else {
      reply = null;
    }
  }

  static String exportAllSettings() {
    final settingData = Map<dynamic, dynamic>.from(setting.toMap());
    final localCustomSettings = <String, dynamic>{};

    final localCacheData = <String, dynamic>{};
    final navBarSort = settingData[SettingBoxKey.navBarSort];
    if (navBarSort is List) {
      localCustomSettings[SettingBoxKey.navBarSort] = navBarSort;
      settingData[SettingBoxKey.navBarSort] = navBarSort
          .whereType<int>()
          .where((index) => index >= 0 && index < _upstreamNavigationBarCount)
          .toList();
    }

    final defaultHomePage = settingData[SettingBoxKey.defaultHomePage];
    if (defaultHomePage != null) {
      localCustomSettings[SettingBoxKey.defaultHomePage] = defaultHomePage;
      if (defaultHomePage is! int ||
          defaultHomePage < 0 ||
          defaultHomePage >= _upstreamNavigationBarCount) {
        settingData[SettingBoxKey.defaultHomePage] = 0;
      }
    }

    for (final key in exportableLocalCacheKeys) {
      if (localCache.containsKey(key)) {
        localCacheData[key] = _encodeLocalCacheValue(key, localCache.get(key));
      }
    }

    return Utils.jsonEncoder.convert({
      setting.name: settingData,
      video.name: video.toMap(),
      if (localCustomSettings.isNotEmpty)
        _localCustomSettingsKey: localCustomSettings,
      if (localCacheData.isNotEmpty) localCache.name: localCacheData,
    });
  }

  static Future<void> importAllSettings(String data) =>
      importAllJsonSettings(jsonDecode(data));

  static Future<List<void>> importAllJsonSettings(
    Map<String, dynamic> map,
  ) {
    final settingData = Map<dynamic, dynamic>.from(
      map[setting.name] as Map,
    );
    if (map[_localCustomSettingsKey] case final Map localCustomSettings) {
      settingData.addAll(localCustomSettings);
    }
    final videoData = Map<dynamic, dynamic>.from(map[video.name] as Map);
    final localCacheData = _decodeLocalCacheData(map[localCache.name]);
    return Future.wait([
      setting.clear().whenComplete(() => setting.putAll(settingData)),
      video.clear().whenComplete(() => video.putAll(videoData)),
      if (localCacheData.isNotEmpty) localCache.putAll(localCacheData),
    ]);
  }

  static Map<String, dynamic> _decodeLocalCacheData(Object? rawData) {
    if (rawData is! Map) return const <String, dynamic>{};

    final data = <String, dynamic>{};
    for (final key in exportableLocalCacheKeys) {
      if (!rawData.containsKey(key)) continue;
      try {
        final decoded = _decodeLocalCacheValue(key, rawData[key]);
        if (decoded != null) data[key] = decoded;
      } catch (_) {}
    }
    return data;
  }

  static dynamic _encodeLocalCacheValue(String key, dynamic value) {
    return switch (key) {
      LocalCacheKey.blackMids || LocalCacheKey.dynamicsBlockedMids =>
        value is Set ? value.toList() : value,
      LocalCacheKey.whitelistMids ||
      LocalCacheKey.recommendBlockedMids ||
      LocalCacheKey.replyBlockedMids =>
        value is Map ? value.map((k, v) => MapEntry(k.toString(), v)) : value,
      LocalCacheKey.danmakuFilterRules =>
        value is RuleFilter
            ? <String, dynamic>{
                'dmFilterString': value.dmFilterString,
                'dmRegExp': value.dmRegExp.map((e) => e.pattern).toList(),
                'dmUid': value.dmUid.toList(),
              }
            : value,
      _ => value,
    };
  }

  static dynamic _decodeLocalCacheValue(String key, dynamic value) {
    return switch (key) {
      LocalCacheKey.historyPause => value is bool ? value : null,
      LocalCacheKey.blackMids || LocalCacheKey.dynamicsBlockedMids =>
        value is List
            ? value
                  .whereType<num>()
                  .where((element) => element == element.toInt())
                  .map((element) => element.toInt())
                  .toSet()
            : null,
      LocalCacheKey.whitelistMids ||
      LocalCacheKey.recommendBlockedMids ||
      LocalCacheKey.replyBlockedMids =>
        value is Map
            ? value.map(
                (k, v) => MapEntry(k.toString(), v is String ? v : '$v'),
              )
            : null,
      LocalCacheKey.danmakuFilterRules =>
        value is Map
            ? RuleFilter(
                (value['dmFilterString'] as List? ?? const <dynamic>[])
                    .whereType<String>()
                    .toList(),
                (value['dmRegExp'] as List? ?? const <dynamic>[])
                    .whereType<String>()
                    .map((pattern) => RegExp(pattern, caseSensitive: false))
                    .toList(),
                (value['dmUid'] as List? ?? const <dynamic>[])
                    .whereType<String>()
                    .toSet(),
              )
            : null,
      _ => null,
    };
  }

  static void regAdapter() {
    Hive
      ..registerAdapter(OwnerAdapter())
      ..registerAdapter(UserInfoDataAdapter())
      ..registerAdapter(LevelInfoAdapter())
      ..registerAdapter(BiliCookieJarAdapter())
      ..registerAdapter(LoginAccountAdapter())
      ..registerAdapter(AccountTypeAdapter())
      ..registerAdapter(SetIntAdapter())
      ..registerAdapter(RuleFilterAdapter());
  }

  static Future<List<void>> compact() {
    return Future.wait([
      userInfo.compact(),
      historyWord.compact(),
      localCache.compact(),
      setting.compact(),
      video.compact(),
      Accounts.account.compact(),
      watchProgress.compact(),
      ?reply?.compact(),
    ]);
  }

  static Future<List<void>> close() {
    return Future.wait([
      userInfo.close(),
      historyWord.close(),
      localCache.close(),
      setting.close(),
      video.close(),
      Accounts.account.close(),
      watchProgress.close(),
      ?reply?.close(),
    ]);
  }

  static Future<List<void>> clear() {
    return Future.wait([
      userInfo.clear(),
      historyWord.clear(),
      localCache.clear(),
      setting.clear(),
      video.clear(),
      Accounts.clear(),
      watchProgress.clear(),
      ?reply?.clear(),
    ]);
  }

  static int _intStrDescKeyComparator(dynamic k1, dynamic k2) {
    if (k1 is int) {
      if (k2 is int) {
        return k2.compareTo(k1);
      } else {
        return -1;
      }
    } else if (k2 is String) {
      final lenCompare = k2.length.compareTo((k1 as String).length);
      if (lenCompare == 0) {
        return k2.compareTo(k1);
      } else {
        return lenCompare;
      }
    } else {
      return 1;
    }
  }
}
