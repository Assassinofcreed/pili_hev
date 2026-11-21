import 'dart:convert';
import 'dart:io' show GZipCodec;
import 'dart:typed_data';

import 'package:PiliPlus/utils/danmaku_mask/webmask_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('WebMaskParser', () {
    test('reads a segment index with big-endian times and offsets', () {
      final index = _index([(0, 48), (10000, 128)]);

      final segments = WebMaskParser.parseIndex(index);

      expect(segments.map((e) => (e.startMs, e.offset)), [
        (0, 48),
        (10000, 128),
      ]);
    });

    test('keeps the last frame when a timestamp is repeated', () {
      final decoded = BytesBuilder()
        ..add(_frame(0, '<svg version="1.0"/>'))
        ..add(_frame(0, '<svg version="1.1"/>'))
        ..add(_frame(67, '<svg version="1.2"/>'));
      final segment = GZipCodec().encode(decoded.takeBytes());

      final frames = WebMaskParser.parseSegment(Uint8List.fromList(segment));

      expect(frames.map((e) => e.timeMs), [0, 67]);
      expect(frames.first.svg, '<svg version="1.1"/>');
    });

    test('decodes line-wrapped base64 used by Bilibili webmask files', () {
      const svg =
          '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 320 240">'
          '<path d="M0 0h160v240H0z"/></svg>';
      final segment = GZipCodec().encode(_frame(134, svg, wrapBase64: true));

      final frames = WebMaskParser.parseSegment(Uint8List.fromList(segment));

      expect(frames.single.timeMs, 134);
      expect(frames.single.svg, svg);
    });

    test('rejects truncated indexes, compressed data and malformed frames', () {
      expect(
        () => WebMaskParser.parseIndex(Uint8List(12)),
        throwsFormatException,
      );
      expect(
        () => WebMaskParser.parseSegment(Uint8List.fromList([1, 2, 3])),
        throwsFormatException,
      );
      expect(
        () => WebMaskParser.parseSegment(
          Uint8List.fromList(GZipCodec().encode(List<int>.filled(12, 0))),
        ),
        throwsFormatException,
      );
    });
  });
}

Uint8List _index(List<(int, int)> segments) {
  final bytes = Uint8List(16 + segments.length * 16);
  final data = ByteData.sublistView(bytes);
  bytes.setRange(0, 4, ascii.encode('MASK'));
  data
    ..setInt32(4, 1, Endian.big)
    ..setInt32(12, segments.length, Endian.big);
  for (var i = 0; i < segments.length; i++) {
    final offset = 16 + i * 16;
    data
      ..setInt32(offset + 4, segments[i].$1, Endian.big)
      ..setInt32(offset + 12, segments[i].$2, Endian.big);
  }
  return bytes;
}

Uint8List _frame(int timeMs, String svg, {bool wrapBase64 = false}) {
  final encoded = base64.encode(utf8.encode(svg));
  final payload = wrapBase64
      ? '${[
          for (var i = 0; i < encoded.length; i += 64) encoded.substring(i, (i + 64).clamp(0, encoded.length)),
        ].join('\r\n')}\n'
      : encoded;
  final uri = 'data:image/svg+xml;base64,$payload';
  final content = utf8.encode(uri);
  final data = ByteData(content.length + 12)
    ..setUint32(0, content.length, Endian.big)
    ..setUint32(4, 0, Endian.big)
    ..setInt32(8, timeMs, Endian.big);
  final bytes = data.buffer.asUint8List();
  bytes.setRange(12, bytes.length, content);
  return bytes;
}
