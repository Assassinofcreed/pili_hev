import 'dart:math' as math;

import 'package:PiliPlus/models_new/later/list.dart';
import 'package:PiliPlus/utils/grid.dart' as grid;

class LaterGridMetrics {
  const LaterGridMetrics({
    required this.crossAxisExtent,
    required this.leadingInset,
    required this.maxCrossAxisExtent,
    required this.crossAxisSpacing,
    required this.mainAxisExtent,
    required this.mainAxisSpacing,
    required this.childAspectRatio,
  });

  factory LaterGridMetrics.fromDelegate({
    required double crossAxisExtent,
    required double leadingInset,
    required grid.SliverGridDelegateWithMaxCrossAxisExtent delegate,
  }) => LaterGridMetrics(
    crossAxisExtent: crossAxisExtent,
    leadingInset: leadingInset,
    maxCrossAxisExtent: delegate.maxCrossAxisExtent,
    crossAxisSpacing: delegate.crossAxisSpacing,
    mainAxisExtent: delegate.mainAxisExtent,
    mainAxisSpacing: delegate.mainAxisSpacing,
    childAspectRatio: delegate.childAspectRatio,
  );

  final double crossAxisExtent;
  final double leadingInset;
  final double maxCrossAxisExtent;
  final double crossAxisSpacing;
  final double? mainAxisExtent;
  final double mainAxisSpacing;
  final double childAspectRatio;

  int get columnCount {
    if (crossAxisExtent <= 0) return 1;
    return math
        .max(
          1,
          (crossAxisExtent / (maxCrossAxisExtent + crossAxisSpacing)).ceil(),
        )
        .toInt();
  }

  double get rowStride {
    final childCrossAxisExtent =
        (crossAxisExtent - crossAxisSpacing * (columnCount - 1)) / columnCount;
    final childExtent =
        mainAxisExtent ?? childCrossAxisExtent / childAspectRatio;
    return childExtent + mainAxisSpacing;
  }
}

class LaterScrollAnchor {
  const LaterScrollAnchor({
    required this.aid,
    required this.followingAids,
    required this.previousAids,
    required this.originalIndex,
    required this.offsetWithinRow,
    required this.rawOffset,
  });

  factory LaterScrollAnchor.capture({
    required List<LaterItemModel> items,
    required double scrollOffset,
    required LaterGridMetrics? metrics,
  }) {
    if (items.isEmpty || metrics == null) {
      return LaterScrollAnchor(
        aid: null,
        followingAids: const [],
        previousAids: const [],
        originalIndex: 0,
        offsetWithinRow: 0,
        rawOffset: scrollOffset,
      );
    }

    final gridOffset = scrollOffset - metrics.leadingInset;
    final row = math.max(0, (gridOffset / metrics.rowStride).floor()).toInt();
    final index = math.min(row * metrics.columnCount, items.length - 1).toInt();
    final anchorRowTop = metrics.leadingInset + row * metrics.rowStride;
    return LaterScrollAnchor(
      aid: items[index].aid,
      followingAids: [
        for (final item in items.skip(index + 1))
          if (item.aid != null) item.aid!,
      ],
      previousAids: [
        for (final item in items.take(index).toList().reversed)
          if (item.aid != null) item.aid!,
      ],
      originalIndex: index,
      offsetWithinRow: scrollOffset - anchorRowTop,
      rawOffset: scrollOffset,
    );
  }

  final int? aid;
  final List<int> followingAids;
  final List<int> previousAids;
  final int originalIndex;
  final double offsetWithinRow;
  final double rawOffset;

  double resolveOffset({
    required List<LaterItemModel> items,
    required LaterGridMetrics? metrics,
    required double maxScrollExtent,
  }) {
    if (items.isEmpty) return 0;
    if (metrics == null) {
      return rawOffset.clamp(0.0, maxScrollExtent).toDouble();
    }

    int? targetIndex;
    if (aid != null) {
      targetIndex = items.indexWhere((item) => item.aid == aid);
      if (targetIndex < 0) targetIndex = null;
    }
    if (targetIndex == null) {
      for (final candidateAid in followingAids) {
        final index = items.indexWhere((item) => item.aid == candidateAid);
        if (index >= 0) {
          targetIndex = index;
          break;
        }
      }
    }
    if (targetIndex == null) {
      for (final candidateAid in previousAids) {
        final index = items.indexWhere((item) => item.aid == candidateAid);
        if (index >= 0) {
          targetIndex = index;
          break;
        }
      }
    }
    targetIndex ??= math.min(originalIndex, items.length - 1).toInt();

    final row = targetIndex ~/ metrics.columnCount;
    final offset =
        metrics.leadingInset + row * metrics.rowStride + offsetWithinRow;
    return offset.clamp(0.0, maxScrollExtent).toDouble();
  }
}
