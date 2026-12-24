import 'dart:convert';
import 'dart:io' show GZipCodec;
import 'dart:typed_data';

import 'package:PiliPlus/models_new/video/video_play_info/danmaku_mask.dart';
import 'package:PiliPlus/utils/danmaku_mask/webmask_session.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('loads bounded ranges from a resource larger than 16 MB', (
    tester,
  ) async {
    final adapter = _RangeAdapter();
    final client = Dio()..httpClientAdapter = adapter;
    final session = WebMaskSession(
      const DanmakuMaskInfo(
        cid: 42,
        fps: 15,
        maskUrl: 'https://mask.invalid/42.webmask',
      ),
      client: client,
    );
    try {
      await tester.runAsync(() => session.update(0));
      expect(session.picture.value, isNotNull);
      expect(session.picture.value!.width, 10);
      expect(session.picture.value!.height, 10);
      expect(adapter.requests, [
        'bytes=0-1048575',
        'bytes=64-${64 + adapter.segment.length - 1}',
      ]);
      await tester.runAsync(() => session.update(0));
      expect(adapter.requests.length, 2);
    } finally {
      session.dispose();
      client.close(force: true);
    }
  });
}

class _RangeAdapter implements HttpClientAdapter {
  _RangeAdapter() {
    const svg =
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10">'
        '<path d="M0 0h5v10H0z"/></svg>';
    final content = utf8.encode(
      'data:image/svg+xml;base64,${base64.encode(utf8.encode(svg))}',
    );
    final frame = ByteData(12 + content.length)
      ..setUint32(0, content.length, Endian.big)
      ..setUint32(8, 0, Endian.big);
    frame.buffer.asUint8List().setRange(12, 12 + content.length, content);
    segment = Uint8List.fromList(
      GZipCodec().encode(frame.buffer.asUint8List()),
    );

    header = Uint8List(1048576);
    header.setRange(0, 4, ascii.encode('MASK'));
    final index = ByteData.sublistView(header)
      ..setInt32(4, 1, Endian.big)
      ..setInt32(12, 3, Endian.big);
    for (final (i, offset) in [64, 64 + segment.length, _total - 128].indexed) {
      index
        ..setInt32(16 + i * 16 + 4, i * 1000, Endian.big)
        ..setInt32(16 + i * 16 + 12, offset, Endian.big);
    }
  }

  static const _total = 32 * 1024 * 1024;
  late final Uint8List segment;
  late final Uint8List header;
  final List<String> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final range = options.headers['Range'] as String;
    requests.add(range);
    final isIndex = range == 'bytes=0-1048575';
    final start = isIndex ? 0 : 64;
    final bytes = isIndex ? header : segment;
    return ResponseBody.fromBytes(
      bytes,
      206,
      headers: {
        'content-range': ['bytes $start-${start + bytes.length - 1}/$_total'],
        'content-type': ['application/octet-stream'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
