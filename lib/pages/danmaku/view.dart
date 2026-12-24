import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:ui' as ui show Image;

import 'package:PiliPlus/grpc/bilibili/community/service/dm/v1.pb.dart';
import 'package:PiliPlus/pages/danmaku/controller.dart';
import 'package:PiliPlus/pages/danmaku/danmaku_model.dart';
import 'package:PiliPlus/pages/danmaku/danmaku_mask_layer.dart';
import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/plugin/pl_player/models/play_status.dart';
import 'package:PiliPlus/plugin/pl_player/utils/danmaku_options.dart';
import 'package:PiliPlus/models_new/video/video_play_info/danmaku_mask.dart';
import 'package:PiliPlus/utils/danmaku_utils.dart';
import 'package:PiliPlus/utils/danmaku_mask/webmask_session.dart';
import 'package:PiliPlus/utils/danmaku_mask/local_person_mask_session.dart';
import 'package:PiliPlus/utils/danmaku_mask/local_face_mask_session.dart';
import 'package:PiliPlus/utils/danmaku_mask/local_mask_session.dart';
import 'package:PiliPlus/utils/danmaku_mask/local_video_frame.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:canvas_danmaku/canvas_danmaku.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:get/get.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// 传入播放器控制器，监听播放进度，加载对应弹幕
class PlDanmaku extends StatefulWidget {
  final bool Function(String, int)? autoSkip;
  final int cid;
  final PlPlayerController playerController;
  final bool isPipMode;
  final bool isFullScreen;
  final bool isFileSource;
  final Size size;
  final DanmakuMaskInfo? mask;

  const PlDanmaku({
    super.key,
    required this.cid,
    this.autoSkip,
    required this.playerController,
    this.isPipMode = false,
    required this.isFullScreen,
    required this.isFileSource,
    required this.size,
    this.mask,
  });

  @override
  State<PlDanmaku> createState() => _PlDanmakuState();

  bool get notFullscreen => !isFullScreen || isPipMode;
}

class _PlDanmakuState extends State<PlDanmaku>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  PlPlayerController get playerController => widget.playerController;

  late final PlDanmakuController _plDanmakuController;
  DanmakuController<DanmakuExtra>? _controller;
  int latestAddedPosition = -1;
  bool _loggedEarlySpecialDanmaku = false;
  WebMaskSession? _maskSession;
  LocalMaskSession? _localMaskSession;
  final ValueNotifier<ui.Image?> _maskPicture = ValueNotifier(null);
  bool _foreground = true;
  late final Ticker _maskTicker;
  late final Stopwatch _maskClock;
  int _maskBasePositionMs = 0;
  int _lastMaskFrame = -1;

  ValueListenable<Matrix4>? get _videoTransform =>
      DanmakuMaskTransformScope.maybeOf(context);

  @override
  void initState() {
    super.initState();
    if (kDebugMode) {
      debugPrint(
        '[PlDanmaku] init state=${identityHashCode(this)} cid=${widget.cid} '
        'fileSource=${widget.isFileSource} fullScreen=${widget.isFullScreen} '
        'pip=${widget.isPipMode}',
      );
    }
    _plDanmakuController = PlDanmakuController(
      widget.cid,
      playerController,
      widget.isFileSource,
    );
    _maskClock = Stopwatch();
    _maskTicker = createTicker(_onMaskTick);
    WidgetsBinding.instance.addObserver(this);
    DanmakuOptions.danmakuFaceMask.addListener(_onMaskSettingChanged);
    _updateMaskSession();
    if (playerController.enableShowDanmaku.value) {
      if (widget.isFileSource) {
        _plDanmakuController.initFileDmIfNeeded();
      } else {
        _plDanmakuController.queryDanmaku(
          DmUtils.calcSegment(playerController.positionInMilliseconds),
        );
      }
    }
    playerController
      ..addStatusLister(playerListener)
      ..addPositionListener(videoPositionListen);
  }

  @override
  void didUpdateWidget(PlDanmaku oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mask != widget.mask ||
        oldWidget.cid != widget.cid ||
        oldWidget.isFileSource != widget.isFileSource) {
      _updateMaskSession();
    }
    if (oldWidget.isPipMode != widget.isPipMode) {
      _localMaskSession?.invalidate();
    }
    if (oldWidget.notFullscreen != widget.notFullscreen &&
        !DanmakuOptions.sameFontScale) {
      _controller?.updateOption(
        DanmakuOptions.get(
          notFullscreen: widget.notFullscreen,
          speed: playerController.playbackSpeed,
        ),
      );
    }
  }

  // 播放器状态监听
  void playerListener(PlayerStatus status) {
    if (_controller case final controller?) {
      if (status.isPlaying) {
        controller.resume();
      } else {
        controller.pause();
      }
    }
    if (status.isPlaying) {
      if (_maskSession != null || _localMaskSession != null) {
        _maskClock
          ..reset()
          ..start();
        if (!_maskTicker.isActive) _maskTicker.start();
      }
    } else {
      _localMaskSession?.invalidate(preservePicture: true);
      _maskTicker.stop();
      _maskBasePositionMs = _estimatedMaskPositionMs;
      _maskClock
        ..stop()
        ..reset();
    }
  }

  @pragma('vm:notify-debugger-on-exception')
  void videoPositionListen(Duration position) {
    if ((position.inMilliseconds - _estimatedMaskPositionMs).abs() > 500) {
      _localMaskSession?.invalidate();
    }
    _maskBasePositionMs = position.inMilliseconds;
    _maskClock
      ..stop()
      ..reset();
    if ((_maskSession != null || _localMaskSession != null) &&
        playerController.playerStatus.isPlaying) {
      _maskClock.start();
    }
    _lastMaskFrame = -1;
    _updateMaskPosition();
    if (_controller == null || !playerController.enableShowDanmaku.value) {
      return;
    }

    if (!playerController.showDanmaku && !widget.isPipMode) {
      return;
    }

    if (!playerController.playerStatus.isPlaying) {
      return;
    }

    int currentPosition = position.inMilliseconds;
    currentPosition -= currentPosition % 100; //取整百的毫秒数
    if (currentPosition == latestAddedPosition) {
      return;
    }
    latestAddedPosition = currentPosition;

    List<DanmakuElem>? currentDanmakuList = _plDanmakuController
        .getCurrentDanmaku(currentPosition);
    if (currentDanmakuList != null) {
      final blockColorful = DanmakuOptions.blockColorful;
      final danmakuWeight = DanmakuOptions.danmakuWeight;
      for (DanmakuElem e in currentDanmakuList) {
        if (e.weight < danmakuWeight) continue;
        if (e.mode == 7) {
          if (kDebugMode &&
              !_loggedEarlySpecialDanmaku &&
              currentPosition <= 10000) {
            _loggedEarlySpecialDanmaku = true;
            debugPrint(
              '[PlDanmaku] early special danmaku state=${identityHashCode(this)} '
              'cid=${widget.cid} position=$currentPosition progress=${e.progress} '
              'mode=${e.mode} contentLength=${e.content.length}',
            );
          }
          try {
            _controller!.addDanmaku(
              SpecialDanmakuContentItem.fromList(
                DmUtils.decimalToColor(e.color),
                e.fontsize.toDouble(),
                jsonDecode(e.content.replaceAll('\n', '\\n')),
                extra: VideoDanmaku(
                  id: e.id.toInt(),
                  mid: e.midHash,
                  like: e.likeCount.toInt(),
                ),
              ),
            );
          } catch (_) {}
        } else {
          if (widget.autoSkip?.call(e.content, e.id.toInt()) == true) return;
          final displayCount = e.count > Pref.mergeDanmakuMarkThreshold
              ? e.count
              : null;
          final countPosition = displayCount == null
              ? DanmakuCountPosition.hidden
              : switch (Pref.mergeDanmakuMarkPosition) {
                  0 => DanmakuCountPosition.hidden,
                  2 => DanmakuCountPosition.tail,
                  _ => DanmakuCountPosition.head,
                };
          final scale = !widget.isFullScreen || widget.isPipMode
              ? DanmakuOptions.danmakuFontScale
              : DanmakuOptions.danmakuFontScaleFS;
          final itemFontSize = e.count > 1 && e.fontsize > 0
              ? e.fontsize.toDouble() * scale
              : null;
          _controller!.addDanmaku(
            DanmakuContentItem(
              e.content,
              color: blockColorful
                  ? Colors.white
                  : DmUtils.decimalToColor(e.color),
              type: DmUtils.getPosition(e.mode),
              isColorful:
                  playerController.showVipDanmaku &&
                  e.colorful == DmColorfulType.VipGradualColor,
              count: displayCount,
              countPosition: countPosition,
              fontSize: itemFontSize,
              selfSend: e.isSelf,
              extra: VideoDanmaku(
                id: e.id.toInt(),
                mid: e.midHash,
                like: e.likeCount.toInt(),
              ),
            ),
          );
        }
      }
    }
  }

  void _updateMaskSession() {
    _maskBasePositionMs = _estimatedMaskPositionMs;
    _disposeMaskSessions();
    _maskTicker.stop();
    _maskClock
      ..stop()
      ..reset();
    _lastMaskFrame = -1;
    if (!DanmakuOptions.danmakuFaceMask.value) {
      return;
    }
    if (!widget.isFileSource && widget.mask?.cid == widget.cid) {
      _maskSession = WebMaskSession(widget.mask!)
        ..picture.addListener(_onMaskPictureChanged);
    }
    if (Platform.isAndroid) {
      // This diagnostic branch preserves legacy inference for an A/B baseline.
      if (const bool.fromEnvironment('pili.localMask.faceBaseline')) {
        _localMaskSession = LocalFaceMaskSession(
          cid: widget.cid,
          collectTimings: true,
          capture: () async {
            final player = playerController.videoPlayerController;
            if (player == null || player.disposed) return null;
            return LocalVideoFrame.capture(player.handle);
          },
        );
      } else {
        _localMaskSession = LocalPersonMaskSession(
          cid: widget.cid,
          playerHandle: () {
            final player = playerController.videoPlayerController;
            if (player == null || player.disposed) return null;
            return player.handle;
          },
          onFallback: () => SmartDialog.showToast('已切换为人脸防挡以保持流畅'),
        );
      }
      _localMaskSession!.picture.addListener(_onMaskPictureChanged);
    }
    if (playerController.playerStatus.isPlaying) {
      _maskClock.start();
      _maskTicker.start();
    }
    _updateMaskPosition();
  }

  void _onMaskTick(Duration _) => _updateMaskPosition();

  void _onMaskPictureChanged() {
    final official = _maskSession?.picture.value;
    if (official != null) {
      _maskPicture.value = official;
      if (_localMaskSession?.picture.value != null) {
        _localMaskSession?.invalidate();
      }
    } else {
      _maskPicture.value = _localMaskSession?.picture.value;
    }
  }

  void _disposeMaskSessions() {
    _maskPicture.value = null;
    _maskSession?.picture.removeListener(_onMaskPictureChanged);
    _localMaskSession?.picture.removeListener(_onMaskPictureChanged);
    _maskSession?.dispose();
    _localMaskSession?.dispose();
    _maskSession = null;
    _localMaskSession = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) _localMaskSession?.invalidate();
  }

  void _onMaskSettingChanged() => _updateMaskSession();

  int get _estimatedMaskPositionMs =>
      _maskBasePositionMs +
      (_maskClock.isRunning
          ? (_maskClock.elapsedMicroseconds *
                    playerController.playbackSpeed /
                    1000)
                .round()
          : 0);

  void _updateMaskPosition() {
    final session = _maskSession;
    if (session != null) {
      final positionMs = _estimatedMaskPositionMs;
      final fps = widget.mask!.fps.clamp(1, 120);
      final frame = positionMs * fps ~/ 1000;
      if (frame != _lastMaskFrame) {
        _lastMaskFrame = frame;
        unawaited(session.update(positionMs));
      }
    }
    final local = _localMaskSession;
    if (local == null) return;
    final officialUnavailable = session == null || session.failed.value;
    final shouldRun =
        officialUnavailable &&
        session?.picture.value == null &&
        _foreground &&
        !widget.isPipMode &&
        playerController.playerStatus.isPlaying &&
        playerController.enableShowDanmaku.value;
    local.setActive(
      shouldRun,
      preservePicture:
          !playerController.playerStatus.isPlaying &&
          _foreground &&
          !widget.isPipMode &&
          playerController.enableShowDanmaku.value &&
          session?.picture.value == null,
    );
    if (shouldRun) {
      unawaited(local.update());
    } else if (local.picture.value != null &&
        (!_foreground ||
            widget.isPipMode ||
            !playerController.enableShowDanmaku.value ||
            session?.picture.value != null)) {
      local.invalidate();
    }
  }

  @override
  void dispose() {
    if (kDebugMode) {
      debugPrint(
        '[PlDanmaku] dispose state=${identityHashCode(this)} cid=${widget.cid}',
      );
    }
    playerController
      ..removePositionListener(videoPositionListen)
      ..removeStatusLister(playerListener);
    _maskTicker
      ..stop()
      ..dispose();
    WidgetsBinding.instance.removeObserver(this);
    _disposeMaskSessions();
    _maskPicture.dispose();
    _maskClock.stop();
    DanmakuOptions.danmakuFaceMask.removeListener(_onMaskSettingChanged);
    _plDanmakuController.dispose();
    _controller = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final option = DanmakuOptions.get(
      notFullscreen: widget.notFullscreen,
      speed: playerController.playbackSpeed,
    );
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final videoRect = playerController.videoController?.rect;
    if (videoRect == null) return _buildDanmaku(option);
    return ValueListenableBuilder<bool>(
      valueListenable: DanmakuOptions.danmakuFaceMask,
      builder: (context, enabled, _) => ValueListenableBuilder<Rect?>(
        valueListenable: videoRect,
        builder: (context, rect, _) => Obx(() {
          final fit = playerController.videoFit.value;
          final flipX = playerController.flipX.value;
          final flipY = playerController.flipY.value;
          final sourceSize = rect == null
              ? Size.zero
              : Size(
                  fit.aspectRatio == null
                      ? rect.width / dpr
                      : rect.height / dpr * fit.aspectRatio!,
                  rect.height / dpr,
                );
          final danmaku = AnimatedOpacity(
            opacity: playerController.enableShowDanmaku.value
                ? playerController.danmakuOpacity.value
                : 0,
            duration: const Duration(milliseconds: 100),
            child: DanmakuScreen<DanmakuExtra>(
              createdController: (e) {
                if (kDebugMode) {
                  debugPrint(
                    '[PlDanmaku] created canvas controller state=${identityHashCode(this)} '
                    'cid=${widget.cid} controller=${identityHashCode(e)}',
                  );
                }
                playerController.danmakuController = _controller = e;
              },
              option: option,
              size: widget.size,
            ),
          );
          return ValueListenableBuilder<ui.Image?>(
            valueListenable: _maskPicture,
            builder: (context, image, _) => DanmakuMaskLayer(
              image: enabled ? image : null,
              sourceSize: sourceSize,
              fit: fit.boxFit,
              flipX: flipX,
              flipY: flipY,
              transform: _videoTransform,
              child: danmaku,
            ),
          );
        }),
      ),
    );
  }

  Widget _buildDanmaku(DanmakuOption option) => Obx(
    () => AnimatedOpacity(
      opacity: playerController.enableShowDanmaku.value
          ? playerController.danmakuOpacity.value
          : 0,
      duration: const Duration(milliseconds: 100),
      child: DanmakuScreen<DanmakuExtra>(
        createdController: (e) =>
            playerController.danmakuController = _controller = e,
        option: option,
        size: widget.size,
      ),
    ),
  );
}
