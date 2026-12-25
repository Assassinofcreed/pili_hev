import 'dart:math' as math;

import 'package:PiliPlus/models/common/sponsor_block/action_type.dart';
import 'package:PiliPlus/models/common/sponsor_block/segment_model.dart';
import 'package:PiliPlus/models/common/sponsor_block/skip_type.dart';

typedef Jump = ({int start, int end, List<SegmentModel> items});

/// Intervals are half-open, in milliseconds. Points and full labels never seek.
class SkipEngine {
  List<SegmentModel> intervals = [];
  final _maxEnds = <int>[];
  final _manual = <SegmentModel>{};
  final _protected = <SegmentModel>{};
  final _reviewing = <SegmentModel>{};
  final _activated = <SegmentModel>{};
  final _warned = <SegmentModel>{};
  bool exempt = false;
  bool speed = false;
  bool skipOnSeek = false;
  int advance = 0;
  bool mute = false, fast = false;
  SegmentModel? notice;
  SegmentModel? warning;
  int? _last;
  void index(Iterable<SegmentModel> items) {
    intervals =
        items
            .where(
              (s) => s.action == ActionType.skip || s.action == ActionType.mute,
            )
            .where((s) => s.segment.$2 > s.segment.$1)
            .toList()
          ..sort();
    for (final set in [_activated, _manual, _protected, _reviewing, _warned]) {
      set.retainAll(intervals);
    }
    if (exempt) _activated.clear();
    _maxEnds.clear();
    for (final s in intervals) {
      _maxEnds.add(math.max(_maxEnds.lastOrNull ?? 0, s.segment.$2));
    }
    _last = null;
  }

  int _first(int t) {
    var lo = 0, hi = intervals.length;
    while (lo < hi) {
      final m = (lo + hi) ~/ 2;
      if (_maxEnds[m] <= t) {
        lo = m + 1;
      } else {
        hi = m;
      }
    }
    return lo;
  }

  bool _auto(SegmentModel s) =>
      !exempt &&
      (s.skipType == SkipType.alwaysSkip || s.skipType == SkipType.skipOnce);
  bool _eligible(SegmentModel s) =>
      !_protected.contains(s) &&
      (_activated.contains(s) ||
          (_auto(s) && (s.skipType != SkipType.skipOnce || !s.hasSkipped)));
  void undo(Jump jump) {
    _protected.addAll(jump.items);
    _reviewing.addAll(jump.items);
    _last = null;
  }

  void activate(SegmentModel s) {
    _protected.remove(s);
    _reviewing.remove(s);
    _activated.add(s);
    _last = null;
  }

  Jump? tick(int t, {bool seek = false}) {
    notice = warning = null;
    if (_last == t && !seek) return null;
    _last = t;
    mute = fast = false;
    _protected.removeWhere(
      (s) => t >= s.segment.$2 || (t < s.segment.$1 && !_reviewing.contains(s)),
    );
    _reviewing.removeWhere((s) => t >= s.segment.$2);
    for (final set in [_manual, _activated]) {
      set.removeWhere((s) => !s.segment.contains(t));
    }
    _warned.removeWhere((s) => t < s.segment.$1 - advance || t >= s.segment.$2);
    final group = <SegmentModel>[];
    var end = t;
    for (var i = _first(t); i < intervals.length; i++) {
      final s = intervals[i];
      final (a, b) = s.segment;
      if (a > end) {
        if (a > t + advance || advance == 0 || group.isNotEmpty) break;
        if (warning == null && _eligible(s) && _warned.add(s)) warning = s;
        continue;
      }
      if (b <= t) continue;
      final inside = a <= t;
      if (inside && seek && !skipOnSeek && _auto(s)) _protected.add(s);
      if (!_eligible(s)) {
        if (inside &&
            notice == null &&
            !_reviewing.contains(s) &&
            (s.skipType == SkipType.skipManually || _protected.contains(s)) &&
            _manual.add(s)) {
          notice = s;
        }
        continue;
      }
      if (s.action == ActionType.mute || speed) {
        if (!inside) continue;
        if (s.action == ActionType.mute) {
          mute = true;
        } else {
          fast = true;
        }
        _activated.add(s);
      } else {
        group.add(s);
        end = math.max(end, b);
      }
      s.hasSkipped = true;
    }
    if (group.isEmpty) return null;
    return (start: t, end: end, items: group);
  }

  int saved(int duration) {
    if (speed) return 0;
    var total = 0, last = 0;
    for (final s in intervals) {
      if (!_auto(s) || s.action != ActionType.skip) continue;
      final end = math.min(duration, s.segment.$2);
      total += math.max(0, end - math.max(last, s.segment.$1));
      last = math.max(last, end);
    }
    return total;
  }
}

/// Remember only changes owned by this session. A user override wins until exit.
class TemporaryValue {
  double? _before, _applied;
  bool _active = false;
  bool get active => _active;
  double? update(double current, double? target) {
    if (target == null) {
      final restore = current == _applied ? _before : null;
      _before = _applied = null;
      _active = false;
      return restore;
    }
    if (_active) return null;
    _active = true;
    if (current == target) return null;
    _before = current;
    return _applied = target;
  }
}
