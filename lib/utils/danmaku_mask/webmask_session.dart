import 'dart:async' show unawaited;
import 'dart:collection';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:PiliPlus/http/init.dart';
import 'package:PiliPlus/models_new/video/video_play_info/danmaku_mask.dart';
import 'package:PiliPlus/utils/danmaku_mask/webmask_image.dart';
import 'package:PiliPlus/utils/danmaku_mask/webmask_parser.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

class WebMaskSession {
  WebMaskSession(this.info, {this.client});

  static const _maxResponseBytes = 16 * 1024 * 1024;
  static const _indexBytes = 1024 * 1024;
  static const _maxCachedImages = 4;
  final Dio? client;
  final DanmakuMaskInfo info;
  final ValueNotifier<ui.Image?> picture = ValueNotifier(null);
  final ValueNotifier<bool> failed = ValueNotifier(false);
  final CancelToken _cancelToken = CancelToken();
  final LinkedHashMap<int, List<WebMaskFrame>> _segments = LinkedHashMap();
  final LinkedHashMap<int, ui.Image> _pictures = LinkedHashMap();
  final Set<int> _failedSegments = {};
  final Map<int, Future<List<WebMaskFrame>?>> _segmentLoads = {};
  final Map<int, Future<ui.Image?>> _pictureLoads = {};
  List<WebMaskSegment>? _index;
  Future<List<WebMaskSegment>>? _indexLoad;
  Uint8List? _wholeFile;
  int _requestId = 0;
  int _latestPositionMs = 0;
  bool _updating = false;
  bool _disposed = false;
  bool _reportedReady = false;
  final Set<String> _reportedFailures = {};

  Future<void> update(int positionMs) async {
    if (_disposed) return;
    _latestPositionMs = positionMs;
    if (_updating) return;
    _updating = true;
    try {
      final requestId = _requestId;
      while (!_disposed && requestId == _requestId) {
        final index = await _loadIndex();
        if (_disposed || requestId != _requestId) return;
        if (index.isEmpty) {
          _clearPicture();
          return;
        }
        var targetMs = _latestPositionMs;
        var segmentIndex = index.lastIndexWhere((e) => e.startMs <= targetMs);
        if (segmentIndex < 0) {
          _clearPicture();
          return;
        }
        final segmentStartMs = index[segmentIndex].startMs;
        if (_failedSegments.contains(segmentStartMs)) {
          _clearPicture();
          return;
        }
        var frames = await (_segments[index[segmentIndex].startMs] == null
            ? (_segmentLoads[index[segmentIndex].startMs] ??= _loadSegment(
                index,
                segmentIndex,
              ))
            : Future.value(_segments[index[segmentIndex].startMs]));
        if (_disposed || requestId != _requestId) return;
        if (frames == null) {
          _clearPicture();
          return;
        }
        _cacheSegment(index[segmentIndex].startMs, frames);
        targetMs = _latestPositionMs;
        final latestSegmentIndex = index.lastIndexWhere(
          (e) => e.startMs <= targetMs,
        );
        if (latestSegmentIndex < 0) {
          _clearPicture();
          return;
        }
        if (latestSegmentIndex != segmentIndex) continue;
        var frameIndex = frames.lastIndexWhere((e) => e.timeMs <= targetMs);
        if (frameIndex < 0) {
          _clearPicture();
          return;
        }
        final frame = frames[frameIndex];
        var nextImage = _pictures[frame.timeMs];
        if (nextImage == null) {
          nextImage = await (_pictureLoads[frame.timeMs] ??= _loadPicture(
            frame,
          ));
          if (_disposed || requestId != _requestId) return;
          if (nextImage == null) {
            _clearPicture();
            return;
          }
        }
        if (_disposed || requestId != _requestId) return;
        if (targetMs != _latestPositionMs &&
            frames.lastIndexWhere((e) => e.timeMs <= _latestPositionMs) !=
                frameIndex) {
          continue;
        }
        if (!identical(picture.value, nextImage)) {
          picture.value = nextImage;
        }
        if (!_reportedReady) {
          _reportedReady = true;
          debugPrint(
            '[DanmakuMask] cid=${info.cid} ready frameMs=${frame.timeMs} '
            'image=${nextImage.width}x${nextImage.height}',
          );
        }
        _preloadNext(frames, frameIndex);
        return;
      }
    } catch (error) {
      // A missing or malformed mask must not affect video or danmaku playback.
      _reportFailure('load', error);
      _clearPicture();
    } finally {
      _updating = false;
      if (!_disposed && _latestPositionMs != positionMs) {
        unawaited(update(_latestPositionMs));
      }
    }
  }

  void _reportFailure(String stage, Object error) {
    if (_disposed || !_reportedFailures.add(stage)) return;
    failed.value = true;
    final status = error is DioException ? error.response?.statusCode : null;
    debugPrint(
      '[DanmakuMask] cid=${info.cid} stage=$stage '
      'error=${error.runtimeType} status=$status',
    );
  }

  void _clearPicture() {
    if (!_disposed && picture.value != null) picture.value = null;
  }

  Future<List<WebMaskSegment>> _loadIndex() async {
    final cached = _index;
    if (cached != null) return cached;
    final loading = _indexLoad;
    if (loading != null) return loading;
    final future = _fetchIndex();
    _indexLoad = future;
    try {
      final index = await future;
      _index = index;
      return index;
    } catch (_) {
      if (identical(_indexLoad, future)) _indexLoad = null;
      rethrow;
    }
  }

  Future<List<WebMaskSegment>> _fetchIndex() async {
    final bytes = await _requestRange(0, _indexBytes - 1);
    if (bytes == null) {
      _reportFailure('range', const FormatException());
      return const [];
    }
    try {
      return await compute(WebMaskParser.parseIndex, bytes);
    } catch (error) {
      _reportFailure('index', error);
      return const [];
    }
  }

  Future<List<WebMaskFrame>?> _loadSegment(
    List<WebMaskSegment> index,
    int segmentIndex,
  ) async {
    final start = index[segmentIndex].offset;
    final startMs = index[segmentIndex].startMs;
    final end = segmentIndex + 1 < index.length
        ? index[segmentIndex + 1].offset - 1
        : null;
    if (start < 0 || (end != null && end < start)) {
      _failedSegments.add(startMs);
      return null;
    }
    try {
      final compressed = await _requestRange(start, end);
      if (compressed == null) {
        _failedSegments.add(startMs);
        return null;
      }
      final frames = await compute(WebMaskParser.parseSegment, compressed);
      return frames;
    } catch (error) {
      _reportFailure('segment', error);
      _failedSegments.add(startMs);
      return null;
    } finally {
      _segmentLoads.remove(startMs);
    }
  }

  Future<Uint8List?> _requestRange(int start, int? end) async {
    if (_wholeFile case final whole?) {
      if (start >= whole.length) return null;
      final last = end == null ? whole.length : end + 1;
      if (last > whole.length || last < start) return null;
      return Uint8List.sublistView(whole, start, last);
    }
    final response = await (client ?? Request.dio).get<ResponseBody>(
      info.uri.toString(),
      options: Options(
        responseType: ResponseType.stream,
        headers: {
          'Range': end == null ? 'bytes=$start-' : 'bytes=$start-$end',
          'Accept-Encoding': 'identity',
          'Referer': 'https://www.bilibili.com/',
        },
      ),
      cancelToken: _cancelToken,
    );
    final status = response.statusCode ?? 0;
    final body = response.data;
    if (body == null) return null;
    Future<void> cancelBody() async {
      await body.stream.listen(null).cancel();
    }

    if (status != 200 && status != 206) {
      await cancelBody();
      return null;
    }
    int? responseRangeEnd;
    if (status == 206) {
      final contentRange = response.headers.value('content-range');
      final match = contentRange == null
          ? null
          : RegExp(r'^bytes (\d+)-(\d+)/(\d+|\*)$').firstMatch(contentRange);
      if (match == null || int.parse(match.group(1)!) != start) {
        await cancelBody();
        return null;
      }
      final actualEnd = int.parse(match.group(2)!);
      final total = int.tryParse(match.group(3)!);
      if (actualEnd < start || (total != null && actualEnd >= total)) {
        await cancelBody();
        return null;
      }
      if (end != null &&
          actualEnd != (total == null ? end : end.clamp(0, total - 1))) {
        await cancelBody();
        return null;
      }
      responseRangeEnd = actualEnd;
    } else if (start != 0 || end != _indexBytes - 1) {
      await cancelBody();
      return null;
    }
    final builder = BytesBuilder(copy: false);
    var count = 0;
    await for (final chunk in body.stream) {
      count += chunk.length;
      if (count > _maxResponseBytes) {
        _cancelToken.cancel('Mask resource exceeded its size limit');
        return null;
      }
      builder.add(chunk);
    }
    final bytes = builder.takeBytes();
    if (status == 200) _wholeFile = bytes;
    if (status == 206 && bytes.lengthInBytes != responseRangeEnd! - start + 1) {
      return null;
    }
    return bytes;
  }

  Future<ui.Image?> _loadPicture(WebMaskFrame frame) async {
    try {
      final image = await WebMaskImage.decode(frame.svg);
      if (_disposed) {
        image.dispose();
        return null;
      }
      _cacheImage(frame.timeMs, image);
      return image;
    } catch (error) {
      _reportFailure('image', error);
      return null;
    } finally {
      _pictureLoads.remove(frame.timeMs);
    }
  }

  void _cacheImage(int timeMs, ui.Image image) {
    final previous = _pictures.remove(timeMs);
    if (previous != null && !identical(previous, image)) previous.dispose();
    _pictures[timeMs] = image;
    while (_pictures.length > _maxCachedImages) {
      final oldest = _pictures.entries.firstWhere(
        (entry) => !identical(entry.value, picture.value),
        orElse: () => _pictures.entries.first,
      );
      if (identical(oldest.value, picture.value)) break;
      _pictures.remove(oldest.key)?.dispose();
    }
  }

  void _preloadNext(List<WebMaskFrame> frames, int frameIndex) {
    for (
      var i = frameIndex + 1;
      i < frames.length && i <= frameIndex + 2;
      i++
    ) {
      final frame = frames[i];
      if (_pictures.containsKey(frame.timeMs) ||
          _pictureLoads.containsKey(frame.timeMs)) {
        continue;
      }
      unawaited(_pictureLoads[frame.timeMs] ??= _loadPicture(frame));
    }
  }

  void _cacheSegment(int startMs, List<WebMaskFrame> frames) {
    _segments.remove(startMs);
    _segments[startMs] = frames;
    while (_segments.length > 3) {
      _segments.remove(_segments.keys.first);
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _requestId++;
    _cancelToken.cancel('Mask session disposed');
    picture.value = null;
    for (final item in _pictures.values) {
      item.dispose();
    }
    _pictures.clear();
    _segments.clear();
    _failedSegments.clear();
    picture.dispose();
    failed.dispose();
  }
}
