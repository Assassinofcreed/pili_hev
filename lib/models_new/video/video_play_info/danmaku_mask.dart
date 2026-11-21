class DanmakuMaskInfo {
  const DanmakuMaskInfo({
    required this.cid,
    required this.fps,
    required this.maskUrl,
  });

  final int cid;
  final int fps;
  final String maskUrl;

  factory DanmakuMaskInfo.fromJson(Map<String, dynamic> json) {
    final cid = json['cid'];
    final fps = json['fps'];
    final maskUrl = json['mask_url'];
    if (cid is! int ||
        fps is! int ||
        fps <= 0 ||
        maskUrl is! String ||
        maskUrl.isEmpty) {
      throw const FormatException('Invalid danmaku mask metadata');
    }
    return DanmakuMaskInfo(cid: cid, fps: fps, maskUrl: maskUrl);
  }

  static DanmakuMaskInfo? tryParse(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    try {
      return DanmakuMaskInfo.fromJson(value);
    } on FormatException {
      return null;
    }
  }

  Uri get uri =>
      Uri.parse(maskUrl.startsWith('//') ? 'https:$maskUrl' : maskUrl);

  @override
  bool operator ==(Object other) =>
      other is DanmakuMaskInfo &&
      cid == other.cid &&
      fps == other.fps &&
      maskUrl == other.maskUrl;

  @override
  int get hashCode => Object.hash(cid, fps, maskUrl);
}
