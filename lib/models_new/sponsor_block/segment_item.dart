import 'package:PiliPlus/models/common/sponsor_block/segment_type.dart';

import 'package:flutter/foundation.dart' show kDebugMode;

class SegmentItemModel {
  String? cid;
  String category;
  String? rawCategory;
  String? actionType;
  List<int> segment;
  String uuid;
  num? videoDuration;
  int? votes;

  SegmentItemModel({
    this.cid,
    required this.category,
    this.rawCategory,
    this.actionType,
    required this.segment,
    required this.uuid,
    this.videoDuration,
    this.votes,
  });

  factory SegmentItemModel.fromJson(Map<String, dynamic> json) =>
      SegmentItemModel(
        cid: json["cid"]?.toString(),
        rawCategory: json["category"],
        category: SegmentType.normalizeCategory(json["category"]),
        actionType: json["actionType"],
        segment: _times(json, true),
        uuid: json["UUID"],
        videoDuration: json["videoDuration"] == null
            ? null
            : (json["videoDuration"] as num) * 1000,
        votes: json["votes"],
      );

  factory SegmentItemModel.fromPgcJson(
    Map<String, dynamic> json,
    num? videoDuration,
  ) => SegmentItemModel(
    category: switch (json['clipType']) {
      'CLIP_TYPE_OP' => SegmentType.intro.name,
      'CLIP_TYPE_ED' => SegmentType.outro.name,
      _ => SegmentType.sponsor.name,
    },
    segment: [
      ((json['start'] as num) * 1000).round(),
      ((json['end'] as num) * 1000).round(),
    ],
    uuid: '',
    videoDuration: videoDuration,
  );

  Map<String, dynamic> toJson() => {
    'cid': ?cid,
    'category': rawCategory ?? category,
    'actionType': ?actionType,
    'segment': segment,
    'UUID': uuid,
    'videoDuration': ?videoDuration,
    'votes': ?votes,
  };

  factory SegmentItemModel.fromNormalizedJson(Map<String, dynamic> json) =>
      SegmentItemModel(
        cid: json["cid"]?.toString(),
        rawCategory: json["category"],
        category: SegmentType.normalizeCategory(json["category"]),
        actionType: json["actionType"],
        segment: _times(json, false),
        uuid: json["UUID"],
        videoDuration: json["videoDuration"],
        votes: json["votes"],
      );

  static List<int> _times(Map<String, dynamic> json, bool seconds) {
    final values = (json['segment'] as List)
        .map((v) => ((v as num) * (seconds ? 1000 : 1)).round())
        .toList();
    if (values.length == 1 && json['actionType'] == 'poi') {
      values.add(values.first);
    }
    if (values.isEmpty && json['actionType'] == 'full') return [0, 0];
    return values;
  }

  static List<SegmentItemModel>? fromCache(dynamic segments) {
    if (segments == null) return null;
    try {
      return (segments as List?)
          ?.map((e) => SegmentItemModel.fromNormalizedJson(e))
          .toList();
    } catch (_) {
      if (kDebugMode) rethrow;
    }
    return null;
  }
}
