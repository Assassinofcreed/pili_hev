import 'dart:async' show StreamSubscription, Timer;
import 'dart:math' as math;

import 'package:PiliPlus/common/widgets/dialog/simple_dialog_option.dart';
import 'package:PiliPlus/common/widgets/progress_bar/segment_progress_bar.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/sponsor_block.dart';
import 'package:PiliPlus/http/sponsor_block_label.dart';
import 'package:PiliPlus/models/common/sponsor_block/action_type.dart';
import 'package:PiliPlus/models/common/sponsor_block/segment_model.dart';
import 'package:PiliPlus/models/common/sponsor_block/segment_type.dart';
import 'package:PiliPlus/models/common/sponsor_block/skip_type.dart';
import 'package:PiliPlus/models_new/sponsor_block/segment_item.dart';
import 'package:PiliPlus/utils/duration_utils.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/pages/sponsor_block/skip_engine.dart';
import 'package:PiliPlus/pages/sponsor_block/skip_options.dart';
import 'package:PiliPlus/pages/sponsor_block/skip_settings.dart';
import 'package:flutter/services.dart' show SystemSound, SystemSoundType;
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';

import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';

mixin BlockConfigMixin {
  late final pgcSkipType = Pref.pgcSkipType;
  late final enablePgcSkip = pgcSkipType != SkipType.disable;
  late final enableSponsorBlock = Pref.enableSponsorBlock;
  late final enableBlock = enableSponsorBlock || enablePgcSkip;
  late final blockColor = Pref.blockColor;
  late final blockLimit = Pref.blockLimit * 1000;
  late final blockSettings = Pref.blockSettings;
  late final enableList = blockSettings
      .where((item) => item.second != SkipType.disable)
      .map((item) => item.first.name)
      .toSet();

  Color _getColor(SegmentType segment) => blockColor[segment.index];
}

class AdvanceNotice {
  AdvanceNotice(this.item);
  final SegmentModel item;
}

class RedoNotice {
  RedoNotice(this.jump);
  final Jump jump;
}

mixin BlockMixin on GetxController {
  BlockConfigMixin get blockConfig;
  int _generation = 0;
  bool _ready = false;
  int? _seekTarget;
  int? _jumpTarget;
  final _seekClock = Stopwatch();
  final _jumpClock = Stopwatch();
  final _dmClock = Stopwatch();
  final _dmSeen = <int>{};
  final _volume = TemporaryValue(), _rate = TemporaryValue();
  Player? _bound;
  SkipEngine _engine = SkipEngine();
  SkipOptions skipOptions = SkipOptions.read();
  String? get uploaderId => null;
  bool get hasBlockCards => false;
  int get blockDuration => player?.state.duration.inMilliseconds ?? 0;
  final effectiveDuration = 0.obs;
  final hasDetails = false.obs;
  final cardsVisible = false.obs;
  final _timers = <Object, Timer>{};
  Jump? _recent;
  int _durationHint = 0;
  String? _uid;
  String? _currentBvid;
  final _voted = <String, int>{};
  bool get _pendingUid =>
      isBlock && _uid == null && skipOptions.uploaders.isNotEmpty;
  StreamSubscription<Duration>? _blockListener;
  StreamSubscription<Duration>? get blockListener => _blockListener;
  final _segmentList = <SegmentModel>[];
  final segmentProgressList = <Segment>[].obs;
  late final listKey = GlobalKey<AnimatedListState>();
  late final List<Object> listData = [];
  Rxn<SegmentType>? get videoLabel => null;
  Player? get player;
  bool get autoPlay;
  int? get timeLength;
  bool get preInitPlayer;
  int get currPosInMilliseconds;
  bool get isFullScreen => false;
  bool get isUgc;
  bool get isFileSource => false;
  late final isBlock = isUgc || !blockConfig.enablePgcSkip;

  Future<void> querySponsorBlock({
    required String bvid,
    required int cid,
  }) async {
    resetBlock();
    _currentBvid = bvid;
    refreshUploader();
    final generation = _generation;
    final result = await SponsorBlock.getSkipSegments(bvid: bvid, cid: cid);
    if (isClosed || generation != _generation) return;
    if (result case Success<List<SegmentItemModel>>(:final response)) {
      handleSBData(response);
    }
  }

  void refreshUploader() {
    if (isClosed || !blockConfig.enableSponsorBlock || !isBlock) return;
    final owner = uploaderId;
    if (_uid == owner &&
        _segmentList.any(
          (s) =>
              s.uuid == 'local:intro' &&
              s.segment.$2 == skipOptions.intro(owner),
        )) {
      _index();
      return;
    }
    _uid = owner;
    _segmentList.removeWhere((s) => s.uuid == 'local:intro');
    final intro = skipOptions.intro(_uid);
    if (intro > 0) {
      _segmentList.add(
        SegmentModel(
          uuid: 'local:intro',
          segmentType: SegmentType.intro,
          segment: (0, intro),
          skipType: SkipType.skipOnce,
        ),
      );
    }
    _index();
  }

  void _index() {
    final duration = _ready && blockDuration > 0
        ? blockDuration
        : _durationHint;
    _segmentList.sort();
    _engine
      ..exempt = isBlock && (skipOptions.exempt(_uid) || _pendingUid)
      ..speed = isBlock && skipOptions.enabled('speed')
      ..advance = isBlock && skipOptions.enabled('advance')
          ? (skipOptions.number('lead', 3) * 1000).round()
          : 0
      ..skipOnSeek = !isBlock || skipOptions.enabled('seek')
      ..index(
        _segmentList.where(
          (s) => s.uuid != 'local:intro' || duration > s.segment.$2,
        ),
      );
    hasDetails.value = _segmentList.isNotEmpty;
    final saved = duration > 0 && isBlock && skipOptions.enabled('effective')
        ? _engine.saved(duration)
        : 0;
    effectiveDuration.value = saved > 0 ? duration - saved : 0;
    segmentProgressList.assignAll([
      if (duration > 0)
        for (final e in _segmentList)
          if (e.action != ActionType.full &&
              e.segment.$1 < duration &&
              (e.uuid != 'local:intro' || e.segment.$2 < duration))
            Segment(
              start: e.segment.$1 / duration,
              end: (e.segment.$2 / duration).clamp(0, 1),
              color: blockConfig._getColor(e.segmentType),
            ),
    ]);
  }

  void handleSBData(List<SegmentItemModel> list) {
    if (isClosed) return;
    for (final item in list) {
      if (isBlock && !blockConfig.enableList.contains(item.category)) continue;
      if (item.segment.length < 2 ||
          item.segment.first < 0 ||
          item.segment[1] < item.segment.first) {
        continue;
      }
      if (item.uuid.isNotEmpty &&
          _segmentList.any((s) => s.uuid == item.uuid)) {
        continue;
      }
      if (item.actionType != null &&
          !ActionType.values.any((a) => a.name == item.actionType)) {
        continue;
      }
      final s = SegmentModel.fromItemModel(item, isBlock ? blockConfig : null);
      if (!s.segmentType.toActionType.contains(s.action) && isBlock) continue;
      if (s.action == ActionType.full &&
          (videoLabel?.value == null ||
              videoLabel?.value == SegmentType.aigc)) {
        videoLabel?.value = s.segmentType;
      }
      _segmentList.add(s);
      if ((item.videoDuration ?? 0) > 0) {
        _durationHint = item.videoDuration!.round();
      }
    }
    _index();
  }

  Future<void> initSkip() async {
    if (isClosed || player == null) return;
    cancelBlockListener();
    _ready = true;
    _bound = player;
    skipOptions = SkipOptions.read();
    if (isBlock) {
      refreshUploader();
    } else {
      _index();
    }
    _blockListener = _bound!.stream.position.listen(_onPosChanged);
  }

  void manualBlockSeek(Duration position) {
    _seekTarget = position.inMilliseconds;
    _seekClock
      ..reset()
      ..start();
    _jumpTarget = null;
  }

  void _onPosChanged(Duration position) {
    if (!_ready || isClosed || _bound != player) return;
    final t = position.inMilliseconds;
    if (_segmentList.isEmpty && !_volume.active && !_rate.active) return;
    if (_jumpTarget case final target?) {
      if ((target - t).abs() > 450 && _jumpClock.elapsedMilliseconds < 1500) {
        return;
      }
      _jumpTarget = null;
    }
    final seek = _seekTarget != null && _seekClock.elapsedMilliseconds < 1500;
    if (seek && (_seekTarget! - t).abs() > 500) return;
    _seekTarget = null;
    if (_durationHint != blockDuration && blockDuration > 0) {
      _durationHint = blockDuration;
      _index();
    }
    final jump = _engine.tick(t, seek: seek);
    if (jump != null) {
      _perform(jump);
      return;
    }
    _effects(_engine.mute, _engine.fast);
    if (_engine.notice case final s?) _card(s);
    if (_engine.warning case final s?) _card(AdvanceNotice(s));
  }

  void _effects(bool mute, bool fast) {
    final p = _bound;
    if (p == null) return;
    final volume = _volume.update(p.state.volume, mute ? 0 : null);
    final rate = _rate.update(
      p.state.rate,
      fast ? skipOptions.number('rate', 2) : null,
    );
    if (volume != null) {
      p.setVolume(volume).catchError((Object e) {
        if (kDebugMode) debugPrint('$e');
      });
    }
    if (rate != null) {
      p.setRate(rate).catchError((Object e) {
        if (kDebugMode) debugPrint('$e');
      });
    }
  }

  Future<void> _go(int t) async {
    _seekTarget = null;
    _jumpTarget = t;
    _jumpClock
      ..reset()
      ..start();
    await onSeek(Duration(milliseconds: t));
  }

  Future<void> _perform(Jump jump) async {
    final generation = _generation;
    final target = blockDuration > 0
        ? math.min(blockDuration, jump.end)
        : jump.end;
    if (target <= jump.start) return;
    _effects(false, false);
    try {
      await _go(target);
    } catch (_) {
      _jumpTarget = null;
      return;
    }
    if (generation != _generation || !_ready) return;
    _recent = jump;
    for (final s in jump.items) {
      if (isBlock && Pref.blockTrack && _remote(s)) {
        SponsorBlock.viewedVideoSponsorTime(s.uuid);
      }
      for (final card in listData.toList()) {
        if (card == s || card is AdvanceNotice && card.item == s) {
          onRemoveItem(listData.indexOf(card), card);
        }
      }
    }
    if (isBlock && skipOptions.enabled('sound')) {
      SystemSound.play(SystemSoundType.click);
    }
    if (Pref.blockToast) _card(jump);
  }

  bool _remote(SegmentModel s) => s.uuid.isNotEmpty && s.uuid != 'local:intro';
  void _card(Object item) {
    if (hasBlockCards) {
      onAddItem(item);
    } else if (item is Jump) {
      _showBlockToast('已跳过${item.items.first.segmentType.shortTitle}，可在片段信息撤销');
    }
  }

  Future<void> undoJump(Jump jump) async {
    _engine.undo(jump);
    _seekTarget = null;
    await _go(jump.start);
    if (_recent == jump) _card(RedoNotice(jump));
  }

  Future<void> onSkip(SegmentModel item, {bool isSkip = true}) async {
    if (item.action == ActionType.full) return;
    if (!isSkip || item.action == ActionType.poi) {
      await onSeek(Duration(milliseconds: item.segment.$1));
      return;
    }
    final t = currPosInMilliseconds;
    if (item.action == ActionType.mute || _engine.speed) {
      _engine.activate(item);
      if (!item.segment.contains(t)) {
        await _go(item.segment.$1);
      } else {
        _onPosChanged(Duration(milliseconds: t));
      }
      return;
    }
    item.hasSkipped = true;
    await _perform((
      start: item.segment.contains(t) ? t : item.segment.$1,
      end: item.segment.$2,
      items: [item],
    ));
  }

  int? dmTarget(String text, {bool tap = false}) {
    if (!isUgc ||
        !blockConfig.enableSponsorBlock ||
        !skipOptions.enabled('dm') ||
        tap && !skipOptions.enabled('tap')) {
      return null;
    }
    return skipOptions.target(text, currPosInMilliseconds, blockDuration);
  }

  bool autoDanmaku(String text, int id) {
    if (!_ready ||
        !skipOptions.enabled('auto') ||
        _engine.exempt ||
        _dmSeen.contains(id) ||
        (_dmClock.isRunning && _dmClock.elapsedMilliseconds < 3000)) {
      return false;
    }
    final target = dmTarget(text);
    if (target == null) return false;
    _dmSeen.add(id);
    _dmClock
      ..reset()
      ..start();
    _go(target);
    return true;
  }

  void onAddItem(Object item) {
    if (listData.contains(item)) return;
    listData.insert(0, item);
    cardsVisible.value = true;
    listKey.currentState?.insertItem(0);
    _timers[item] = Timer(
      Duration(seconds: skipOptions.number('seconds', 4).round()),
      () => onRemoveItem(listData.indexOf(item), item),
    );
  }

  void onRemoveItem(int index, Object item) {
    if (index < 0 || index >= listData.length || listData[index] != item) {
      return;
    }
    _timers.remove(item)?.cancel();
    listData.removeAt(index);
    cardsVisible.value = listData.isNotEmpty;
    listKey.currentState?.removeItem(
      index,
      (context, animation) => buildItem(item, animation),
    );
  }

  Widget buildItem(Object item, Animation<double> animation) =>
      throw UnimplementedError();
  Future<void>? onSeek(Duration duration);
  void _showBlockToast(String msg) {
    SmartDialog.showToast(
      msg,
      alignment: isFullScreen ? const Alignment(0, 0.7) : null,
    );
  }

  static List<SegmentType> eligibleCategoryVotes(SegmentModel segment) {
    if (segment.action == ActionType.full) return const [];
    return SegmentType.values
        .where(
          (e) =>
              e != SegmentType.aigc && e.toActionType.contains(segment.action),
        )
        .toList();
  }

  void _invalidateLabelCache({bool fallbackClear = false}) {
    if (_currentBvid != null) {
      SponsorBlockLabelService.instance.invalidate(_currentBvid);
    } else if (fallbackClear) {
      SponsorBlockLabelService.instance.clear();
    }
  }

  void _showVoteDialog(SegmentModel segment) {
    final voted = _voted[segment.uuid];
    final categories = eligibleCategoryVotes(segment);
    showDialog(
      context: Get.context!,
      builder: (context) => SimpleDialog(
        clipBehavior: .hardEdge,
        contentPadding: const .symmetric(vertical: 10),
        children: [
          DialogOption(
            child: Text(
              voted == 1 ? '撤销「准确」投票' : '标记准确',
              style: const TextStyle(fontSize: 14),
            ),
            onPressed: () {
              Get.back();
              _doVote(segment, voted == 1 ? 20 : 1);
            },
          ),
          DialogOption(
            child: Text(
              voted == 0 ? '撤销「有误」投票' : '标记有误',
              style: const TextStyle(fontSize: 14),
            ),
            onPressed: () {
              Get.back();
              _doVote(segment, voted == 0 ? 20 : 0);
            },
          ),
          if (voted == null)
            DialogOption(
              child: const Text('撤销投票', style: TextStyle(fontSize: 14)),
              onPressed: () {
                Get.back();
                _doVote(segment, 20);
              },
            ),
          if (categories.length > 1)
            DialogOption(
              child: const Text('更改类别', style: TextStyle(fontSize: 14)),
              onPressed: () {
                Get.back();
                _showCategoryDialog(segment);
              },
            ),
        ],
      ),
    );
  }

  void _doVote(SegmentModel segment, int type) =>
      SponsorBlock.voteOnSponsorTime(
        uuid: segment.uuid,
        type: type,
      ).then((i) {
        if (i.isSuccess) {
          if (type == 20) {
            _voted.remove(segment.uuid);
            SmartDialog.showToast('已撤销投票');
          } else {
            _voted[segment.uuid] = type;
            SmartDialog.showToast('投票成功');
          }
          _invalidateLabelCache(fallbackClear: segment.action == ActionType.full);
        } else {
          SmartDialog.showToast('投票失败: $i');
        }
      });

  void _showCategoryDialog(SegmentModel segment) {
    final categories = eligibleCategoryVotes(segment);
    showDialog(
      context: Get.context!,
      builder: (context) => SimpleDialog(
        clipBehavior: .hardEdge,
        contentPadding: const .symmetric(vertical: 10),
        children: categories
            .map(
              (item) => ListTile(
                dense: true,
                onTap: () {
                  Get.back();
                  SponsorBlock.voteOnSponsorTime(
                    uuid: segment.uuid,
                    category: item,
                  ).then((i) {
                    if (i.isSuccess) {
                      _invalidateLabelCache(
                        fallbackClear: segment.action == ActionType.full,
                      );
                    }
                    SmartDialog.showToast(
                      '类别更改${i.isSuccess ? '成功' : '失败: $i'}',
                    );
                  });
                },
                title: Text.rich(
                  TextSpan(
                    children: [
                      WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: Container(
                          height: 10,
                          width: 10,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: blockConfig._getColor(item),
                          ),
                        ),
                        style: const TextStyle(fontSize: 14, height: 1),
                      ),
                      TextSpan(
                        text: ' ${item.title}',
                        style: const TextStyle(fontSize: 14, height: 1),
                      ),
                    ],
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  Widget skipCard(Object value) {
    final item = switch (value) {
      Jump j => j.items.first,
      AdvanceNotice n => n.item,
      RedoNotice n => n.jump.items.first,
      _ => value as SegmentModel,
    };
    final label = item.segmentType.shortTitle;
    final text = switch (value) {
      Jump _ => '已跳过$label · 撤销',
      AdvanceNotice _ => '即将进入$label',
      RedoNotice _ => '重新跳过$label',
      _ =>
        '${item.action == ActionType.mute
            ? "静音"
            : _engine.speed
            ? "倍速"
            : "跳过"} · $label',
    };
    return Material(
      color: const Color(0xff202124)
          .withValues(alpha: skipOptions.number('opacity', 0.9)),
      borderRadius: BorderRadius.circular(20),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: InkWell(
              onTap: () {
                onRemoveItem(listData.indexOf(value), value);
                switch (value) {
                  case Jump j:
                    undoJump(j);
                  case RedoNotice n:
                    _perform(n.jump);
                  case AdvanceNotice _:
                    showSBDetail();
                  default:
                    onSkip(item);
                }
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
              ),
            ),
          ),
          if (_remote(item) && !skipOptions.enabled('compact'))
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: '投票',
              onPressed: () => _showVoteDialog(item),
              icon: const Icon(
                Icons.how_to_vote_outlined,
                size: 17,
                color: Colors.white,
              ),
            ),
        ],
      ),
    );
  }

  void showSBDetail() {
    final points = _segmentList
        .where((s) => s.action != ActionType.full)
        .toList();
    final pos = currPosInMilliseconds;
    final prev = points.where((s) => s.segment.$1 < pos - 500).lastOrNull;
    final next = points.where((s) => s.segment.$1 > pos).firstOrNull;
    final highlight = points
        .where((s) => s.action == ActionType.poi)
        .firstOrNull;
    void go(SegmentModel s) {
      Get.back();
      onSeek(Duration(milliseconds: s.segment.$1));
    }

    showDialog(
      context: Get.context!,
      builder: (ctx) => SimpleDialog(
        title: const Text('片段信息'),
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              IconButton(
                tooltip: '上一段',
                onPressed: prev == null ? null : () => go(prev),
                icon: const Icon(Icons.skip_previous),
              ),
              if (highlight != null)
                TextButton(
                  onPressed: () => go(highlight),
                  child: const Text('精彩时刻'),
                ),
              IconButton(
                tooltip: '下一段',
                onPressed: next == null ? null : () => go(next),
                icon: const Icon(Icons.skip_next),
              ),
              if (_recent case final jump?)
                TextButton(
                  onPressed: () {
                    Get.back();
                    undoJump(jump);
                  },
                  child: const Text('撤销跳过'),
                ),
            ],
          ),
          if (isBlock && uploaderId != null)
            ListTile(
              title: const Text('UP 主跳过规则'),
              subtitle: Text('UID $uploaderId'),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () async {
                if (await editUploader(ctx, skipOptions, uploaderId)) {
                  await skipOptions.save();
                  if (ctx.mounted) Navigator.pop(ctx);
                  refreshUploader();
                }
              },
            ),
          for (final s in _segmentList)
            ListTile(
              dense: true,
              title: Text(
                s.uuid == 'local:intro' ? 'UP 主片头' : s.segmentType.title,
              ),
              leading: Icon(
                Icons.circle,
                size: 12,
                color: blockConfig._getColor(s.segmentType),
              ),
              subtitle: Text(
                s.action == ActionType.full
                    ? '整片标签'
                    : '${DurationUtils.formatDuration(s.segment.$1 / 1000)} · ${s.action.title}',
              ),
              onTap: _remote(s) ? () => _showVoteDialog(s) : null,
              trailing: s.action == ActionType.full
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.play_arrow),
                      onPressed: () {
                        Get.back();
                        onSkip(s, isSkip: s.skipType != SkipType.showOnly);
                      },
                    ),
            ),
        ],
      ),
    );
  }

  void cancelBlockListener() {
    _ready = false;
    _blockListener?.cancel();
    _blockListener = null;
    _effects(false, false);
    _bound = null;
  }

  void resetBlock() {
    _generation++;
    cancelBlockListener();
    _seekTarget = _jumpTarget = null;
    _durationHint = 0;
    _recent = null;
    _uid = null;
    _currentBvid = null;
    _voted.clear();
    _engine = SkipEngine();
    _dmSeen.clear();
    _dmClock.stop();
    videoLabel?.value = null;
    _segmentList.clear();
    segmentProgressList.clear();
    effectiveDuration.value = 0;
    hasDetails.value = false;
    for (final item in listData.toList()) {
      onRemoveItem(listData.indexOf(item), item);
    }
  }

  @override
  void onClose() {
    resetBlock();
    super.onClose();
  }
}
