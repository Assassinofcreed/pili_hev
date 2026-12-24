import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';

@immutable
class WebMaskSegment {
  const WebMaskSegment({required this.startMs, required this.offset});

  final int startMs;
  final int offset;
}

@immutable
class WebMaskFrame {
  const WebMaskFrame({required this.timeMs, required this.svg});

  final int timeMs;
  final String svg;
}

abstract final class WebMaskParser {
  static final _base64Whitespace = RegExp(r'\s+');

  static List<WebMaskSegment> parseIndex(Uint8List bytes) {
    if (bytes.length < 16 ||
        bytes[0] != 0x4d ||
        bytes[1] != 0x41 ||
        bytes[2] != 0x53 ||
        bytes[3] != 0x4b) {
      throw const FormatException('Invalid webmask header');
    }
    final data = ByteData.sublistView(bytes);
    if (data.getInt32(4, Endian.big) != 1) {
      throw const FormatException('Unsupported webmask version');
    }
    final count = data.getInt32(12, Endian.big);
    if (count < 1 || count > 4096 || 16 + count * 16 > bytes.length) {
      throw const FormatException('Invalid webmask index');
    }

    final segments = <WebMaskSegment>[];
    var previousTime = -1;
    var previousOffset = 16 + count * 16;
    for (var i = 0; i < count; i++) {
      final entry = 16 + i * 16;
      final time = data.getInt32(entry + 4, Endian.big);
      final offset = data.getInt32(entry + 12, Endian.big);
      if (time < previousTime || offset < previousOffset) {
        throw const FormatException('Unordered webmask index');
      }
      segments.add(WebMaskSegment(startMs: time, offset: offset));
      previousTime = time;
      previousOffset = offset;
    }
    return List.unmodifiable(segments);
  }

  static List<WebMaskFrame> parseSegment(Uint8List bytes) {
    if (bytes.isEmpty) {
      throw const FormatException('Empty webmask segment');
    }
    final decoded = const GZipDecoder().decodeBytes(bytes, verify: true);
    if (decoded.lengthInBytes > 16 * 1024 * 1024) {
      throw const FormatException('Webmask segment is too large');
    }
    final result = <WebMaskFrame>[];
    var offset = 0;
    var previousTime = -1;
    final data = ByteData.sublistView(decoded);
    while (offset < decoded.length) {
      if (decoded.length - offset < 12) {
        throw const FormatException('Truncated webmask frame');
      }
      final length = data.getUint32(offset, Endian.big);
      final frameTime = data.getInt32(offset + 8, Endian.big);
      final start = offset + 12;
      final end = start + length;
      if (length == 0 || end > decoded.length || frameTime < previousTime) {
        throw const FormatException('Invalid webmask frame');
      }
      final dataUri = utf8.decode(decoded.sublist(start, end));
      const marker = 'data:image/svg+xml;base64,';
      if (!dataUri.startsWith(marker)) {
        throw const FormatException('Invalid webmask SVG data');
      }
      final svgBytes = base64.decode(
        dataUri.substring(marker.length).replaceAll(_base64Whitespace, ''),
      );
      final svg = utf8.decode(svgBytes);
      if (!svg.startsWith('<svg')) {
        throw const FormatException('Invalid webmask SVG');
      }
      if (result.isNotEmpty && frameTime == result.last.timeMs) {
        result[result.length - 1] = WebMaskFrame(timeMs: frameTime, svg: svg);
      } else {
        result.add(WebMaskFrame(timeMs: frameTime, svg: svg));
      }
      previousTime = frameTime;
      offset = end;
    }
    if (result.isEmpty) {
      throw const FormatException('No webmask frames');
    }
    return List.unmodifiable(result);
  }
}
