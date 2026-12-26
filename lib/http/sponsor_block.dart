import 'dart:convert' show jsonEncode;

import 'package:PiliPlus/pages/sponsor_block/skip_options.dart';

import 'package:PiliPlus/build_config.dart';
import 'package:PiliPlus/common/constants.dart';
import 'package:PiliPlus/http/constants.dart';
import 'package:PiliPlus/http/init.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/sponsor_block_api.dart';
import 'package:PiliPlus/models/common/sponsor_block/post_segment_model.dart';
import 'package:PiliPlus/models/common/sponsor_block/segment_type.dart';
import 'package:PiliPlus/models_new/sponsor_block/segment_item.dart';
import 'package:PiliPlus/models_new/sponsor_block/user_info.dart';
import 'package:PiliPlus/utils/accounts/account.dart' show NoAccount;
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;

/// https://github.com/hanydd/BilibiliSponsorBlock/wiki/API
abstract final class SponsorBlock {
  static String get blockServer => _blockServer;
  static Options get options => _options;

  static String get _blockServer => Pref.blockServer;

  static final _options = Options(
    followRedirects: true,
    extra: const {'account': NoAccount()},
    // https://github.com/hanydd/BilibiliSponsorBlock/wiki/API#1-%E5%85%AC%E7%94%A8%E5%8F%82%E6%95%B0
    headers: kDebugMode
        ? null
        : {
            'origin': Constants.appName,
            'x-ext-version': BuildConfig.versionName,
          },
    validateStatus: (status) => true,
  );

  static Error _getErrMsg(Response res) {
    String statusMessage = switch (res.statusCode) {
      200 => '意料之外的响应',
      400 => '参数错误',
      403 => '被自动审核机制拒绝',
      404 => '未找到数据',
      405 => '重复投票',
      409 => '重复提交',
      429 => '提交太快（触发速率控制）',
      500 => '服务器无法获取信息',
      -1 => res.data['message'].toString(), // DioException
      _ => res.statusMessage ?? res.statusCode.toString(),
    };
    if (res.statusCode != null && res.statusCode != -1) {
      final data = res.data;
      if (res.statusCode == 200 ||
          (data is String && data.isNotEmpty && data.length < 200)) {
        statusMessage = '$statusMessage：$data';
      }
    }
    return Error(statusMessage, code: res.statusCode);
  }

  static String _api(String api) => '$_blockServer/api/$api';

  static Future<Response> _get(
    String api, {
    Map<String, dynamic>? queryParameters,
  }) => Request().get(
    _api(api),
    queryParameters: queryParameters,
    options: _options,
  );

  static Future<Response> _post(
    String api, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) => Request().post(
    _api(api),
    data: data,
    queryParameters: queryParameters,
    options: _options,
  );

  static String? _normalizeServerUrl(String raw) {
    final trimmed = raw.trim().replaceFirst(RegExp(r'/+$'), '');
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      return null;
    }
    return trimmed;
  }

  static Future<bool> testNode(String server) async {
    final normalized = _normalizeServerUrl(server);
    if (normalized == null) return false;
    try {
      final readyRes = await Request()
          .get('$normalized/api/${SponsorBlockApi.ready}', options: options)
          .timeout(const Duration(seconds: 6));
      if (readyRes.statusCode == 200) return true;
    } catch (_) {}
    try {
      final res = await Request()
          .get(
            '$normalized/api/${SponsorBlockApi.uptimeStatus}',
            options: options,
          )
          .timeout(const Duration(seconds: 6));
      return res.statusCode == 200 && num.tryParse(res.data.toString()) != null;
    } catch (_) {
      return false;
    }
  }

  static Future<Response> read(
    String primary,
    String path, {
    Map<String, dynamic>? query,
  }) async {
    Response? last;
    final elapsed=Stopwatch()..start();
    for (final server in {primary, ...SkipOptions.read().mirrors}) {
      if(elapsed.elapsedMilliseconds>=14000)break;
      try {
        final res = await Request()
            .get('$server/api/$path', queryParameters: query, options: options)
            .timeout(const Duration(seconds: 4));
        last = res;
        if (res.statusCode == 404 || res.statusCode == 200 && res.data is List) {
          return res;
        }
      } catch (_) {}
    }
    return last ??
        Response(
          requestOptions: RequestOptions(path: path),
          statusCode: 503,
          statusMessage: '服务器连接失败',
        );
  }

  static Future<Response> readPost(
    String primary,
    String path, {
    Object? data,
    Map<String, dynamic>? query,
  }) async {
    Response? last;
    final elapsed = Stopwatch()..start();
    for (final server in {primary, ...SkipOptions.read().mirrors}) {
      if (elapsed.elapsedMilliseconds >= 14000) break;
      try {
        final res = await Request()
            .post(
              '$server/api/$path',
              data: data,
              queryParameters: query,
              options: options,
            )
            .timeout(const Duration(seconds: 4));
        last = res;
        if (res.statusCode == 200 && res.data is List ||
            res.statusCode == 404 ||
            res.statusCode == 405 ||
            res.statusCode == 501) {
          return res;
        }
      } catch (_) {}
    }
    return last ??
        Response(
          requestOptions: RequestOptions(path: path),
          statusCode: 503,
          statusMessage: '服务器连接失败',
        );
  }

  static List<({String url, String? name, bool isPrimary})> parseMirrorNodes(
    Object? data,
  ) {
    final List<Object?>? entries;
    if (data is List) {
      entries = data;
    } else if (data is Map) {
      if (data['nodes'] is List) {
        entries = data['nodes'] as List;
      } else if (data['mirrors'] is List) {
        entries = data['mirrors'] as List;
      } else if (data['data'] is Map && (data['data'] as Map)['nodes'] is List) {
        entries = (data['data'] as Map)['nodes'] as List;
      } else {
        return const [];
      }
    } else {
      return const [];
    }

    final seen = <String, ({String url, String? name, bool isPrimary})>{};
    for (final entry in entries) {
      if (entry is! Map) continue;
      if (entry['online'] == false || entry['ready'] == false) continue;
      final rawUrl = entry['url'];
      if (rawUrl is! String) continue;
      final url = _normalizeServerUrl(rawUrl);
      if (url == null) continue;
      final rawRole = entry['type'] ?? entry['role'];
      final isPrimary = rawRole == 'primary';
      final rawName = entry['name'];
      final name = rawName is String && rawName.trim().isNotEmpty
          ? rawName.trim()
          : null;
      final prev = seen[url];
      if (prev == null) {
        seen[url] = (url: url, name: name, isPrimary: isPrimary);
      } else if (!prev.isPrimary && isPrimary) {
        seen[url] = (url: url, name: prev.name ?? name, isPrimary: true);
      }
    }

    final primaries = <({String url, String? name, bool isPrimary})>[];
    final mirrors = <({String url, String? name, bool isPrimary})>[];
    for (final node in seen.values) {
      if (node.isPrimary) {
        primaries.add(node);
      } else {
        mirrors.add(node);
      }
    }
    return [...primaries, ...mirrors];
  }

  static Future<List<({String url, String? name, bool isPrimary})>>
  fetchRecommendedNodes({String? server}) async {
    final target = _normalizeServerUrl(server ?? blockServer);
    final candidates = <String>[
      ?target,
      if (target != HttpString.sponsorBlockBaseUrl)
        HttpString.sponsorBlockBaseUrl,
    ];
    for (final base in candidates) {
      try {
        final res = await Request()
            .get('$base/api/${SponsorBlockApi.mirrorNodes}', options: options)
            .timeout(const Duration(seconds: 6));
        if (res.statusCode == 200) {
          final parsed = parseMirrorNodes(res.data);
          if (parsed.isNotEmpty) return parsed;
        }
      } catch (_) {}
    }
    return const [];
  }

  static Future<LoadingState<List<SegmentItemModel>>> getSkipSegments({
    required String bvid,
    required int cid,
  }) async {
    final res = await read(
      blockServer,
      SponsorBlockApi.skipSegments,
      query: {
        'videoID': bvid,
        'cid': cid,
        'actionTypes': jsonEncode(['skip', 'mute', 'full', 'poi']),
      },
    );
    if (res.statusCode == 200 && res.data is List) {
      final result = <SegmentItemModel>[];
      for (final raw in res.data as List) {
        try {
          final item = SegmentItemModel.fromJson(raw);
          if (item.cid == null || item.cid == '$cid') result.add(item);
        } catch (e) {
          if (kDebugMode) debugPrint('Invalid segment: $e');
        }
      }
      return Success(result);
    }
    return _getErrMsg(res);
  }

  static Future<LoadingState<void>> voteOnSponsorTime({
    required String uuid,
    int? type,
    SegmentType? category,
  }) async {
    assert((type == null) != (category == null));
    final res = await _post(
      SponsorBlockApi.voteOnSponsorTime,
      queryParameters: {
        'UUID': uuid,
        'type': ?type,
        'category': ?category?.name,
        'userID': Pref.blockUserID,
      },
    );
    return res.statusCode == 200 ? const Success(null) : _getErrMsg(res);
  }

  static Future<LoadingState<void>> viewedVideoSponsorTime(String uuid) async {
    final res = await _post(
      SponsorBlockApi.viewedVideoSponsorTime,
      data: {'UUID': uuid},
    );
    return res.statusCode == 200 ? const Success(null) : _getErrMsg(res);
  }

  static Future<LoadingState<void>> ready() async {
    try {
      final readyRes = await _get(
        SponsorBlockApi.ready,
      ).timeout(const Duration(seconds: 6));
      if (readyRes.statusCode == 200) {
        return const Success(null);
      }
    } catch (_) {}
    final res = await _get(SponsorBlockApi.uptimeStatus);
    if (res.statusCode == 200 && num.tryParse(res.data.toString()) != null) {
      return const Success(null);
    }
    return _getErrMsg(res);
  }

  static Future<LoadingState<void>> uptimeStatus() => ready();

  static Future<LoadingState<UserInfo>> userInfo(
    List<String> query, {
    String? userId,
  }) async {
    final res = await _get(
      SponsorBlockApi.userInfo,
      queryParameters: {
        'userID': userId ?? Pref.blockUserID,
        'values': jsonEncode(query),
      },
    );
    if (res.statusCode == 200) {
      return Success(UserInfo.fromJson(res.data));
    }
    return _getErrMsg(res);
  }

  static Future<LoadingState<List<SegmentItemModel>>> postSkipSegments({
    required String bvid,
    required int cid,
    required double videoDuration,
    required List<PostSegmentModel> segments,
  }) async {
    final res = await _post(
      SponsorBlockApi.skipSegments,
      data: {
        'videoID': bvid,
        'cid': cid.toString(),
        'userID': Pref.blockUserID,
        'userAgent': kDebugMode
            ? Constants.userAgent
            : '${Constants.appName}/${BuildConfig.versionName}',
        'videoDuration': videoDuration,
        'segments': segments
            .map(
              (item) => {
                'segment': [item.segment.first, item.segment.second],
                'category': item.category.name,
                'actionType': item.actionType.name,
              },
            )
            .toList(),
      },
    );

    if (res.statusCode == 200) {
      if (res.data case final List list) {
        return Success(list.map((i) => SegmentItemModel.fromJson(i)).toList());
      }
    }
    return _getErrMsg(res);
  }

  /// {
  ///   "bvID": string,     // B站视频BVID
  ///   "cid": string,      // 视频CID
  ///   "ytbID": string,    // YouTube视频ID
  ///   "UUID": string,     // 绑定记录的UUID（不是视频中片段的UUID，是绑定记录本身的UUID）
  ///   "votes": int,       // 绑定记录的投票数
  ///   "locked": int,      // 绑定记录是否锁定
  /// }
  /// TODO: show port video info dialog
  static Future<LoadingState<String>> getPortVideo({
    required String bvid,
    required int cid,
  }) async {
    final res = await _get(
      SponsorBlockApi.portVideo,
      queryParameters: {
        'videoID': bvid,
        'cid': cid.toString(),
      },
    );

    if (res.statusCode == 200) {
      if (res.data case final Map<String, dynamic> data) {
        if (data['ytbID'] case String ytbId) {
          return Success(ytbId);
        }
      }
    }
    return _getErrMsg(res);
  }

  static Future<LoadingState<String>> postPortVideo({
    required String bvid,
    required int cid,
    required String ytbId,
    required int videoDuration,
  }) async {
    final res = await _post(
      SponsorBlockApi.portVideo,
      data: {
        'bvID': bvid,
        'cid': cid.toString(),
        'ytbID': ytbId,
        'userID': Pref.blockUserID,
        'biliDuration': videoDuration,
      },
    );

    if (res.statusCode == 200) {
      if (res.data case final Map<String, dynamic> data) {
        if (data['UUID'] case String uuid) {
          return Success(uuid);
        }
      }
    }
    return _getErrMsg(res);
  }
}
