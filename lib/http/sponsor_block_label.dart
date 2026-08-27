import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:PiliPlus/http/constants.dart';
import 'package:PiliPlus/http/init.dart';
import 'package:PiliPlus/http/sponsor_block.dart';
import 'package:PiliPlus/models/common/sponsor_block/action_type.dart';
import 'package:PiliPlus/models/common/sponsor_block/segment_type.dart';
import 'package:PiliPlus/utils/id_utils.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:crypto/crypto.dart';

/// A small, process-local cache for SponsorBlock's full-video labels.
///
/// The browser extension uses a four-character SHA-256 prefix so the server
/// never needs to receive the BVID for the batch request.  We keep that
/// behaviour here and only fall back to a BVID request when a custom server
/// does not implement the batch endpoint.
class SponsorBlockLabelService {
  SponsorBlockLabelService({
    SponsorBlockLabelBlockFetcher? blockFetcher,
    SponsorBlockLabelVideoFetcher? videoFetcher,
    DateTime Function()? now,
    String Function()? server,
  }) : _blockFetcher = blockFetcher ?? _fetchBlock,
       _videoFetcher = videoFetcher ?? _fetchVideo,
       _now = now ?? DateTime.now,
       _serverOverride = server;

  static final instance = SponsorBlockLabelService();

  static const cacheDuration = Duration(hours: 1);
  static const failureDuration = Duration(seconds: 30);
  static const maxCacheEntries = 512;
  static const maxConcurrentRequests = 4;

  final SponsorBlockLabelBlockFetcher _blockFetcher;
  final SponsorBlockLabelVideoFetcher _videoFetcher;
  final DateTime Function() _now;
  final String Function()? _serverOverride;
  final _blockCache = <String, _BlockCacheEntry>{};
  final _videoCache = <String, _VideoCacheEntry>{};
  final _blockInFlight = <String, Future<Map<String, SegmentType>?>>{};
  final _videoInFlight = <String, Future<SegmentType?>>{};
  final _failureUntil = <String, DateTime>{};
  final _waiters = Queue<Completer<void>>();
  int _activeRequests = 0;

  /// Returns the first category marked as applying to the entire video.
  Future<SegmentType?> getLabel(String? bvid) async {
    final validBvid = normalizeBvid(bvid);
    if (validBvid == null) return null;

    final server = _server;
    final videoKey = '$server|$validBvid';
    final cachedVideo = _readVideo(videoKey);
    if (!identical(cachedVideo, _missing)) {
      return cachedVideo as SegmentType?;
    }

    final prefix = hashPrefix(validBvid);
    final blockKey = '$server|$prefix';
    final block = await _getBlock(blockKey, server, prefix);
    if (block != null) {
      final label = block[validBvid];
      _writeVideo(videoKey, label);
      return label;
    }

    final existing = _videoInFlight[videoKey];
    if (existing != null) return await existing;
    final failure = _failureUntil[videoKey];
    if (failure != null && _now().isBefore(failure)) return null;
    final future = _getVideo(videoKey, server, validBvid);
    _videoInFlight[videoKey] = future;
    try {
      return await future;
    } finally {
      _videoInFlight.remove(videoKey);
    }
  }

  static String? normalizeBvid(String? bvid) {
    if (bvid == null) return null;
    final value = bvid.trim();
    return IdUtils.bvRegexExact.hasMatch(value)
        ? '${value.substring(0, 2).toUpperCase()}${value.substring(2)}'
        : null;
  }

  static String hashPrefix(String bvid) =>
      sha256.convert(utf8.encode(bvid)).toString().substring(0, 4);

  void clear() {
    _blockCache.clear();
    _videoCache.clear();
    _failureUntil.clear();
  }

  String get _server {
    final override = _serverOverride?.call();
    if (override != null && override.isNotEmpty) return override;
    final value = Pref.blockServer.trim();
    return value.endsWith('/') ? value.substring(0, value.length - 1) : value;
  }

  Future<Map<String, SegmentType>?> _getBlock(
    String key,
    String server,
    String prefix,
  ) async {
    final cached = _readBlock(key);
    if (!identical(cached, _missingBlock)) {
      return cached as Map<String, SegmentType>;
    }
    final failure = _failureUntil[key];
    if (failure != null && _now().isBefore(failure)) return null;

    final existing = _blockInFlight[key];
    if (existing != null) return await existing;
    final future = _loadBlock(key, server, prefix);
    _blockInFlight[key] = future;
    try {
      return await future;
    } finally {
      _blockInFlight.remove(key);
    }
  }

  Future<Map<String, SegmentType>?> _loadBlock(
    String key,
    String server,
    String prefix,
  ) async {
    try {
      final result = await _limited(() => _blockFetcher(server, prefix));
      if (result.success) {
        _writeBlock(key, result.labels);
        return result.labels;
      }
    } catch (_) {}
    _failureUntil[key] = _now().add(failureDuration);
    return null;
  }

  Future<SegmentType?> _getVideo(
    String key,
    String server,
    String bvid,
  ) async {
    try {
      final result = await _limited(() => _videoFetcher(server, bvid));
      if (result.success) {
        final label = result.labels[bvid];
        _writeVideo(key, label);
        return label;
      }
    } catch (_) {}
    _failureUntil[key] = _now().add(failureDuration);
    return null;
  }

  Future<T> _limited<T>(Future<T> Function() operation) async {
    if (_activeRequests >= maxConcurrentRequests) {
      final waiter = Completer<void>();
      _waiters.add(waiter);
      await waiter.future;
    }
    _activeRequests++;
    try {
      return await operation();
    } finally {
      _activeRequests--;
      if (_waiters.isNotEmpty) {
        _waiters.removeFirst().complete();
      }
    }
  }

  static const _missing = Object();
  static const _missingBlock = Object();

  Object? _readVideo(String key) {
    final entry = _videoCache.remove(key);
    if (entry == null) return _missing;
    if (!_now().isBefore(entry.expiresAt)) return _missing;
    _videoCache[key] = entry;
    return entry.label;
  }

  Object _readBlock(String key) {
    final entry = _blockCache.remove(key);
    if (entry == null) return _missingBlock;
    if (!_now().isBefore(entry.expiresAt)) return _missingBlock;
    _blockCache[key] = entry;
    return entry.labels;
  }

  void _writeVideo(String key, SegmentType? label) {
    _videoCache.remove(key);
    _videoCache[key] = _VideoCacheEntry(label, _now().add(cacheDuration));
    while (_videoCache.length > maxCacheEntries) {
      _videoCache.remove(_videoCache.keys.first);
    }
  }

  void _writeBlock(String key, Map<String, SegmentType> labels) {
    _blockCache.remove(key);
    _blockCache[key] = _BlockCacheEntry(labels, _now().add(cacheDuration));
    while (_blockCache.length > maxCacheEntries) {
      _blockCache.remove(_blockCache.keys.first);
    }
  }

  static Future<SponsorBlockLabelFetch> _fetchBlock(
    String server,
    String prefix,
  ) async {
    final res = await SponsorBlockRequest.get(
      '$server/api/videoLabels/$prefix',
    );
    if (res.statusCode == 200) {
      return SponsorBlockLabelFetch(
        success: true,
        labels: _parseVideoLabels(res.data),
      );
    }
    // The public server returns an empty successful block for most misses.
    // Treat a 404 as an empty block on the public server, while allowing a
    // custom server to fall back to the documented BVID endpoint.
    if (res.statusCode == 404 && server == HttpString.sponsorBlockBaseUrl) {
      return const SponsorBlockLabelFetch(success: true, labels: {});
    }
    return const SponsorBlockLabelFetch(success: false, labels: {});
  }

  static Future<SponsorBlockLabelFetch> _fetchVideo(
    String server,
    String bvid,
  ) async {
    final res = await SponsorBlockRequest.get(
      '$server/api/skipSegments',
      queryParameters: {
        'videoID': bvid,
        'actionType': ActionType.full.name,
      },
    );
    if (res.statusCode == 404) {
      return const SponsorBlockLabelFetch(success: true, labels: {});
    }
    if (res.statusCode != 200) {
      return const SponsorBlockLabelFetch(success: false, labels: {});
    }
    final label = _parseFullSegmentList(res.data);
    return SponsorBlockLabelFetch(
      success: true,
      labels: label == null ? {} : {bvid: label},
    );
  }

  static Map<String, SegmentType> parseVideoLabels(Object? data) =>
      _parseVideoLabels(data);

  static SegmentType? parseFullSegmentList(Object? data) =>
      _parseFullSegmentList(data);

  static Map<String, SegmentType> _parseVideoLabels(Object? data) {
    final labels = <String, SegmentType>{};
    if (data is! List) return labels;
    for (final item in data) {
      if (item is! Map) continue;
      final videoId = item['videoID'];
      final segments = item['segments'];
      if (videoId is! String || segments is! List) continue;
      for (final segment in segments) {
        if (segment is! Map) continue;
        final type = _fullCategory(segment['category']);
        if (type != null) {
          labels[videoId] = type;
          break;
        }
      }
    }
    return labels;
  }

  static SegmentType? _parseFullSegmentList(Object? data) {
    if (data is! List) return null;
    for (final item in data) {
      if (item is! Map) continue;
      final actionType = item['actionType'];
      final segment = item['segment'];
      final isFull =
          actionType == ActionType.full.name ||
          (actionType == null &&
              segment is List &&
              segment.length >= 2 &&
              segment[0] is num &&
              segment[1] is num &&
              segment[0] == 0 &&
              segment[1] == 0);
      if (isFull) {
        final type = _fullCategory(item['category']);
        if (type != null) return type;
      }
    }
    return null;
  }

  static SegmentType? _fullCategory(Object? value) {
    if (value is! String) return null;
    for (final type in SegmentType.values) {
      if (type.name == value && type.toActionType.contains(ActionType.full)) {
        return type;
      }
    }
    return null;
  }
}

typedef SponsorBlockLabelBlockFetcher =
    Future<SponsorBlockLabelFetch> Function(
      String server,
      String prefix,
    );

typedef SponsorBlockLabelVideoFetcher =
    Future<SponsorBlockLabelFetch> Function(
      String server,
      String bvid,
    );

class SponsorBlockLabelFetch {
  const SponsorBlockLabelFetch({required this.success, required this.labels});

  final bool success;
  final Map<String, SegmentType> labels;
}

class _BlockCacheEntry {
  const _BlockCacheEntry(this.labels, this.expiresAt);

  final Map<String, SegmentType> labels;
  final DateTime expiresAt;
}

class _VideoCacheEntry {
  const _VideoCacheEntry(this.label, this.expiresAt);

  final SegmentType? label;
  final DateTime expiresAt;
}

/// Keeps the request options used by the existing SponsorBlock client in one
/// place while exposing only the GET operation needed by the label service.
abstract final class SponsorBlockRequest {
  static Future<dynamic> get(
    String url, {
    Map<String, dynamic>? queryParameters,
  }) {
    return Request().get(
      url,
      queryParameters: queryParameters,
      options: SponsorBlock.options,
    );
  }
}
