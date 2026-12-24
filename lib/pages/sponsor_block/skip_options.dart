import 'package:PiliPlus/utils/storage.dart';

class SkipOptions {
  SkipOptions(this.data);
  static const key = 'sponsorBlockMobileV1';
  factory SkipOptions.read() => SkipOptions(
    Map<String, dynamic>.from(GStorage.setting.get(key) as Map? ?? {}),
  );
  final Map<String, dynamic> data;
  Future<void> save() => GStorage.setting.put(key, data);
  bool enabled(String name) => data[name] == true;
  double number(String name, double fallback) =>
      data[name] is num ? (data[name] as num).toDouble() : fallback;
  Map<String, dynamic> get uploaders =>
      Map<String, dynamic>.from(data['uploaders'] as Map? ?? {});
  bool exempt(String? uid) => uploaders[uid] == -1;
  int intro(String? uid) =>
      ((uploaders[uid] as num? ?? 0) * 1000).round().clamp(0, 86400000);
  List<String> get mirrors =>
      (data['mirrors'] as List? ?? []).whereType<String>().toList();
  static const defaultPattern =
      r'(?:右滑|右下|右方向|右向|右|→|👉|快进)\s*(\d{1,3})\s*(下|次|秒)?';
  String get pattern => data['pattern'] as String? ?? defaultPattern;
  late final RegExp? relative = _parse(pattern);
  static RegExp? _parse(String s) {
    try {
      return RegExp(s);
    } on FormatException {
      return null;
    }
  }

  static final _timestamp = RegExp(
    r'(?<!\d)(?:(\d{1,3})[:：])?(\d{1,3})[:：]([0-5]\d)(?!\d)',
  );
  int? target(String text, int now, int duration) {
    if (text.length > 120 || duration <= 0) return null;
    int? value;
    final match = _timestamp.firstMatch(text);
    if (match != null) {
      final minutes = int.parse(match[2]!);
      if (match[1] != null && minutes >= 60) return null;
      value =
          ((int.parse(match[1] ?? '0') * 60 + minutes) * 60 +
              int.parse(match[3]!)) *
          1000;
    } else {
      final m = relative?.firstMatch(text);
      if (m == null || m.groupCount < 1) return null;
      final count = int.tryParse(m[1] ?? '') ?? 0;
      if (count <= 0 || count > 999) return null;
      value = now + count * (m[0]!.endsWith('秒') ? 1000 : 5000);
    }
    return value > now + 500 && value < duration ? value : null;
  }
}
