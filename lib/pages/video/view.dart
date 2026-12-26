import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' show max, min;

import 'package:PiliPlus/build_config.dart';
import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/flutter/pop_scope.dart';
import 'package:PiliPlus/common/widgets/icon/custom_icons.dart';
import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/common/widgets/sponsor_block_label.dart';
import 'package:PiliPlus/common/widgets/keep_alive_wrapper.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/pili_glass.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/pili_playback_diagnostics.dart';
import 'package:PiliPlus/common/widgets/route_aware_mixin.dart';
import 'package:PiliPlus/common/widgets/seamless_video_transition.dart';
import 'package:PiliPlus/common/widgets/scaffold/mini_scaffold.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/common/widgets/scroll_behavior.dart'
    show NoOverscrollIndicator;
import 'package:PiliPlus/common/widgets/scroll_physics.dart'
    show tabBarView, platformAlwaysClampingPhysics, platformClampingPhysics;
import 'package:PiliPlus/common/widgets/simple_app_bar.dart';
import 'package:PiliPlus/common/widgets/svg/play_icon.dart';
import 'package:PiliPlus/models/common/episode_panel_type.dart';
import 'package:PiliPlus/models/common/pgc_episode_type.dart';
import 'package:PiliPlus/models_new/pgc/pgc_info_model/result.dart';
import 'package:PiliPlus/models_new/video/video_stein_edgeinfo/choice.dart';
import 'package:PiliPlus/models_new/video/video_tag/data.dart';
import 'package:PiliPlus/pages/common/common_intro_controller.dart';
import 'package:PiliPlus/pages/danmaku/view.dart';
import 'package:PiliPlus/pages/episode_panel/view.dart';
import 'package:PiliPlus/pages/video/ai_conclusion/view.dart';
import 'package:PiliPlus/pages/video/controller.dart';
import 'package:PiliPlus/pages/video/introduction/local/controller.dart';
import 'package:PiliPlus/pages/video/introduction/local/view.dart';
import 'package:PiliPlus/pages/video/introduction/pgc/controller.dart';
import 'package:PiliPlus/pages/video/introduction/pgc/view.dart';
import 'package:PiliPlus/pages/video/introduction/pgc/widgets/intro_detail.dart';
import 'package:PiliPlus/pages/video/introduction/pgc/widgets/season.dart'
    as pgc;
import 'package:PiliPlus/pages/video/introduction/ugc/controller.dart';
import 'package:PiliPlus/pages/video/introduction/ugc/view.dart';
import 'package:PiliPlus/pages/video/introduction/ugc/widgets/page.dart';
import 'package:PiliPlus/pages/video/introduction/ugc/widgets/season.dart'
    as ugc;
import 'package:PiliPlus/pages/video/member/controller.dart';
import 'package:PiliPlus/pages/video/member/view.dart';
import 'package:PiliPlus/pages/video/related/view.dart';
import 'package:PiliPlus/pages/video/reply/controller.dart';
import 'package:PiliPlus/pages/video/reply/view.dart';
import 'package:PiliPlus/pages/video/view_point/view.dart';
import 'package:PiliPlus/pages/video/widgets/header_control.dart';
import 'package:PiliPlus/pages/video/widgets/intro_layout.dart';
import 'package:PiliPlus/pages/video/widgets/player_focus.dart';
import 'package:PiliPlus/pages/video/widgets/player_menu_layout.dart';
import 'package:PiliPlus/pages/video/widgets/player_overlay_layout.dart';
import 'package:PiliPlus/pages/video/widgets/video_cover_layout.dart';
import 'package:PiliPlus/pages/video/widgets/video_header.dart';
import 'package:PiliPlus/pages/video/widgets/video_layout_v.dart';
import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/plugin/pl_player/models/fullscreen_mode.dart'
    show kScreenRatio;
import 'package:PiliPlus/plugin/pl_player/models/play_repeat.dart';
import 'package:PiliPlus/plugin/pl_player/models/play_status.dart';
import 'package:PiliPlus/plugin/pl_player/utils/fullscreen.dart';
import 'package:PiliPlus/plugin/pl_player/utils/pili_video_draw_policy.dart';
import 'package:PiliPlus/plugin/pl_player/view/view.dart';
import 'package:PiliPlus/plugin/pl_player/widgets/pili_filtered_video_surface.dart';
import 'package:PiliPlus/plugin/pl_player/widgets/pili_video_texture.dart';
import 'package:PiliPlus/services/service_locator.dart';
import 'package:PiliPlus/services/shutdown_timer_service.dart'
    show shutdownTimerService;
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/android/bindings.g.dart';
import 'package:PiliPlus/utils/extension/context_ext.dart';
import 'package:PiliPlus/utils/extension/num_ext.dart';
import 'package:PiliPlus/utils/extension/scroll_controller_ext.dart';
import 'package:PiliPlus/utils/extension/theme_ext.dart';
import 'package:PiliPlus/utils/image_utils.dart';
import 'package:PiliPlus/utils/max_screen_size.dart';
import 'package:PiliPlus/utils/mobile_observer.dart';
import 'package:PiliPlus/utils/num_utils.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/theme_utils.dart';
import 'package:extended_nested_scroll_view/extended_nested_scroll_view.dart';
import 'package:flutter/foundation.dart'
    show ValueListenable, clampDouble, kDebugMode;
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:screen_brightness_platform_interface/screen_brightness_platform_interface.dart';

class _LandscapeFullscreenFilteredInput {
  const _LandscapeFullscreenFilteredInput({
    required this.guard,
    required this.description,
    required this.fit,
    required this.flipX,
    required this.flipY,
    required this.child,
  });

  final FullscreenFilteredScaleGuard guard;
  final PiliVideoDrawDescription description;
  final BoxFit fit;
  final bool flipX;
  final bool flipY;
  final Widget child;
}

const _kIconShaows = [Shadow(blurRadius: 1.5, color: Colors.black)];

class VideoDetailPageV extends StatefulWidget {
  const VideoDetailPageV({super.key});

  @override
  State<VideoDetailPageV> createState() => _VideoDetailPageVState();
}

class _VideoDetailPageVState extends State<VideoDetailPageV>
    with
        RouteAware,
        RouteAwareMixin,
        WidgetsBindingObserver,
        TickerProviderStateMixin {
  final heroTag = Get.arguments['heroTag'];
  final String? seamlessTransitionTag =
      PiliPlaybackDiagnostics.disableSeamlessEntry
      ? null
      : Get.arguments['seamlessTransitionTag'];
  bool _mountSeamlessPlayer = false;
  bool _showSeamlessSnapshot = false;
  bool _seamlessDeferredContentReady = false;
  bool _seamlessSecondaryPanelsReady = false;
  bool _seamlessGlassBarReady = false;
  bool _seamlessRetryAvailable = false;
  late final VideoController? _seamlessPreviousVideoController;
  VideoController? _seamlessWatchedVideoController;
  int _seamlessPlaybackAttempt = 0;
  late final AnimationController _seamlessSnapshotOpacity;
  late final Future<void> _seamlessTransitionFinished;
  Completer<void>? _seamlessPlayerInitGate;
  ValueListenable<bool>? _seamlessReturningListenable;
  Timer? _seamlessFallbackTimer;
  AnimationController? _landscapeFullscreenTransition;
  AnimationController? _landscapeFullscreenOverlayTransition;
  StreamSubscription<bool>? _landscapeFullscreenSubscription;
  Timer? _landscapeFullscreenOverlayCleanupTimer;
  static const _landscapeFullscreenOverlayTimeout = Duration(
    milliseconds: 700,
  );
  Size? _landscapeFullscreenViewport;
  EdgeInsets? _landscapeFullscreenPadding;
  final _landscapeFullscreenPlayerKey = GlobalKey();
  TransformationController? _landscapeVideoTransformation;
  OverlayEntry? _landscapeFullscreenOverlayEntry;
  Rect? _landscapeFullscreenOverlaySource;
  Rect? _landscapeFullscreenOverlayTarget;
  bool _landscapeFullscreenOverlayTargetFullscreen = false;
  VideoController? _landscapeFullscreenFilteredController;
  FullscreenFilteredScaleGuard? _landscapeFullscreenFilteredGuard;
  BoxFit? _landscapeFullscreenFilteredFit;
  bool _landscapeFullscreenFilteredFlipX = false;
  bool _landscapeFullscreenFilteredFlipY = false;
  Widget? _landscapeFullscreenFilteredInput;
  PiliVideoDrawDescription? _landscapeFullscreenFilteredDescription;
  PiliVideoDrawDescriptionController? _landscapeVideoDrawDescription;
  Worker? _landscapeVideoFitWorker;
  String? _lastLandscapeStableDrawLog;
  late final PiliVideoDrawStrategy _landscapeVideoDrawStrategy;

  late final VideoDetailController videoDetailController;
  late final VideoReplyController _videoReplyController;
  PlPlayerController? plPlayerController;
  SeamlessTransitionMode? _seamlessTransitionMode;

  // intro ctr
  late final CommonIntroController introController;
  late final UgcIntroController ugcIntroController;
  late final PgcIntroController pgcIntroController;
  late final LocalIntroController localIntroController;

  // dart format off
  CommonIntroController _initIntroCtr() {
    if (videoDetailController.isFileSource) {
      return localIntroController = Get.put(LocalIntroController(), tag: heroTag);
    } else if (videoDetailController.isUgc) {
      return ugcIntroController = Get.put(UgcIntroController(), tag: heroTag);
    } else {
      return pgcIntroController = Get.put(PgcIntroController(), tag: heroTag);
    }
  }
  // dart format on

  bool get autoExitFullscreen =>
      videoDetailController.plPlayerController.autoExitFullscreen;

  bool get autoPlayEnable =>
      videoDetailController.plPlayerController.autoPlayEnable;

  bool get enableVerticalExpand =>
      videoDetailController.plPlayerController.enableVerticalExpand;

  bool get pipNoDanmaku =>
      videoDetailController.plPlayerController.pipNoDanmaku;

  bool get _useFilteredAllStates =>
      _landscapeVideoDrawStrategy.usesSharedDescription;

  bool get _useFilteredOverlay =>
      _landscapeVideoDrawStrategy.usesFilteredOverlay;

  bool isShowing = true;

  bool get isFullScreen =>
      videoDetailController.plPlayerController.isFullScreen.value;

  bool get _shouldShowSeasonPanel {
    if (videoDetailController.isFileSource ||
        isPortrait ||
        !videoDetailController.plPlayerController.horizontalSeasonPanel) {
      return false;
    }
    if (videoDetailController.isUgc) {
      return ugcIntroController.videoDetail.value.hasSeasonOrParts;
    }
    return pgcIntroController.pgcItem.hasEpisodesOrSeasons;
  }

  final videoReplyPanelKey = GlobalKey(debugLabel: 'videoReplyPanelKey');
  final videoRelatedKey = GlobalKey(debugLabel: 'videoRelatedKey');
  final videoIntroKey = GlobalKey(debugLabel: 'videoIntroKey');

  @override
  void initState() {
    super.initState();

    _seamlessTransitionMode = SeamlessVideoTransitionCoordinator.instance
        .modeFor(seamlessTransitionTag);
    _showSeamlessSnapshot = SeamlessVideoTransitionCoordinator.instance
        .hasEntryCover(seamlessTransitionTag);
    _mountSeamlessPlayer = seamlessTransitionTag == null;
    _seamlessSecondaryPanelsReady = seamlessTransitionTag == null;
    _seamlessGlassBarReady = seamlessTransitionTag == null;
    _seamlessSnapshotOpacity = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      value: _showSeamlessSnapshot ? 1 : 0,
    );
    _seamlessTransitionFinished = seamlessTransitionTag == null
        ? Future<void>.value()
        : SeamlessVideoTransitionCoordinator.instance.waitForArrival(
            seamlessTransitionTag,
          );
    _seamlessPlayerInitGate = seamlessTransitionTag == null
        ? null
        : Completer<void>();
    _seamlessReturningListenable = SeamlessVideoTransitionCoordinator.instance
        .isReturning(seamlessTransitionTag);
    _seamlessReturningListenable?.addListener(_handleSeamlessReturning);

    videoDetailController = Get.put(VideoDetailController(), tag: heroTag);
    _seamlessPreviousVideoController =
        videoDetailController.plPlayerController.videoController;
    _landscapeVideoDrawStrategy = PiliVideoDrawPolicy.resolve(
      isAndroid: Platform.isAndroid,
      liquidEdition: BuildConfig.liquidEdition,
      horizontalSeamlessLayout: videoDetailController.horizontalScreen,
      diagnosticOverride: PiliPlaybackDiagnostics.overridesVideoDrawStrategy,
      diagnosticUsesFilteredOverlay:
          PiliPlaybackDiagnostics.useFilteredFullscreenScale,
      diagnosticUsesSharedDescription:
          PiliPlaybackDiagnostics.useFilteredAllStates,
    );
    if (videoDetailController.horizontalScreen) {
      if (_useFilteredAllStates) {
        _landscapeVideoDrawDescription = PiliVideoDrawDescriptionController(
          onChanged: _handleLandscapeVideoDrawDescriptionChanged,
        );
        _landscapeVideoFitWorker = ever(
          videoDetailController.plPlayerController.videoFit,
          (_) => _syncLandscapeVideoDrawDescription(),
        );
      }
      final fullScreen = videoDetailController.plPlayerController.isFullScreen;
      _landscapeFullscreenTransition = AnimationController(
        vsync: this,
        duration: seamlessVideoTransitionDuration,
        value: fullScreen.value ? 1 : 0,
      );
      _landscapeVideoTransformation = TransformationController();
      _landscapeFullscreenOverlayTransition = AnimationController(
        vsync: this,
        duration: seamlessVideoTransitionDuration,
      );
      _listenLandscapeFullscreen();
    }

    introController = _initIntroCtr();

    _setPlayCallBack();

    if (videoDetailController.removeSafeArea) {
      hideSystemBar();
    }

    if (videoDetailController.showReply) {
      _videoReplyController = Get.put<VideoReplyController>(
        VideoReplyController(heroTag: heroTag),
        tag: heroTag,
      );
    }

    videoDetailController.seamlessPlayerInitGate = _seamlessPlayerInitGate?.future;
    videoSourceInit();

    if (seamlessTransitionTag != null) {
      unawaited(_waitForSeamlessTransition());
    }

    addObserverMobile(this);
  }

  // 获取视频资源，初始化播放器
  void videoSourceInit() {
    videoDetailController.queryVideoUrl(
      autoFullScreenFlag: !videoDetailController.horizontalScreen,
    );
    if (videoDetailController.autoPlay) {
      plPlayerController = videoDetailController.plPlayerController;
      plPlayerController!
        ..addStatusLister(playerListener)
        ..addPositionListener(positionListener);
    }
  }

  void _completeSeamlessPlayerInitGate() {
    final gate = _seamlessPlayerInitGate;
    if (gate != null && !gate.isCompleted) {
      gate.complete();
    }
  }

  void _handleSeamlessReturning() {
    if (_seamlessReturningListenable?.value == true) {
      plPlayerController?.pause();
    }
  }

  Future<void> _waitForSeamlessTransition() async {
    await _seamlessTransitionFinished;
    if (!mounted) {
      _completeSeamlessPlayerInitGate();
      return;
    }
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) {
      _completeSeamlessPlayerInitGate();
      return;
    }
    setState(() {
      _seamlessDeferredContentReady = true;
    });
    if (videoDetailController.autoPlay && _showSeamlessSnapshot) {
      _startSeamlessPlaybackTimeout();
    }
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) {
      _completeSeamlessPlayerInitGate();
      return;
    }
    setState(() {
      _mountSeamlessPlayer = true;
    });
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) {
      _completeSeamlessPlayerInitGate();
      return;
    }
    _completeSeamlessPlayerInitGate();
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) {
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 40));
    if (!mounted) {
      return;
    }
    setState(() {
      _seamlessSecondaryPanelsReady = true;
    });
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) {
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 24));
    if (!mounted) {
      return;
    }
    setState(() {
      _seamlessGlassBarReady = true;
    });
  }

  void _startSeamlessPlaybackTimeout() {
    _seamlessFallbackTimer?.cancel();
    _seamlessFallbackTimer = Timer(const Duration(seconds: 15), () {
      if (mounted && _showSeamlessSnapshot) {
        setState(() => _seamlessRetryAvailable = true);
      }
    });
  }

  void _retrySeamlessPlayback() {
    final player = videoDetailController.plPlayerController;
    if (videoDetailController.isQuerying) return;
    setState(() => _seamlessRetryAvailable = false);
    _seamlessPlaybackAttempt++;
    _seamlessWatchedVideoController = null;
    _startSeamlessPlaybackTimeout();
    if (player.processing && player.dataStatus.value != .loaded) {
      unawaited(player.refreshPlayer());
    } else if (videoDetailController.videoUrl == null ||
        videoDetailController.audioUrl == null) {
      unawaited(videoDetailController.queryVideoUrl());
    } else {
      unawaited(videoDetailController.playerInit(autoplay: true));
    }
  }

  void _hideSeamlessSnapshot() {
    _seamlessFallbackTimer?.cancel();
    setState(() {
      _showSeamlessSnapshot = false;
      _seamlessRetryAvailable = false;
    });
    _seamlessSnapshotOpacity.animateTo(0).then<void>((_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _watchSeamlessFirstFrame({bool positionAdvanced = false}) async {
    if (!_showSeamlessSnapshot ||
        !_seamlessDeferredContentReady ||
        !videoDetailController.autoPlay) {
      return;
    }
    final player = videoDetailController.plPlayerController;
    final videoController = player.videoController;
    if (videoController == null ||
        videoController == _seamlessWatchedVideoController ||
        player.cid != videoDetailController.cid.value ||
        player.dataStatus.value != .loaded ||
        !player.playerStatus.isPlaying ||
        (videoController == _seamlessPreviousVideoController &&
            !positionAdvanced)) {
      return;
    }
    _seamlessWatchedVideoController = videoController;
    final attempt = _seamlessPlaybackAttempt;
    try {
      await videoController.waitUntilFirstFrameRendered.timeout(
        const Duration(seconds: 15),
      );
      await WidgetsBinding.instance.endOfFrame;
      if (mounted &&
          _showSeamlessSnapshot &&
          attempt == _seamlessPlaybackAttempt &&
          player.videoController == videoController &&
          player.cid == videoDetailController.cid.value &&
          player.dataStatus.value == .loaded &&
          videoDetailController.autoPlay) {
        _hideSeamlessSnapshot();
      }
    } catch (_) {
      // Keep the cover on screen while the player can still recover or retry.
    } finally {
      if (attempt == _seamlessPlaybackAttempt &&
          _seamlessWatchedVideoController == videoController) {
        _seamlessWatchedVideoController = null;
      }
    }
  }

  void positionListener(Duration position) {
    final previous = videoDetailController.playedTime ?? Duration.zero;
    videoDetailController.playedTime = position;
    if (_showSeamlessSnapshot && position > previous) {
      unawaited(_watchSeamlessFirstFrame(positionAdvanced: true));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final isResume = state == .resumed;
    final ctr = videoDetailController.plPlayerController..visible = isResume;
    if (!isResume) {
      _syncLandscapeFullscreenLayout(targetFullscreen: isFullScreen);
    }
    if (isResume) {
      if (!ctr.showDanmaku) {
        introController.startTimer();
        ctr.showDanmaku = true;
      }
    } else if (state == .paused) {
      introController.cancelTimer();
      ctr.showDanmaku = false;
    }
  }

  void _setPlayCallBack() {
    PlPlayerController.setPlayCallBack(
      playCallBack,
      playOwner: (tag: heroTag, type: introController.runtimeType),
    );
  }

  Future<void>? playCallBack() {
    if (!isShowing) {
      plPlayerController
        ?..addStatusLister(playerListener)
        ..addPositionListener(positionListener);
    }
    return plPlayerController?.play();
  }

  // 播放器状态监听
  Future<void> playerListener(PlayerStatus status) async {
    if (status.isPlaying) unawaited(_watchSeamlessFirstFrame());
    _overlayContext?.refresh();

    final positions = videoDetailController.nestedScrollController.positions;
    if (positions.isNotEmpty) {
      final position = positions.single as NestedScrollPosition;
      if (status.isPlaying) {
        final offset = videoDetailController.videoHeight - position.pixels;
        if (offset.toPrecision(2) <
            videoDetailController.minVideoHeight.toPrecision(2)) {
          position.localJumpTo(0.0);
        }
      }
      position.applyContentDimensions(
        position.minScrollExtent,
        position.maxScrollExtent + videoDetailController.lastPinnedHeight,
      );
    }

    if (status.isCompleted) {
      try {
        if (videoDetailController
                .steinEdgeInfo
                ?.edges
                ?.questions
                ?.firstOrNull
                ?.choices
                ?.isNotEmpty ==
            true) {
          videoDetailController.showSteinEdgeInfo.value = true;
          return;
        }
      } catch (_) {}

      bool exitFlag = true;

      /// 顺序播放 列表循环
      if (shutdownTimerService.isWaiting) {
        shutdownTimerService.handleWaiting();
      } else {
        switch (plPlayerController!.playRepeat) {
          case PlayRepeat.singleCycle:
            exitFlag = false;
            plPlayerController!.play(repeat: true);
          case PlayRepeat.listOrder:
          case PlayRepeat.listCycle:
          case PlayRepeat.autoPlayRelated:
            exitFlag = !introController.nextPlay();
          case PlayRepeat.pause:
        }
      }

      if (exitFlag) {
        if (autoExitFullscreen) {
          plPlayerController!.triggerFullScreen(status: false);
          if (plPlayerController!.controlsLock.value) {
            plPlayerController!.onLockControl(false);
          }
        } else {
          if (plPlayerController!.controlsLock.value &&
              (!Platform.isAndroid || !AndroidHelper.isPipMode)) {
            plPlayerController!.onLockControl(false);
          }
        }
      }
    }
  }

  // 继续播放或重新播放
  void continuePlay() {
    plPlayerController!.play();
  }

  /// 未开启自动播放时触发播放
  Future<void>? handlePlay() {
    if (!videoDetailController.isFileSource) {
      if (videoDetailController.isQuerying) {
        if (kDebugMode) debugPrint('handlePlay: querying');
        return null;
      }
      if (videoDetailController.videoUrl == null ||
          videoDetailController.audioUrl == null) {
        if (kDebugMode) {
          debugPrint('handlePlay: videoUrl/audioUrl not initialized');
        }
        videoDetailController.queryVideoUrl();
        return null;
      }
    }
    final plPlayerController = this.plPlayerController =
        videoDetailController.plPlayerController;
    if (!_mountSeamlessPlayer && mounted) {
      setState(() => _mountSeamlessPlayer = true);
    }
    _completeSeamlessPlayerInitGate();
    videoDetailController.autoPlay = true;
    if (_showSeamlessSnapshot) _startSeamlessPlaybackTimeout();
    plPlayerController
      ..addStatusLister(playerListener)
      ..addPositionListener(positionListener);
    if (plPlayerController.preInitPlayer) {
      if (plPlayerController.autoEnterFullScreen &&
          !videoDetailController.horizontalScreen) {
        plPlayerController.triggerFullScreen();
      }
      return plPlayerController.play();
    } else {
      return videoDetailController.playerInit(
        autoplay: true,
        autoFullScreenFlag: !videoDetailController.horizontalScreen,
      );
    }
  }

  @override
  void dispose() {
    _clearOverlay();
    _seamlessFallbackTimer?.cancel();
    _seamlessFallbackTimer = null;
    _seamlessReturningListenable?.removeListener(_handleSeamlessReturning);
    _seamlessReturningListenable = null;
    _completeSeamlessPlayerInitGate();
    _cancelLandscapeFullscreenSubscription();
    _removeLandscapeFullscreenOverlay();
    _landscapeVideoFitWorker?.dispose();
    _landscapeVideoDrawDescription?.dispose();
    _landscapeFullscreenOverlayTransition?.dispose();
    _landscapeVideoTransformation?.dispose();
    _landscapeFullscreenTransition?.dispose();
    _seamlessSnapshotOpacity.dispose();
    plPlayerController
      ?..removeStatusLister(playerListener)
      ..removePositionListener(positionListener);

    Get.delete<HorizontalMemberPageController>(
      tag: videoDetailController.heroTag,
    );

    if (!videoDetailController.isFileSource) {
      if (videoDetailController.isUgc) {
        ugcIntroController.cancelTimer();
      } else {
        pgcIntroController.cancelTimer();
      }
    }

    if (!videoDetailController.removeSafeArea) {
      WidgetsBinding.instance.addPostFrameCallback((_) => showSystemBar());
    }

    if (!videoDetailController.plPlayerController.isCloseAll) {
      videoPlayerServiceHandler?.onVideoDetailDispose(heroTag);
      if (plPlayerController != null) {
        videoDetailController.makeHeartBeat();
        plPlayerController!.dispose();
      } else {
        PlPlayerController.updatePlayCount();
      }
    }
    removeObserverMobile(this);

    super.dispose();
  }

  @override
  // 离开当前页面时
  void didPushNext() {
    super.didPushNext();
    isShowing = false;
    _cancelLandscapeFullscreenSubscription();
    _syncLandscapeFullscreenLayout(
      targetFullscreen: isFullScreen,
      rebuild: false,
    );

    removeObserverMobile(this);

    if (Platform.isAndroid && !videoDetailController.setSystemBrightness) {
      ScreenBrightnessPlatform.instance.resetApplicationScreenBrightness();
    }

    introController.cancelTimer();

    videoDetailController
      ..videoState.value = false
      ..cancelBlockListener()
      ..playerStatus = plPlayerController?.playerStatus
      ..brightness = plPlayerController?.brightness.value;
    if (plPlayerController != null) {
      videoDetailController.makeHeartBeat();
      plPlayerController!
        ..removeStatusLister(playerListener)
        ..removePositionListener(positionListener)
        ..pause();
    }
  }

  @override
  // 返回当前页面时
  void didPopNext() {
    super.didPopNext();

    if (videoDetailController.plPlayerController.isCloseAll) {
      return;
    }

    isShowing = true;
    _syncLandscapeFullscreenLayout(targetFullscreen: isFullScreen);
    _listenLandscapeFullscreen();

    addObserverMobile(this);

    plPlayerController?.isLive = false;
    if (videoDetailController.plPlayerController.playerStatus.isPlaying &&
        videoDetailController.playerStatus != PlayerStatus.playing) {
      videoDetailController.plPlayerController.pause();
    }

    _setPlayCallBack();

    introController.startTimer();

    if (mounted &&
        Platform.isAndroid &&
        !videoDetailController.setSystemBrightness) {
      if (videoDetailController.brightness != null) {
        plPlayerController?.brightness.value =
            videoDetailController.brightness!;
        if (videoDetailController.brightness != -1.0) {
          ScreenBrightnessPlatform.instance.setApplicationScreenBrightness(
            videoDetailController.brightness!,
          );
        } else {
          ScreenBrightnessPlatform.instance.resetApplicationScreenBrightness();
        }
      } else {
        ScreenBrightnessPlatform.instance.resetApplicationScreenBrightness();
      }
    }

    plPlayerController
      ?..addStatusLister(playerListener)
      ..addPositionListener(positionListener);
    if (videoDetailController.autoPlay) {
      videoDetailController.playerInit(
        autoplay: videoDetailController.playerStatus?.isPlaying ?? false,
      );
    } else if (videoDetailController.plPlayerController.preInitPlayer &&
        !videoDetailController.isQuerying &&
        videoDetailController.videoUrl != null) {
      videoDetailController.playerInit();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (videoDetailController.removeSafeArea) {
      padding = .zero;
    } else {
      padding = MediaQuery.viewPaddingOf(context);
    }

    final size = MediaQuery.sizeOf(context);
    maxWidth = size.width;
    final previousFullscreenViewport = _landscapeFullscreenViewport;
    final previousFullscreenPadding = _landscapeFullscreenPadding;
    final activeOverlayRect = _currentLandscapeFullscreenOverlayRect;
    if (previousFullscreenViewport case final previousSize?
        when previousSize != size && _isLandscapeFullscreenOverlayActive) {
      _syncLandscapeFullscreenLayout(
        targetFullscreen: isFullScreen,
        rebuild: false,
      );
    } else if (previousFullscreenPadding != null &&
        previousFullscreenPadding != padding &&
        _isLandscapeFullscreenOverlayActive) {
      final entry = _landscapeFullscreenOverlayEntry;
      final overlay = Overlay.maybeOf(context, rootOverlay: true);
      if (entry != null && overlay != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _landscapeFullscreenOverlayEntry != entry) return;
          final refreshedTarget = _landscapePlayerRectInOverlay(overlay);
          if (refreshedTarget != null && !refreshedTarget.isEmpty) {
            _landscapeFullscreenOverlayTarget = refreshedTarget;
            entry.markNeedsBuild();
          }
        });
      }
    }
    _landscapeFullscreenViewport = size;
    _landscapeFullscreenPadding = padding;
    if (previousFullscreenViewport != size) {
      _logLandscapeFullscreen(
        'viewport-changed',
        targetFullscreen: isFullScreen,
        source: activeOverlayRect,
        details:
            'previousViewport=${previousFullscreenViewport == null ? 'null' : '${previousFullscreenViewport.width.toStringAsFixed(1)}x${previousFullscreenViewport.height.toStringAsFixed(1)}'} '
            'overlayWasActive=${activeOverlayRect != null}',
      );
    }
    maxHeight = size.height;
    isWindowMode = MaxScreenSize.isWindowMode(
      width: maxWidth * videoDetailController.uiScale,
      height: maxHeight * videoDetailController.uiScale,
    );
    videoDetailController.plPlayerController.screenRatio = maxHeight / maxWidth;
    _syncLandscapeVideoDrawDescription();

    final shortestSide = size.shortestSide;
    final longestSide = size.longestSide;
    final minVideoHeight = shortestSide / Style.aspectRatio16x9;
    final maxHeightLimit = longestSide * 0.65;
    final isVerticalLayout =
        videoDetailController.isVertical.value ||
        videoDetailController.verticalLayout;
    final maxVideoHeight = isVerticalLayout
        ? min(maxHeightLimit, shortestSide / videoDetailController.ratio)
        : maxHeightLimit;
    videoDetailController
      ..isPortrait = isPortrait = maxHeight >= maxWidth
      ..onSetVideoConstraints(
        isVerticalLayout ? maxVideoHeight : minVideoHeight,
        minVideoHeight,
        maxVideoHeight,
      );
    theme = videoDetailController.plPlayerController.darkVideoPage
        ? ThemeUtils.darkTheme
        : Theme.of(context);
  }

  bool removeAppBar(bool isFullScreen) =>
      PlatformUtils.isDesktop ||
      videoDetailController.removeSafeArea ||
      (isWindowMode && isFullScreen && !isPortrait);

  double get _playbackContentTopInset =>
      PiliGlass.enabled ? PiliGlass.playbackBarClearance : 0;

  Widget _buildAppBar() {
    final scrollRatio = videoDetailController.scrollRatio.value;
    final brightness = colorScheme.brightness;
    final Brightness statusBarBrightness;
    final Brightness statusBarIconBrightness;
    final backgroundColor = isPortrait && scrollRatio > 0
        ? Color.lerp(Colors.black, colorScheme.surface, scrollRatio)!
        : Colors.black;
    if (isPortrait && scrollRatio >= 0.5) {
      statusBarBrightness = brightness;
      statusBarIconBrightness = brightness.reverse;
    } else {
      statusBarBrightness = .dark;
      statusBarIconBrightness = .light;
    }
    return _buildStatusBarStrip(
      height: padding.top,
      backgroundColor: backgroundColor,
      brightness: brightness,
      statusBarBrightness: statusBarBrightness,
      statusBarIconBrightness: statusBarIconBrightness,
    );
  }

  double _pinnedHeaderSliverHeightBuilder(double viewportDimension) {
    if (!isShowing) return videoDetailController.lastPinnedHeight;
    final isFullScreen = this.isFullScreen;
    return videoDetailController.lastPinnedHeight = isFullScreen || !isPortrait
        ? viewportDimension
        : (plPlayerController?.playerStatus.isPlaying ?? false)
        ? videoDetailController.minVideoHeight
        : kToolbarHeight;
  }

  List<Widget> _headerSliverBuilder(bool isPipMode, bool isFullScreen) {
    return [
      VideoHeader(
        padding: padding,
        ratio: videoDetailController.ratio,
        isVertical:
            videoDetailController.isVertical.value ||
            videoDetailController.verticalLayout,
        isFullScreen: isFullScreen || !isPortrait || isPipMode,
        callback: videoDetailController.onSetVideoConstraints,
        controller: videoDetailController.nestedScrollController,
        child: videoPlayer(),
      ),
    ];
  }

  Widget _layoutV(bool isPipMode) {
    final isFullScreen = this.isFullScreen;
    return VideoVLayout(
      padding: padding,
      isFullScreen: isFullScreen,
      appBar: removeAppBar(isFullScreen) ? null : Obx(_buildAppBar),
      body: ExtendedNestedScrollView(
        onlyOneScrollInBody: true,
        physics: platformClampingPhysics,
        key: videoDetailController.nestedKey,
        controller: videoDetailController.nestedScrollController,
        scrollBehavior: const NoOverscrollIndicator(),
        pinnedHeaderSliverHeightBuilder: _pinnedHeaderSliverHeightBuilder,
        headerSliverBuilder: (_, _) =>
            _headerSliverBuilder(isPipMode, isFullScreen),
        body: MiniScaffold(
          key: videoDetailController.childKey,
          body: PiliGlassPlaybackLayout(
            bar: buildTabBar(onTap: videoDetailController.animToTop),
            child: tabBarView(
              hitTestBehavior: .translucent,
              controller: videoDetailController.tabCtr,
              children: [
                videoIntro(
                  needCtr: false,
                  topInset: _playbackContentTopInset,
                ),
                if (videoDetailController.showReply)
                  videoReplyPanel(
                    isNested: true,
                    topInset: _playbackContentTopInset,
                  ),
                if (_shouldShowSeasonPanel) seasonPanel,
              ],
            ),
          ),
        ),
      ),
    );
  }

  BuildContext? _overlayContext;
  void _clearOverlay() {
    _overlayContext = null;
  }

  Widget _buildOverlayToolBar(BuildContext context) {
    _overlayContext = context;
    final IconData icon;
    final String playStat;
    if (videoDetailController.playedTime == null) {
      icon = Icons.play_arrow_rounded;
      playStat = '立即';
    } else if (plPlayerController!.isCompleted) {
      icon = CustomIcons.replay_rounded;
      playStat = '重新';
    } else {
      icon = Icons.play_arrow_rounded;
      playStat = '继续';
    }
    final playBtn = Row(
      spacing: 2,
      mainAxisSize: .min,
      children: [
        Icon(icon, color: colorScheme.primary),
        Text(
          '$playStat播放',
          style: TextStyle(color: colorScheme.primary),
        ),
      ],
    );
    return PlayerOverlayLayout(
      onPlay: _overlayPlay,
      color: colorScheme.surface,
      onScrollRatioChanged: videoDetailController.scrollRatio.call,
      leading: Row(
        mainAxisSize: .min,
        children: [
          SizedBox(
            width: 42,
            height: 34,
            child: IconButton(
              tooltip: '返回',
              icon: Icon(
                FontAwesomeIcons.arrowLeft,
                size: 15,
                color: colorScheme.onSurface,
              ),
              onPressed: Get.back,
            ),
          ),
          SizedBox(
            width: 42,
            height: 34,
            child: IconButton(
              tooltip: '返回主页',
              icon: Icon(
                FontAwesomeIcons.house,
                size: 15,
                color: colorScheme.onSurface,
              ),
              onPressed: videoDetailController.plPlayerController.onCloseAll,
            ),
          ),
        ],
      ),
      content: playBtn,
      action: videoDetailController.playedTime == null
          ? _moreBtn(colorScheme.onSurface)
          : SizedBox(
              width: 42,
              height: 34,
              child: IconButton(
                tooltip: "更多设置",
                style: const ButtonStyle(
                  padding: WidgetStatePropertyAll(.zero),
                ),
                onPressed: () =>
                    videoDetailController.onShowSettingSheet?.call(),
                icon: Icon(
                  Icons.more_vert_outlined,
                  size: 19,
                  color: colorScheme.onSurface,
                ),
              ),
            ),
    );
  }

  void _overlayPlay() {
    if (!videoDetailController.isFileSource) {
      if (videoDetailController.isQuerying) {
        if (kDebugMode) {
          debugPrint('handlePlay: querying');
        }
        return;
      }
      if (videoDetailController.videoUrl == null ||
          videoDetailController.audioUrl == null) {
        if (kDebugMode) {
          debugPrint('handlePlay: videoUrl/audioUrl not initialized');
        }
        videoDetailController.queryVideoUrl();
        return;
      }
    }
    if (plPlayerController == null ||
        videoDetailController.playedTime == null) {
      handlePlay();
    } else {
      plPlayerController!.onDoubleTapCenter();
    }
  }

  Widget _buildLandscapeFullscreenTransition(
    Widget Function(double progress) builder,
  ) {
    final transition = _landscapeFullscreenTransition;
    if (transition == null) {
      return builder(isFullScreen ? 1 : 0);
    }
    return AnimatedBuilder(
      animation: transition,
      builder: (context, _) => builder(transition.value),
    );
  }

  bool get _isLandscapeFullscreenOverlayActive =>
      _landscapeFullscreenOverlayEntry != null;

  bool get _isLandscapeFullscreenRouteActive {
    final route = ModalRoute.of(context);
    return isShowing &&
        (route?.isCurrent ?? true) &&
        TickerMode.valuesOf(context).enabled;
  }

  void _listenLandscapeFullscreen() {
    if (!mounted ||
        _landscapeFullscreenTransition == null ||
        _landscapeFullscreenSubscription != null) {
      return;
    }
    final fullScreen = videoDetailController.plPlayerController.isFullScreen;
    _landscapeFullscreenTransition!.value = fullScreen.value ? 1 : 0;
    _landscapeFullscreenSubscription = fullScreen.listen(
      _startLandscapeFullscreenTransition,
    );
  }

  void _cancelLandscapeFullscreenSubscription() {
    final cancellation = _landscapeFullscreenSubscription?.cancel();
    _landscapeFullscreenSubscription = null;
    if (cancellation != null) {
      unawaited(cancellation);
    }
  }

  void _syncLandscapeFullscreenLayout({
    required bool targetFullscreen,
    bool rebuild = true,
  }) {
    final hadOverlay = _isLandscapeFullscreenOverlayActive;
    _removeLandscapeFullscreenOverlay();
    _landscapeFullscreenTransition?.value = targetFullscreen ? 1 : 0;
    if (rebuild && hadOverlay && mounted) {
      setState(() {});
    }
  }

  Rect? _landscapePlayerRectInOverlay(OverlayState overlay) {
    final playerBox =
        _landscapeFullscreenPlayerKey.currentContext?.findRenderObject()
            as RenderBox?;
    final overlayBox = overlay.context.findRenderObject() as RenderBox?;
    if (playerBox == null ||
        overlayBox == null ||
        !playerBox.attached ||
        !playerBox.hasSize ||
        playerBox.size.isEmpty) {
      return null;
    }
    return playerBox.localToGlobal(Offset.zero, ancestor: overlayBox) &
        playerBox.size;
  }

  double _landscapeFullscreenMotionProgress(double value) =>
      seamlessVideoTransitionCurve.transform(value);

  Rect? get _currentLandscapeFullscreenOverlayRect {
    final source = _landscapeFullscreenOverlaySource;
    if (source == null) {
      return null;
    }
    final target = _landscapeFullscreenOverlayTarget;
    final transition = _landscapeFullscreenOverlayTransition;
    return target == null || transition == null
        ? source
        : Rect.lerp(
            source,
            target,
            _landscapeFullscreenMotionProgress(transition.value),
          );
  }

  String _landscapeFullscreenDiagnosticRect(Rect? rect) {
    if (rect == null) return 'null';
    return '${rect.left.toStringAsFixed(1)},${rect.top.toStringAsFixed(1)},'
        '${rect.width.toStringAsFixed(1)}x${rect.height.toStringAsFixed(1)}';
  }

  void _syncLandscapeVideoDrawDescription() {
    final descriptionController = _landscapeVideoDrawDescription;
    if (descriptionController == null || !mounted) return;
    final playerController = videoDetailController.plPlayerController;
    descriptionController.bind(
      controller: playerController.videoController,
      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      aspectRatio: playerController.videoFit.value.aspectRatio,
    );
  }

  void _handleLandscapeVideoDrawDescriptionChanged(
    PiliVideoDrawDescription? description,
  ) {
    _logLandscapeFullscreen(
      'draw-description-changed',
      targetFullscreen: isFullScreen,
      source: _currentLandscapeFullscreenOverlayRect,
      details: description?.diagnosticLabel ?? 'description=null',
    );
    if (!_isLandscapeFullscreenOverlayActive) return;
    final captured = _landscapeFullscreenFilteredDescription;
    if (captured != null && captured != description) {
      final entry = _landscapeFullscreenOverlayEntry;
      if (entry != null) {
        _finishLandscapeFullscreenOverlay(
          entry,
          reason: 'shared-draw-description-changed',
        );
      }
    }
  }

  void _logLandscapeStableDraw({
    required double width,
    required double height,
  }) {
    final description = _landscapeVideoDrawDescription?.value;
    if (description == null) return;
    final details =
        'location=${isFullScreen ? 'fullscreen' : 'embedded'} '
        'output=${width.toStringAsFixed(1)}x${height.toStringAsFixed(1)} '
        '${description.diagnosticLabel}';
    if (_lastLandscapeStableDrawLog == details) return;
    _lastLandscapeStableDrawLog = details;
    _logLandscapeFullscreen(
      'stable-draw',
      targetFullscreen: isFullScreen,
      details: details,
    );
  }

  void _logLandscapeFullscreen(
    String event, {
    required bool targetFullscreen,
    Rect? source,
    Rect? target,
    String details = '',
  }) {
    if (!PiliPlaybackDiagnostics.enabled) return;
    final controller = videoDetailController.plPlayerController.videoController;
    final viewport = _landscapeFullscreenViewport;
    PiliPlaybackDiagnostics.logFullscreen(
      event,
      'targetFullscreen=$targetFullscreen '
      'textureId=${controller?.id.value} '
      'textureRect=${controller?.rect.value} '
      'viewport=${viewport == null ? 'null' : '${viewport.width.toStringAsFixed(1)}x${viewport.height.toStringAsFixed(1)}'} '
      'source=${_landscapeFullscreenDiagnosticRect(source)} '
      'target=${_landscapeFullscreenDiagnosticRect(target)}'
      '${details.isEmpty ? '' : ' $details'}',
    );
  }

  void _startLandscapeFullscreenTransition(bool targetFullscreen) {
    final layoutTransition = _landscapeFullscreenTransition;
    if (!mounted || layoutTransition == null) {
      return;
    }
    _logLandscapeFullscreen(
      'request',
      targetFullscreen: targetFullscreen,
      source: _currentLandscapeFullscreenOverlayRect,
      details:
          'routeActive=$_isLandscapeFullscreenRouteActive portrait=$isPortrait '
          'pip=${videoDetailController.plPlayerController.isPipMode}',
    );
    if (!_isLandscapeFullscreenRouteActive ||
        isPortrait ||
        videoDetailController.plPlayerController.isPipMode) {
      _logLandscapeFullscreen(
        'direct-layout-fallback',
        targetFullscreen: targetFullscreen,
        details: 'reason=inactive-or-unsupported-layout',
      );
      _syncLandscapeFullscreenLayout(targetFullscreen: targetFullscreen);
      return;
    }
    if (!PiliPlaybackDiagnostics.fullscreenTextureOverlay) {
      if (PiliPlaybackDiagnostics.enabled &&
          PiliPlaybackDiagnostics.variant ==
              'fullscreen-single-texture-animated') {
        _logLandscapeFullscreen(
          'single-texture-animation',
          targetFullscreen: targetFullscreen,
        );
        layoutTransition.animateTo(
          targetFullscreen ? 1 : 0,
          duration: seamlessVideoTransitionDuration,
          curve: seamlessVideoTransitionCurve,
        );
        return;
      }
      _logLandscapeFullscreen(
        'direct-layout-diagnostic',
        targetFullscreen: targetFullscreen,
        details: 'reason=fullscreen-texture-overlay-disabled',
      );
      _syncLandscapeFullscreenLayout(targetFullscreen: targetFullscreen);
      return;
    }
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final source =
        _currentLandscapeFullscreenOverlayRect ??
        (overlay == null ? null : _landscapePlayerRectInOverlay(overlay));
    final videoController =
        videoDetailController.plPlayerController.videoController;
    if (overlay == null ||
        source == null ||
        source.isEmpty ||
        videoController == null) {
      _logLandscapeFullscreen(
        'direct-layout-fallback',
        targetFullscreen: targetFullscreen,
        source: source,
        details:
            'reason=missing-transition-input overlay=${overlay != null} '
            'videoController=${videoController != null}',
      );
      _syncLandscapeFullscreenLayout(targetFullscreen: targetFullscreen);
      return;
    }

    if (_useFilteredAllStates) {
      _syncLandscapeVideoDrawDescription();
    }
    final filteredInput = _useFilteredOverlay
        ? _captureLandscapeFullscreenFilteredInput(videoController)
        : null;
    if (_useFilteredOverlay && filteredInput == null) {
      _logLandscapeFullscreen(
        'filtered-scale-fallback',
        targetFullscreen: targetFullscreen,
        source: source,
        details: 'reason=invalid-video-output',
      );
    }
    if (_useFilteredAllStates && filteredInput == null) {
      _syncLandscapeFullscreenLayout(targetFullscreen: targetFullscreen);
      return;
    }

    _removeLandscapeFullscreenOverlay();
    _landscapeFullscreenOverlaySource = source;
    _landscapeFullscreenOverlayTarget = null;
    _landscapeFullscreenOverlayTargetFullscreen = targetFullscreen;
    if (filteredInput case final input?) {
      _landscapeFullscreenFilteredController = videoController;
      _landscapeFullscreenFilteredGuard = input.guard;
      _landscapeFullscreenFilteredDescription = input.description;
      _landscapeFullscreenFilteredFit = input.fit;
      _landscapeFullscreenFilteredFlipX = input.flipX;
      _landscapeFullscreenFilteredFlipY = input.flipY;
      _landscapeFullscreenFilteredInput = input.child;
      videoController.id.addListener(_handleLandscapeFilteredVideoOutput);
      videoController.rect.addListener(_handleLandscapeFilteredVideoOutput);
    }
    layoutTransition.value = targetFullscreen ? 1 : 0;

    final entry = OverlayEntry(
      builder: (context) => _buildLandscapeFullscreenOverlay(),
    );
    _landscapeFullscreenOverlayEntry = entry;
    overlay.insert(entry);
    _logLandscapeFullscreen(
      'overlay-inserted',
      targetFullscreen: targetFullscreen,
      source: source,
    );
    setState(() {});
    _landscapeFullscreenOverlayCleanupTimer = Timer(
      _landscapeFullscreenOverlayTimeout,
      () => _finishLandscapeFullscreenOverlay(entry, reason: 'timeout'),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _landscapeFullscreenOverlayEntry != entry) {
        return;
      }
      try {
        final target = _landscapePlayerRectInOverlay(overlay);
        final transition = _landscapeFullscreenOverlayTransition;
        if (target == null || target.isEmpty || transition == null) {
          _finishLandscapeFullscreenOverlay(
            entry,
            reason: 'missing-overlay-target',
          );
          return;
        }
        if ((source.left - target.left).abs() < 1.0 &&
            (source.top - target.top).abs() < 1.0 &&
            (source.width - target.width).abs() < 1.0 &&
            (source.height - target.height).abs() < 1.0) {
          _finishLandscapeFullscreenOverlay(
            entry,
            reason: 'unchanged-rect',
          );
          return;
        }
        _landscapeFullscreenOverlayTarget = target;
        _logLandscapeFullscreen(
          'overlay-animation-start',
          targetFullscreen: targetFullscreen,
          source: source,
          target: target,
        );
        entry.markNeedsBuild();
        transition.stop();
        transition
            .forward(from: 0)
            .whenCompleteOrCancel(
              () => _finishLandscapeFullscreenOverlay(
                entry,
                reason: transition.status == AnimationStatus.completed
                    ? 'animation-complete'
                    : 'animation-cancelled',
              ),
            );
      } catch (error, stackTrace) {
        if (kDebugMode) {
          debugPrint('landscape fullscreen transition: $error');
          debugPrintStack(stackTrace: stackTrace);
        }
        _finishLandscapeFullscreenOverlay(entry, reason: 'exception');
      }
    });
  }

  void _finishLandscapeFullscreenOverlay(
    OverlayEntry entry, {
    required String reason,
  }) {
    if (_landscapeFullscreenOverlayEntry != entry) {
      return;
    }
    _logLandscapeFullscreen(
      'overlay-finished',
      targetFullscreen: isFullScreen,
      source: _landscapeFullscreenOverlaySource,
      target: _landscapeFullscreenOverlayTarget,
      details: 'reason=$reason',
    );
    _syncLandscapeFullscreenLayout(targetFullscreen: isFullScreen);
  }

  void _removeLandscapeFullscreenOverlay() {
    final entry = _landscapeFullscreenOverlayEntry;
    if (entry != null) {
      _logLandscapeFullscreen(
        'overlay-removed',
        targetFullscreen: _landscapeFullscreenOverlayTargetFullscreen,
        source: _landscapeFullscreenOverlaySource,
        target: _landscapeFullscreenOverlayTarget,
      );
    }
    _landscapeFullscreenOverlayCleanupTimer?.cancel();
    _landscapeFullscreenOverlayCleanupTimer = null;
    _landscapeFullscreenOverlayEntry = null;
    _landscapeFullscreenOverlaySource = null;
    _landscapeFullscreenOverlayTarget = null;
    _landscapeFullscreenOverlayTargetFullscreen = false;
    final filteredController = _landscapeFullscreenFilteredController;
    filteredController?.id.removeListener(_handleLandscapeFilteredVideoOutput);
    filteredController?.rect.removeListener(
      _handleLandscapeFilteredVideoOutput,
    );
    _landscapeFullscreenFilteredController = null;
    _landscapeFullscreenFilteredGuard = null;
    _landscapeFullscreenFilteredDescription = null;
    _landscapeFullscreenFilteredFit = null;
    _landscapeFullscreenFilteredFlipX = false;
    _landscapeFullscreenFilteredFlipY = false;
    _landscapeFullscreenFilteredInput = null;
    _landscapeFullscreenOverlayTransition?.stop();
    entry?.remove();
  }

  _LandscapeFullscreenFilteredInput? _captureLandscapeFullscreenFilteredInput(
    VideoController controller,
  ) {
    final textureId = controller.id.value;
    final videoRect = controller.rect.value;
    final viewportSize = _landscapeFullscreenViewport;
    if (textureId == null ||
        videoRect == null ||
        videoRect.isEmpty ||
        viewportSize == null ||
        viewportSize.isEmpty) {
      return null;
    }
    final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
    if (!devicePixelRatio.isFinite || devicePixelRatio <= 0) {
      return null;
    }
    final plPlayerController = videoDetailController.plPlayerController;
    final videoFit = plPlayerController.videoFit.value;
    final directDescription = PiliVideoDrawDescription.resolve(
      textureId: textureId,
      videoRect: videoRect,
      devicePixelRatio: devicePixelRatio,
      aspectRatio: videoFit.aspectRatio,
    );
    final description = _useFilteredAllStates
        ? _landscapeVideoDrawDescription?.value
        : directDescription;
    if (description == null ||
        description.textureId != textureId ||
        description.videoRect != videoRect ||
        description.devicePixelRatio != devicePixelRatio ||
        description.aspectRatio != videoFit.aspectRatio) {
      return null;
    }
    return _LandscapeFullscreenFilteredInput(
      guard: FullscreenFilteredScaleGuard(
        textureId: textureId,
        videoRect: videoRect,
        viewportSize: viewportSize,
      ),
      description: description,
      fit: videoFit.boxFit,
      flipX: plPlayerController.flipX.value,
      flipY: plPlayerController.flipY.value,
      child: PiliVideoTexture(
        controller: controller,
        fill: Colors.black,
        aspectRatio: videoFit.aspectRatio,
      ),
    );
  }

  void _handleLandscapeFilteredVideoOutput() {
    final entry = _landscapeFullscreenOverlayEntry;
    final controller = _landscapeFullscreenFilteredController;
    final guard = _landscapeFullscreenFilteredGuard;
    if (entry == null || controller == null || guard == null) return;
    if (guard.matches(
      textureId: controller.id.value,
      videoRect: controller.rect.value,
      viewportSize: _landscapeFullscreenViewport,
    )) {
      return;
    }
    _logLandscapeFullscreen(
      'filtered-scale-invalidated',
      targetFullscreen: isFullScreen,
      source: _landscapeFullscreenOverlaySource,
      target: _landscapeFullscreenOverlayTarget,
      details: 'reason=video-output-changed',
    );
    _finishLandscapeFullscreenOverlay(
      entry,
      reason: 'filtered-video-output-changed',
    );
  }

  Widget _buildLandscapeFullscreenOverlay() {
    final source = _landscapeFullscreenOverlaySource;
    final transition = _landscapeFullscreenOverlayTransition;
    if (source == null || transition == null) {
      return const SizedBox.shrink();
    }
    final hasFiltered =
        _landscapeFullscreenFilteredDescription != null &&
        _landscapeFullscreenFilteredFit != null &&
        _landscapeFullscreenFilteredInput != null;
    final staticTextureChild = hasFiltered
        ? null
        : _buildLandscapeFullscreenFallbackTexture();
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: transition,
          child: staticTextureChild,
          builder: (context, cachedTexture) {
            final target = _landscapeFullscreenOverlayTarget;
            final progress = target == null
                ? 0.0
                : _landscapeFullscreenMotionProgress(transition.value);
            var rect = target == null
                ? source
                : Rect.lerp(source, target, progress)!;
            if (PiliPlaybackDiagnostics.enabled &&
                PiliPlaybackDiagnostics.variant ==
                    'fullscreen-overlay-fixed-size') {
              rect = Rect.fromLTWH(
                rect.left,
                rect.top,
                source.width,
                source.height,
              );
            }
            final scrimOpacity = _landscapeFullscreenOverlayTargetFullscreen
                ? 1.0
                : 1.0 - progress;
            return Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(
                  color: Colors.black.withValues(alpha: scrimOpacity),
                ),
                Positioned.fromRect(
                  rect: rect,
                  child:
                      cachedTexture ??
                      _buildLandscapeFullscreenTexture(rect.size),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildLandscapeFullscreenFallbackTexture() {
    final transformation = _landscapeVideoTransformation;
    return Obx(() {
      final controller = videoDetailController.plPlayerController;
      final videoController = controller.videoController;
      if (videoController == null) {
        return const ColoredBox(color: Colors.black);
      }
      final videoFit = controller.videoFit.value;
      final texture = ClipRect(
        child: SizedBox.expand(
          child: Transform.flip(
            flipX: controller.flipX.value,
            flipY: controller.flipY.value,
            child: FittedBox(
              fit: videoFit.boxFit,
              alignment: Alignment.center,
              child: PiliVideoTexture(
                controller: videoController,
                fill: Colors.black,
                aspectRatio: videoFit.aspectRatio,
              ),
            ),
          ),
        ),
      );
      if (transformation == null) {
        return texture;
      }
      return ListenableBuilder(
        listenable: transformation,
        child: texture,
        builder: (context, child) => Transform(
          transform: transformation.value,
          alignment: Alignment.center,
          child: child,
        ),
      );
    });
  }

  Widget _buildLandscapeFullscreenTexture(Size viewportSize) {
    final filteredDescription = _landscapeFullscreenFilteredDescription;
    final filteredFit = _landscapeFullscreenFilteredFit;
    final filteredInput = _landscapeFullscreenFilteredInput;
    if (filteredDescription != null &&
        filteredFit != null &&
        filteredInput != null) {
      return PiliFilteredVideoSurface(
        description: filteredDescription,
        viewportSize: viewportSize,
        fit: filteredFit,
        flipX: _landscapeFullscreenFilteredFlipX,
        flipY: _landscapeFullscreenFilteredFlipY,
        userTransform: _landscapeVideoTransformation?.value,
        child: filteredInput,
      );
    }
    return _buildLandscapeFullscreenFallbackTexture();
  }

  Widget _collapseLandscapePanel({
    required double progress,
    required double width,
    required double height,
    required Alignment alignment,
    required bool collapseWidth,
    required bool collapseHeight,
    required Widget child,
  }) {
    final visible = (1 - progress).clamp(0.0, 1.0);
    final motion = Curves.easeOutCubic.transform(progress);
    final hidden = isFullScreen || progress > 0.001;
    return IgnorePointer(
      ignoring: hidden,
      child: ExcludeSemantics(
        excluding: hidden,
        child: ClipRect(
          child: Align(
            alignment: alignment,
            widthFactor: collapseWidth ? visible : 1,
            heightFactor: collapseHeight ? visible : 1,
            child: SizedBox(
              width: width,
              height: height,
              child: Opacity(
                opacity: visible,
                child: Transform.translate(
                  offset: Offset(0, 8 * motion),
                  child: Transform.scale(
                    alignment: alignment,
                    scale: 1 - 0.015 * motion,
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget get childWhenDisabledLandscape =>
      _buildLandscapeFullscreenTransition((progress) {
        final targetFullscreen = isFullScreen;
        return SimpleScaffold(
          appBar: removeAppBar(targetFullscreen)
              ? null
              : _buildStatusBarStrip(
                  height: padding.top,
                  brightness: colorScheme.brightness,
                ),
          body: Padding(
            padding: EdgeInsets.lerp(
              padding.copyWith(top: 0, bottom: 0),
              EdgeInsets.zero,
              progress,
            )!,
            child: childWhenDisabledLandscapeInner(progress),
          ),
        );
      });

  Widget childSplit(double ratio, [double? transitionProgress]) {
    final progress = transitionProgress ?? (isFullScreen ? 1.0 : 0.0);
    final double videoHeight = _landscapeSplitPlayerHeight;
    final double width = videoHeight * ratio;
    final videoWidth = width + (maxWidth - width) * progress;
    final introWidth = maxWidth - width - padding.horizontal;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: videoWidth,
          height: videoHeight,
          child: videoPlayer(
            width: videoWidth,
            height: videoHeight,
          ),
        ),
        _collapseLandscapePanel(
          progress: progress,
          width: introWidth,
          height: maxHeight - padding.top,
          alignment: Alignment.topLeft,
          collapseWidth: true,
          collapseHeight: false,
          child: MiniScaffold(
            key: videoDetailController.childKey,
            body: PiliGlassPlaybackLayout(
              bar: buildTabBar(),
              child: tabBarView(
                controller: videoDetailController.tabCtr,
                children: [
                  videoIntro(
                    topInset: _playbackContentTopInset,
                  ),
                  if (videoDetailController.showReply)
                    videoReplyPanel(topInset: _playbackContentTopInset),
                  if (_shouldShowSeasonPanel) seasonPanel,
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget childWhenDisabledLandscapeInner(double progress) {
    if (enableVerticalExpand) {
      return Obx(() {
        if (videoDetailController.isVertical.value && !isPortrait) {
          final double videoHeight = _landscapeSplitPlayerHeight;
          final double width = videoHeight / Style.aspectRatio16x9;
          final videoWidth = width + (maxWidth - width) * progress;
          final introWidth = (maxWidth - padding.horizontal - width) / 2;
          final introHeight = maxHeight - padding.top;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _collapseLandscapePanel(
                progress: progress,
                width: introWidth,
                height: introHeight,
                alignment: Alignment.topRight,
                collapseWidth: true,
                collapseHeight: false,
                child: videoIntro(),
              ),
              SizedBox(
                width: videoWidth,
                height: videoHeight,
                child: videoPlayer(
                  width: videoWidth,
                  height: videoHeight,
                ),
              ),
              _collapseLandscapePanel(
                progress: progress,
                width: introWidth,
                height: introHeight,
                alignment: Alignment.topLeft,
                collapseWidth: true,
                collapseHeight: false,
                child: MiniScaffold(
                  key: videoDetailController.childKey,
                  body: PiliGlassPlaybackLayout(
                    bar: buildTabBar(showIntro: false),
                    child: tabBarView(
                      controller: videoDetailController.tabCtr,
                      children: [
                        if (videoDetailController.showReply)
                          videoReplyPanel(topInset: _playbackContentTopInset),
                        if (_shouldShowSeasonPanel) seasonPanel,
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        }

        return _childWhenDisabledLandscapeInner(progress);
      });
    }
    return _childWhenDisabledLandscapeInner(progress);
  }

  Widget _childWhenDisabledLandscapeInner(double progress) {
    final width = _embeddedLandscapePlayerWidth;
    final videoWidth = width + (maxWidth - width) * progress;
    final double height = width / Style.aspectRatio16x9;
    final targetHeight =
        maxHeight - (isWindowMode && !isPortrait ? 0 : padding.top);
    final videoHeight = height + (targetHeight - height) * progress;
    if (height > maxHeight) {
      return childSplit(Style.aspectRatio16x9, progress);
    }
    final introHeight = maxHeight - height - padding.top;
    final showIntro =
        videoDetailController.isUgc && videoDetailController.showRelatedVideo;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: videoWidth,
              height: videoHeight,
              child: videoPlayer(
                width: videoWidth,
                height: videoHeight,
              ),
            ),
            if (!videoDetailController.isFileSource)
              _collapseLandscapePanel(
                progress: progress,
                width: width,
                height: introHeight,
                alignment: Alignment.topCenter,
                collapseWidth: false,
                collapseHeight: true,
                child: videoIntro(
                  needRelated: false,
                  needCtr: false,
                ),
              ),
          ],
        ),
        _collapseLandscapePanel(
          progress: progress,
          width: maxWidth - width - padding.horizontal,
          height: maxHeight - padding.top,
          alignment: Alignment.topLeft,
          collapseWidth: true,
          collapseHeight: false,
          child: MiniScaffold(
            key: videoDetailController.childKey,
            body: PiliGlassPlaybackLayout(
              bar: buildTabBar(
                introText: '相关视频',
                showIntro: videoDetailController.isFileSource
                    ? true
                    : showIntro,
              ),
              child: tabBarView(
                controller: videoDetailController.tabCtr,
                children: [
                  if (videoDetailController.isFileSource)
                    localIntroPanel(topInset: _playbackContentTopInset)
                  else if (showIntro)
                    KeepAliveWrapper(
                      child: CustomScrollView(
                        key: const PageStorageKey(CommonIntroController),
                        controller:
                            videoDetailController.effectiveIntroScrollCtr,
                        slivers: [
                          if (_playbackContentTopInset > 0)
                            SliverToBoxAdapter(
                              child: SizedBox(
                                height: _playbackContentTopInset,
                              ),
                            ),
                          if (seamlessTransitionTag == null ||
                              _seamlessSecondaryPanelsReady)
                            RelatedVideoPanel(
                              key: videoRelatedKey,
                              heroTag: heroTag,
                            ),
                        ],
                      ),
                    ),
                  if (videoDetailController.showReply)
                    videoReplyPanel(topInset: _playbackContentTopInset),
                  if (_shouldShowSeasonPanel) seasonPanel,
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget get childWhenDisabledAlmostSquare => Obx(() {
    final isFullScreen = this.isFullScreen;
    return SimpleScaffold(
      appBar: removeAppBar(isFullScreen)
          ? null
          : _buildStatusBarStrip(
              height: padding.top,
              brightness: colorScheme.brightness,
            ),
      body: Padding(
        padding: isFullScreen
            ? EdgeInsets.zero
            : padding.copyWith(top: 0, bottom: 0),
        child: childWhenDisabledAlmostSquareInner(isFullScreen),
      ),
    );
  });

  Widget childWhenDisabledAlmostSquareInner(bool isFullScreen) {
    if (enableVerticalExpand) {
      return Obx(
        () {
          if (videoDetailController.isVertical.value && !isPortrait) {
            return childSplit(9 / 16);
          }

          return _childWhenDisabledAlmostSquareInner(isFullScreen);
        },
      );
    }

    return _childWhenDisabledAlmostSquareInner(isFullScreen);
  }

  // Widget childWhenDisabledLandscapeInner(bool isFullScreen) {
  //   if (enableVerticalExpand) {
  //     return Obx(() {
  /// [HLV]
  //       if (videoDetailController.isVertical.value && !isPortrait) {
  //         final double videoHeight = maxHeight - padding.vertical;
  //         final double width = videoHeight / Style.aspectRatio16x9;
  //         final videoWidth = isFullScreen ? maxWidth : width;
  //         final introWidth = (maxWidth - padding.horizontal - width) / 2;
  //         final introHeight = maxHeight - padding.top;
  //         return Row(
  //           crossAxisAlignment: CrossAxisAlignment.start,
  //           children: [
  //             Offstage(
  //               offstage: isFullScreen,
  //               child: SizedBox(
  //                 width: introWidth,
  //                 height: introHeight,
  //                 child: videoIntro(
  //                   width: introWidth,
  //                   height: introHeight,
  //                 ),
  //               ),
  //             ),
  //             SizedBox(
  //               width: videoWidth,
  //               height: videoHeight,
  //               child: videoPlayer(
  //                 width: videoWidth,
  //                 height: videoHeight,
  //               ),
  //             ),
  //             Offstage(
  //               offstage: isFullScreen,
  //               child: SizedBox(
  //                 width: introWidth,
  //                 height: introHeight,
  //                 child: MiniScaffold(
  //                   key: videoDetailController.childKey,
  //                   body: Column(
  //                     children: [
  //                       buildTabBar(showIntro: false),
  //                       Expanded(
  //                         child: tabBarView(
  //                           controller: videoDetailController.tabCtr,
  //                           children: [
  //                             if (videoDetailController.showReply)
  //                               videoReplyPanel(),
  //                             if (_shouldShowSeasonPanel) seasonPanel,
  //                           ],
  //                         ),
  //                       ),
  //                     ],
  //                   ),
  //                 ),
  //               ),
  //             ),
  //           ],
  //         );
  //       }

  //       return _childWhenDisabledLandscapeInner(isFullScreen);
  //     });
  //   }
  //   return _childWhenDisabledLandscapeInner(isFullScreen);
  // }

  /// [HLH]
  // Widget _childWhenDisabledLandscapeInner(bool isFullScreen) {
  //   double width =
  //       clampDouble(maxHeight / maxWidth * 1.08, 0.5, 0.7) * maxWidth;
  //   if (maxWidth >= 560) {
  //     width = maxWidth - clampDouble(maxWidth - width, 280, 425);
  //   }
  //   final videoWidth = isFullScreen ? maxWidth : width;
  //   final double height = width / Style.aspectRatio16x9;
  //   final videoHeight = isFullScreen
  //       ? maxHeight - (isWindowMode && !isPortrait ? 0 : padding.top)
  //       : height;
  //   if (height > maxHeight) {
  //     return childSplit(Style.aspectRatio16x9);
  //   }
  //   final introHeight = maxHeight - height - padding.top;
  //   final showIntro =
  //       videoDetailController.isUgc && videoDetailController.showRelatedVideo;
  //   return Row(
  //     crossAxisAlignment: CrossAxisAlignment.start,
  //     children: [
  //       Column(
  //         crossAxisAlignment: CrossAxisAlignment.start,
  //         children: [
  //           SizedBox(
  //             width: videoWidth,
  //             height: videoHeight,
  //             child: videoPlayer(
  //               width: videoWidth,
  //               height: videoHeight,
  //             ),
  //           ),
  //           if (!videoDetailController.isFileSource)
  //             Offstage(
  //               offstage: isFullScreen,
  //               child: SizedBox(
  //                 width: width,
  //                 height: introHeight,
  //                 child: videoIntro(
  //                   width: width,
  //                   height: introHeight,
  //                   needRelated: false,
  //                   needCtr: false,
  //                 ),
  //               ),
  //             ),
  //         ],
  //       ),
  //       Offstage(
  //         offstage: isFullScreen,
  //         child: SizedBox(
  //           width: maxWidth - width - padding.horizontal,
  //           height: maxHeight - padding.top,
  //           child: MiniScaffold(
  //             key: videoDetailController.childKey,
  //             body: Column(
  //               crossAxisAlignment: CrossAxisAlignment.start,
  //               children: [
  //                 buildTabBar(
  //                   introText: '相关视频',
  //                   showIntro: videoDetailController.isFileSource
  //                       ? true
  //                       : showIntro,
  //                 ),
  //                 Expanded(
  //                   child: tabBarView(
  //                     controller: videoDetailController.tabCtr,
  //                     children: [
  //                       if (videoDetailController.isFileSource)
  //                         localIntroPanel()
  //                       else if (showIntro)
  //                         KeepAliveWrapper(
  //                           child: CustomScrollView(
  //                             key: const PageStorageKey(CommonIntroController),
  //                             controller:
  //                                 videoDetailController.effectiveIntroScrollCtr,
  //                             slivers: [
  //                               RelatedVideoPanel(
  //                                 key: videoRelatedKey,
  //                                 heroTag: heroTag,
  //                               ),
  //                             ],
  //                           ),
  //                         ),
  //                       if (videoDetailController.showReply) videoReplyPanel(),
  //                       if (_shouldShowSeasonPanel) seasonPanel,
  //                     ],
  //                   ),
  //                 ),
  //               ],
  //             ),
  //           ),
  //         ),
  //       ),
  //     ],
  //   );
  // }

  Widget _childWhenDisabledAlmostSquareInner(bool isFullScreen) {
    final shouldShowSeasonPanel = _shouldShowSeasonPanel;
    final double height = _almostSquarePlayerHeight;
    final videoHeight = isFullScreen
        ? maxHeight - (isWindowMode && !isPortrait ? 0 : padding.top)
        : height;
    final bottomHeight = maxHeight - height - padding.top;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: maxWidth,
          height: videoHeight,
          child: videoPlayer(
            width: maxWidth,
            height: videoHeight,
          ),
        ),
        Offstage(
          offstage: isFullScreen,
          child: SizedBox(
            width: maxWidth - padding.horizontal,
            height: bottomHeight,
            child: MiniScaffold(
              key: videoDetailController.childKey,
              body: PiliGlassPlaybackLayout(
                bar: buildTabBar(needIndicator: false),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: videoIntro(
                        topInset: _playbackContentTopInset,
                      ),
                    ),
                    if (videoDetailController.showReply)
                      Expanded(
                        child: videoReplyPanel(
                          topInset: _playbackContentTopInset,
                        ),
                      ),
                    if (shouldShowSeasonPanel) Expanded(child: seasonPanel),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _moreBtn(Color color, {List<Shadow>? shadows}) => PopupMenuButton(
    icon: Icon(
      size: 22,
      Icons.more_vert,
      color: color,
      shadows: shadows,
    ),
    itemBuilder: (BuildContext context) => <PopupMenuEntry>[
      PopupMenuItem(
        onTap: introController.viewLater,
        child: const Text('稍后再看'),
      ),
      if (videoDetailController.epId == null)
        PopupMenuItem(
          onTap: () => videoDetailController.showNoteList(context),
          child: const Text('查看笔记'),
        ),
      if (!videoDetailController.isFileSource)
        PopupMenuItem(
          onTap: () => videoDetailController.onDownload(this.context),
          child: const Text('缓存视频'),
        ),
      if (videoDetailController.cover.value.isNotEmpty)
        PopupMenuItem(
          onTap: () =>
              ImageUtils.downloadImg([videoDetailController.cover.value]),
          child: const Text('保存封面'),
        ),
      if (!videoDetailController.isFileSource && videoDetailController.isUgc)
        PopupMenuItem(
          onTap: videoDetailController.toAudioPage,
          child: const Text('听音频'),
        ),
      PopupMenuItem(
        onTap: () {
          if (!Accounts.main.isLogin) {
            SmartDialog.showToast('账号未登录');
          } else {
            PageUtils.reportVideo(videoDetailController.aid);
          }
        },
        child: const Text('举报'),
      ),
    ],
  );

  Widget plPlayer({
    double? width,
    double? height,
    bool isPipMode = false,
  }) {
    _syncLandscapeVideoDrawDescription();
    if (width != null && height != null) {
      _logLandscapeStableDraw(width: width, height: height);
    }
    return popScope(
      key: videoDetailController.videoPlayerKey,
      canPop:
          !isFullScreen &&
          !videoDetailController.plPlayerController.isDesktopPip &&
          (videoDetailController.horizontalScreen || isPortrait),
      onPopInvokedWithResult:
          videoDetailController.plPlayerController.onPopInvokedWithResult,
      child: Obx(
        () =>
            !videoDetailController.videoState.value ||
                !videoDetailController.autoPlay ||
                plPlayerController?.videoController == null
            ? const SizedBox.shrink()
            : PLVideoPlayer(
                transformationController: _landscapeVideoTransformation,
                sharedVideoDrawDescription: isPipMode
                    ? null
                    : _landscapeVideoDrawDescription,
                plPlayerController: plPlayerController!,
                videoDetailController: videoDetailController,
                introController: introController,
                toolbarAnimCtr: videoDetailController.toolbarAnimCtr,
                headerControl: HeaderControl(
                  controller: videoDetailController.plPlayerController,
                  videoDetailCtr: videoDetailController,
                  heroTag: heroTag,
                ),
                danmuWidget: isPipMode && pipNoDanmaku
                    ? null
                    : () {
                        final danmu = Obx(
                          () => PlDanmaku(
                            autoSkip: videoDetailController.autoDanmaku,
                            key: ValueKey(videoDetailController.cid.value),
                            isPipMode: isPipMode,
                            cid: videoDetailController.cid.value,
                            playerController: plPlayerController!,
                            isFullScreen: plPlayerController!.isFullScreen.value,
                            isFileSource: videoDetailController.isFileSource,
                            mask: videoDetailController.danmakuMask.value,
                          ),
                        );
                        final returning = _seamlessReturningListenable;
                        if (returning == null) return danmu;
                        return ValueListenableBuilder<bool>(
                          valueListenable: returning,
                          child: danmu,
                          builder: (context, isReturning, child) =>
                              isReturning ? const SizedBox.shrink() : child!,
                        );
                      }(),
                showEpisodes: showEpisodes,
                showViewPoints: showViewPoints,
              ),
      ),
    );
  }

  late double maxWidth;
  late double maxHeight;
  late ThemeData theme;
  ColorScheme get colorScheme => theme.colorScheme;
  late bool isPortrait;
  bool isWindowMode = false;
  late EdgeInsets padding;

  bool get _usesStackedVideoLayout =>
      !videoDetailController.horizontalScreen ||
      (maxWidth / maxHeight < kScreenRatio &&
          maxWidth / Style.aspectRatio16x9 < 0.4 * maxHeight);

  double _stackedPlayerHeight(bool isFullScreen) => isFullScreen || !isPortrait
      ? maxHeight - (isWindowMode && !isPortrait ? 0 : padding.top)
      : videoDetailController.videoHeight;

  double get _almostSquarePlayerHeight => maxHeight / 2.5;
  double get _landscapeSplitPlayerHeight => maxHeight - padding.vertical;

  double get _embeddedLandscapePlayerWidth {
    final width = clampDouble(maxHeight / maxWidth * 1.08, 0.5, 0.7) * maxWidth;
    return maxWidth >= 560
        ? maxWidth - clampDouble(maxWidth - width, 280, 425)
        : width;
  }

  Rect _seamlessEntryPlayerRect(double top, {required bool isVertical}) {
    final Rect rect;
    if (_usesStackedVideoLayout) {
      rect = Rect.fromLTWH(0, top, maxWidth, _stackedPlayerHeight(false));
    } else {
      final wide = maxWidth / maxHeight >= kScreenRatio;
      final verticalSplit = enableVerticalExpand && isVertical && !isPortrait;
      final left = padding.left;
      final width = _embeddedLandscapePlayerWidth;
      final height = width / Style.aspectRatio16x9;
      if (verticalSplit) {
        final playerWidth = _landscapeSplitPlayerHeight / Style.aspectRatio16x9;
        final leadingPanel = wide
            ? (maxWidth - padding.horizontal - playerWidth) / 2
            : 0.0;
        rect = Rect.fromLTWH(
          left + leadingPanel,
          top,
          playerWidth,
          _landscapeSplitPlayerHeight,
        );
      } else if (!wide) {
        rect = Rect.fromLTWH(
          left,
          top,
          maxWidth - padding.horizontal,
          _almostSquarePlayerHeight,
        );
      } else if (height > maxHeight) {
        rect = Rect.fromLTWH(
          left,
          top,
          _landscapeSplitPlayerHeight * Style.aspectRatio16x9,
          _landscapeSplitPlayerHeight,
        );
      } else {
        rect = Rect.fromLTWH(left, top, width, height);
      }
    }
    return rect.intersect(Rect.fromLTWH(0, 0, maxWidth, maxHeight));
  }

  Widget _buildStatusBarStrip({
    required double height,
    required Brightness brightness,
    Color backgroundColor = Colors.black,
    Brightness statusBarBrightness = .dark,
    Brightness statusBarIconBrightness = .light,
  }) => Builder(
    builder: (context) =>
        SeamlessVideoTransitionCoordinator.shouldUseDarkStatusBarStyle(context)
        ? SimpleAppBar(
            height: height,
            backgroundColor: backgroundColor,
            brightness: brightness,
            statusBarBrightness: statusBarBrightness,
            statusBarIconBrightness: statusBarIconBrightness,
          )
        : ColoredBox(
            color: backgroundColor,
            child: SizedBox(height: height, width: double.infinity),
          ),
  );

  Widget _buildSeamlessEntryTabBarPlaceholder(
    BuildContext context, {
    bool showIntro = true,
    String? introText,
    bool needIndicator = true,
    bool includeMargin = true,
  }) {
    final tabLabels = [
      if (showIntro)
        videoDetailController.isFileSource ? '离线视频' : introText ?? '简介',
      if (videoDetailController.showReply) '评论',
      if (_shouldShowSeasonPanel) '播放列表',
    ];
    final activeIndex = tabLabels.isEmpty
        ? -1
        : videoDetailController.tabCtr.index.clamp(0, tabLabels.length - 1);
    final showSelectedPill = needIndicator && tabLabels.length > 1;
    if (!PiliGlass.enabled) {
      return SizedBox(
        height: PiliGlass.playbackBarHeight,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: theme.dividerColor.withValues(alpha: 0.1),
              ),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              spacing: 28,
              children: [
                for (var i = 0; i < tabLabels.length; i++)
                  Text(
                    tabLabels[i],
                    style: TextStyle(
                      fontSize: 13,
                      color: showSelectedPill && i == activeIndex
                          ? colorScheme.primary
                          : !showSelectedPill
                          ? colorScheme.onSurface
                          : colorScheme.onSurfaceVariant,
                      fontWeight: showSelectedPill && i == activeIndex
                          ? FontWeight.w500
                          : null,
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    final isDark = colorScheme.brightness == Brightness.dark;
    final isPureBlack = isDark && colorScheme.surface == Colors.black;
    final baseTint = isDark
        ? (isPureBlack
              ? Color.lerp(
                  const Color(0xFF1C1C20),
                  colorScheme.surfaceContainerHigh,
                  0.20,
                )!
              : Color.lerp(
                  const Color(0xFF141418),
                  colorScheme.surfaceContainerHigh,
                  0.25,
                )!)
        : Color.lerp(
            const Color(0xFFFAFAFA),
            colorScheme.surfaceContainerHigh,
            0.28,
          )!;
    final pillColor = PiliGlass.selectionPillColor(context);
    final selectedStyle =
        (TabBarTheme.of(context).labelStyle?.copyWith(fontSize: 13) ??
                const TextStyle(fontSize: 13))
            .copyWith(
              color: colorScheme.onSurface,
              fontWeight: FontWeight.w600,
            );
    final unselectedStyle =
        (TabBarTheme.of(context).labelStyle?.copyWith(fontSize: 13) ??
                const TextStyle(fontSize: 13))
            .copyWith(
              color: colorScheme.onSurfaceVariant,
            );
    final enableShowDanmaku =
        videoDetailController.plPlayerController.enableShowDanmaku.value;
    const barRadius = PiliGlass.playbackBarHeight / 2;
    final capsule = SizedBox(
      height: PiliGlass.playbackBarHeight,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: baseTint.withValues(
            alpha: PiliGlass.settings.tintOpacity,
          ),
          borderRadius: BorderRadius.circular(barRadius),
          border: Border.all(
            color: isDark
                ? const Color(0x28FFFFFF)
                : const Color(0x88FFFFFF),
            width: isDark ? 0.75 : 0.85,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.14),
              blurRadius: 24,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            tabLabels.isEmpty
                ? const Spacer()
                : Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: 96.0 * tabLabels.length,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(5),
                          child: Row(
                            children: [
                              for (var i = 0; i < tabLabels.length; i++)
                                Expanded(
                                  child: DecoratedBox(
                                    decoration:
                                        showSelectedPill && i == activeIndex
                                        ? BoxDecoration(
                                            color: pillColor,
                                            borderRadius:
                                                BorderRadius.circular(
                                                  (PiliGlass.playbackBarHeight -
                                                          10) /
                                                      2,
                                                ),
                                          )
                                        : const BoxDecoration(),
                                    child: Center(
                                      child: Text(
                                        tabLabels[i],
                                        softWrap: false,
                                        overflow: TextOverflow.visible,
                                        style:
                                            showSelectedPill &&
                                                i == activeIndex
                                            ? selectedStyle
                                            : !showSelectedPill
                                            ? unselectedStyle.copyWith(
                                                color: colorScheme.onSurface,
                                              )
                                            : unselectedStyle,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
            SizedBox(
              width: 64,
              height: 32,
              child: Center(
                child: Text(
                  '发弹幕',
                  style: TextStyle(
                    fontSize: 12,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            SizedBox.square(
              dimension: 38,
              child: Icon(
                size: 22,
                enableShowDanmaku ? CustomIcons.dm_on : CustomIcons.dm_off,
                color: enableShowDanmaku
                    ? colorScheme.secondary
                    : colorScheme.outline,
              ),
            ),
            const SizedBox(width: 14),
          ],
        ),
      ),
    );
    if (!includeMargin) return capsule;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        PiliGlass.playbackBarHorizontalMargin,
        PiliGlass.playbackBarVerticalMargin,
        PiliGlass.playbackBarHorizontalMargin,
        0,
      ),
      child: capsule,
    );
  }

  Widget _buildSeamlessEntryShell() {
    final topBarHeight = removeAppBar(false) ? 0.0 : padding.top;
    final isVertical = videoDetailController.isVertical.value;
    final playerRect = _seamlessEntryPlayerRect(
      topBarHeight,
      isVertical: isVertical,
    );
    final coordinator = SeamlessVideoTransitionCoordinator.instance
      ..updateEntryPlayerRect(seamlessTransitionTag, playerRect);
    final barReserve = PiliGlass.enabled
        ? PiliGlass.playbackBarClearance
        : PiliGlass.playbackBarHeight;
    final wide = maxWidth / maxHeight >= kScreenRatio;
    final verticalSplit = enableVerticalExpand && isVertical && !isPortrait;
    final embeddedWidth = _embeddedLandscapePlayerWidth;
    final embeddedHeight = embeddedWidth / Style.aspectRatio16x9;
    final rightPanelWidth = maxWidth - playerRect.right - padding.right;
    Widget wrapPlaceholder(
      Widget Function(BuildContext context) builder,
      double shellOpacity,
    ) => shellOpacity < 0.999
        ? Opacity(
            opacity: shellOpacity.clamp(0.0, 1.0),
            child: Builder(builder: builder),
          )
        : Builder(builder: builder);
    final body = Builder(
      builder: (shellContext) {
        final shellOpacity =
            SeamlessVideoTransitionCoordinator.entryShellOpacity(shellContext);
        final surfaceColor = shellOpacity >= 0.999
            ? colorScheme.surface
            : colorScheme.surface.withValues(alpha: shellOpacity);
        final blackColor = shellOpacity >= 0.999
            ? Colors.black
            : Colors.black.withValues(alpha: shellOpacity);
        final background = _usesStackedVideoLayout
            ? ColoredBox(
                color: surfaceColor,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: min(
                        playerRect.bottom,
                        max(0.0, maxHeight - barReserve),
                      ),
                    ),
                    wrapPlaceholder(
                      _buildSeamlessEntryTabBarPlaceholder,
                      shellOpacity,
                    ),
                    Expanded(child: ColoredBox(color: surfaceColor)),
                  ],
                ),
              )
            : ColoredBox(color: surfaceColor);
        return Stack(
          fit: StackFit.expand,
          children: [
            background,
            if (!_usesStackedVideoLayout)
              if ((wide || verticalSplit) && rightPanelWidth >= 120)
                Positioned(
                  top: topBarHeight,
                  left: playerRect.right,
                  right: padding.right,
                  child: wrapPlaceholder(
                    (context) => _buildSeamlessEntryTabBarPlaceholder(
                      context,
                      showIntro: verticalSplit
                          ? false
                          : embeddedHeight > maxHeight
                          ? true
                          : (videoDetailController.isFileSource
                                ? true
                                : (videoDetailController.isUgc &&
                                      videoDetailController.showRelatedVideo)),
                      introText: verticalSplit || embeddedHeight > maxHeight
                          ? null
                          : '相关视频',
                    ),
                    shellOpacity,
                  ),
                )
              else if (!wide && !verticalSplit)
                Positioned(
                  top: min(
                    playerRect.bottom,
                    max(0.0, maxHeight - barReserve),
                  ),
                  left: padding.left,
                  right: padding.right,
                  child: wrapPlaceholder(
                    (context) => _buildSeamlessEntryTabBarPlaceholder(
                      context,
                      needIndicator: false,
                    ),
                    shellOpacity,
                  ),
                ),
            if (topBarHeight > 0)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: topBarHeight,
                child: _buildStatusBarStrip(
                  height: topBarHeight,
                  brightness: colorScheme.brightness,
                  backgroundColor: blackColor,
                ),
              ),
            if (!playerRect.isEmpty)
              Positioned.fromRect(
                rect: playerRect,
                child: Stack(
                  fit: StackFit.expand,
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      top: topBarHeight > 0 ? -1 : 0,
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child:
                          SeamlessVideoTransitionCoordinator
                              .shouldHideEntryPlayerBackdrop(shellContext)
                          ? const SizedBox.shrink()
                          : ColoredBox(
                              color: blackColor,
                              isAntiAlias: false,
                            ),
                    ),
                    coordinator.entryCoverImage(
                      shellContext,
                      seamlessTransitionTag,
                      playerRect.size,
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
    return videoDetailController.plPlayerController.darkVideoPage
        ? Theme(data: theme, child: body)
        : body;
  }

  @override
  Widget build(BuildContext context) {
    if (seamlessTransitionTag != null &&
        !_seamlessDeferredContentReady &&
        !videoDetailController.plPlayerController.isPipMode) {
      return Obx(_buildSeamlessEntryShell);
    }
    Widget child;
    if (videoDetailController.plPlayerController.isPipMode) {
      child = plPlayer(width: maxWidth, height: maxHeight, isPipMode: true);
    } else if (_usesStackedVideoLayout) {
      child = Obx(() => _layoutV(false));
    } else if (maxWidth / maxHeight >= kScreenRatio) {
      child = childWhenDisabledLandscape;
    } else {
      child = childWhenDisabledAlmostSquare;
    }
    if (videoDetailController.plPlayerController.keyboardControl) {
      child = PlayerFocus(
        plPlayerController: videoDetailController.plPlayerController,
        introController: introController,
        onSendDanmaku: videoDetailController.showShootDanmakuSheet,
        canPlay: _canPlay,
        onSkipSegment: videoDetailController.onSkipSegment,
        child: child,
      );
    }
    child = Material(child: child);
    child = videoDetailController.plPlayerController.darkVideoPage
        ? Theme(data: theme, child: child)
        : child;
    if (!PiliPlaybackDiagnostics.enabled) return child;
    return PiliGlassPlaybackPerformanceMonitor(
      label: heroTag,
      child: child,
    );
  }

  bool _canPlay() {
    if (videoDetailController.autoPlay) return true;
    handlePlay();
    return false;
  }

  Widget buildTabBar({
    bool needIndicator = true,
    String? introText,
    bool showIntro = true,
    VoidCallback? onTap,
  }) {
    final tabs = [
      if (showIntro)
        videoDetailController.isFileSource ? '离线视频' : introText ?? '简介',
      if (videoDetailController.showReply) '评论',
      if (_shouldShowSeasonPanel) '播放列表',
    ];
    if (videoDetailController.tabCtr.length != tabs.length) {
      videoDetailController.tabCtr.dispose();
      videoDetailController.tabCtr = TabController(
        vsync: videoDetailController,
        length: tabs.length,
        initialIndex: tabs.isEmpty
            ? 0
            : videoDetailController.tabCtr.index.clamp(0, tabs.length - 1),
      );
    }

    final flag = !needIndicator || tabs.length == 1;

    void onTabTap(int value) {
      void animToTop() {
        if (onTap != null) {
          onTap();
          return;
        }
        String text = tabs[value];
        if (videoDetailController.isFileSource ||
            text == '简介' ||
            text == '相关视频') {
          videoDetailController.introScrollCtr?.animToTop();
        } else if (text.startsWith('评论')) {
          _videoReplyController.animateToTop();
        }
      }

      if (flag) {
        animToTop();
      } else if (!videoDetailController.tabCtr.indexIsChanging) {
        animToTop();
      }
    }

    Widget tabBar() {
      return TabBar(
        padding: .zero,
        dividerHeight: 0,
        labelPadding: .zero,
        dividerColor: Colors.transparent,
        controller: videoDetailController.tabCtr,
        indicator: flag ? const BoxDecoration() : null,
        labelColor: flag ? colorScheme.onSurface : null,
        labelStyle:
            TabBarTheme.of(context).labelStyle?.copyWith(fontSize: 13) ??
            const TextStyle(fontSize: 13),
        onTap: onTabTap,
        tabs: tabs.map((text) {
          if (text == '评论') {
            return Obx(() {
              final count = _videoReplyController.count.value;
              return Tab(
                child: Text(
                  '评论${count == -1 ? '' : ' ${NumUtils.numFormat(count)}'}',
                  softWrap: false,
                  overflow: .visible,
                ),
              );
            });
          } else {
            return Tab(
              child: Text(text, softWrap: false, overflow: .visible),
            );
          }
        }).toList(),
      );
    }

    Widget leftTabs({required bool liquid}) {
      if (tabs.isEmpty) return const Spacer();

      final currentTabBar = tabBar();
      Widget current = currentTabBar;
      if (liquid && !flag) {
        Widget buildLiquid(List<String> labels) => PiliGlassTabBar(
          controller: videoDetailController.tabCtr,
          labels: labels,
          current: currentTabBar,
          onTap: onTabTap,
          height: PiliGlass.playbackBarHeight,
          labelStyle:
              TabBarTheme.of(context).labelStyle?.copyWith(fontSize: 13) ??
              const TextStyle(fontSize: 13),
        );

        if (tabs.contains('评论')) {
          current = Obx(() {
            final count = _videoReplyController.count.value;
            return buildLiquid(
              tabs
                  .map(
                    (text) => text == '评论'
                        ? '评论${count == -1 ? '' : ' ${NumUtils.numFormat(count)}'}'
                        : text,
                  )
                  .toList(),
            );
          });
        } else {
          current = buildLiquid(tabs);
        }
      }

      return Expanded(
        child: Align(
          alignment: .centerLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 96.0 * tabs.length),
            child: current,
          ),
        ),
      );
    }

    Widget barContent({required bool liquid}) => Row(
      children: [
        leftTabs(liquid: liquid),
        SizedBox(
          height: 32,
          child: TextButton(
            style: const ButtonStyle(
              padding: WidgetStatePropertyAll(.zero),
            ),
            onPressed: videoDetailController.showShootDanmakuSheet,
            child: Text(
              '发弹幕',
              style: TextStyle(
                fontSize: 12,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
        SizedBox.square(
          dimension: 38,
          child: Obx(
            () {
              final ctr = videoDetailController.plPlayerController;
              final enableShowDanmaku = ctr.enableShowDanmaku.value;
              return IconButton(
                onPressed: () {
                  final newVal = !enableShowDanmaku;
                  ctr.enableShowDanmaku.value = newVal;
                  if (!ctr.tempPlayerConf) {
                    GStorage.setting.put(
                      SettingBoxKey.enableShowDanmaku,
                      newVal,
                    );
                  }
                },
                icon: Icon(
                  size: 22,
                  enableShowDanmaku ? CustomIcons.dm_on : CustomIcons.dm_off,
                  color: enableShowDanmaku
                      ? colorScheme.secondary
                      : colorScheme.outline,
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 14),
      ],
    );

    final currentBar = DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: theme.dividerColor.withValues(alpha: 0.1),
          ),
        ),
      ),
      child: SizedBox(
        height: PiliGlass.playbackBarHeight,
        child: barContent(liquid: false),
      ),
    );

    final bar = PiliGlassPlaybackBar(
      currentChild: currentBar,
      child: barContent(liquid: true),
    );
    if (PiliGlass.enabled &&
        seamlessTransitionTag != null &&
        !_seamlessGlassBarReady) {
      return _buildSeamlessEntryTabBarPlaceholder(
        context,
        showIntro: showIntro,
        introText: introText,
        needIndicator: needIndicator,
        includeMargin: false,
      );
    }
    final returning = _seamlessReturningListenable;
    if (returning == null || !PiliGlass.enabled) {
      return bar;
    }
    return ValueListenableBuilder<bool>(
      valueListenable: returning,
      child: bar,
      builder: (context, isReturning, child) => isReturning
          ? _buildSeamlessEntryTabBarPlaceholder(
              context,
              showIntro: showIntro,
              introText: introText,
              needIndicator: needIndicator,
              includeMargin: false,
            )
          : child!,
    );
  }

  Widget _landscapeFullscreenPlayerHost(Widget child) {
    if (!videoDetailController.horizontalScreen) {
      return child;
    }
    return KeyedSubtree(
      key: _landscapeFullscreenPlayerKey,
      child: Opacity(
        opacity: _isLandscapeFullscreenOverlayActive ? 0 : 1,
        child: child,
      ),
    );
  }

  Widget _buildManualPlay(ValueListenable<bool>? returning) {
    if (!videoDetailController.autoPlay) {
      final manualCover = VideoCoverLayout(
        cover: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            if (!_showSeamlessSnapshot)
              Obx(
                () => NetworkImgLayer.adaptive(
                  quality: 60,
                  type: .emote,
                  isCacheWidth: true,
                  fit: isPortrait ? .cover : .contain,
                  src: videoDetailController.cover.value,
                  placeHolder: () => const ColoredBox(color: Colors.black),
                ),
              ),
            if (videoDetailController.isUgc)
              SponsorBlockCoverBadge(
                bvid: videoDetailController.bvid,
                aid: videoDetailController.aid,
                top: 12,
                left: 12,
              ),
          ],
        ),
        playIcon: const PlayIcon(),
        toolbar: Row(
          children: [
            SizedBox(
              width: 42,
              height: 34,
              child: IconButton(
                tooltip: '返回',
                icon: const Icon(
                  FontAwesomeIcons.arrowLeft,
                  size: 15,
                  color: Colors.white,
                  shadows: _kIconShaows,
                ),
                onPressed: Get.back,
              ),
            ),
            SizedBox(
              width: 42,
              height: 34,
              child: IconButton(
                tooltip: '返回主页',
                icon: const Icon(
                  FontAwesomeIcons.house,
                  size: 15,
                  color: Colors.white,
                  shadows: _kIconShaows,
                ),
                onPressed: videoDetailController.plPlayerController.onCloseAll,
              ),
            ),
            const Spacer(),
            _moreBtn(Colors.white, shadows: _kIconShaows),
          ],
        ),
        onPlay: handlePlay,
      );
      if (returning != null) {
        return ValueListenableBuilder<bool>(
          valueListenable: returning,
          child: manualCover,
          builder: (context, isReturning, cover) =>
              isReturning ? const SizedBox.shrink() : cover!,
        );
      }
      return manualCover;
    }
    return const SizedBox.shrink();
  }

  Widget videoPlayer({double? width, double? height}) {
    final isFullScreen = this.isFullScreen;
    final resolvedWidth = width ?? maxWidth;
    final resolvedHeight = height ?? _stackedPlayerHeight(isFullScreen);
    final seamlessTag = seamlessTransitionTag;
    final coordinator = SeamlessVideoTransitionCoordinator.instance;
    final returning = coordinator.isReturning(seamlessTag);
    final coverToPlayerReturning =
        _seamlessTransitionMode == SeamlessTransitionMode.coverToPlayer
        ? returning
        : null;
    if (coverToPlayerReturning != null) {
      coordinator.updatePlayerHeight(seamlessTag, resolvedHeight);
      final topBarHeight = removeAppBar(isFullScreen) ? 0.0 : padding.top;
      final resolvedRect = isFullScreen || _usesStackedVideoLayout
          ? Rect.fromLTWH(0, topBarHeight, resolvedWidth, resolvedHeight)
          : _seamlessEntryPlayerRect(
              topBarHeight,
              isVertical: videoDetailController.isVertical.value,
            );
      coordinator.updatePlayerRect(seamlessTag, resolvedRect);
    }

    Widget? overlay;
    if (isPortrait && _usesStackedVideoLayout) {
      overlay = Builder(builder: _buildOverlayToolBar);
    } else {
      _clearOverlay();
    }

    final child = Stack(
      fit: .passthrough,
      clipBehavior: .none,
      children: [
        const Positioned(
          top: -1,
          left: 0,
          right: 0,
          bottom: 0,
          child: ColoredBox(
            color: Colors.black,
            isAntiAlias: false,
          ),
        ),

        if (seamlessTag == null || _mountSeamlessPlayer)
          if (coverToPlayerReturning != null)
            Positioned.fill(
              child: ValueListenableBuilder<bool>(
                valueListenable: coverToPlayerReturning,
                child: plPlayer(width: resolvedWidth, height: resolvedHeight),
                builder: (context, isReturning, player) => Offstage(
                  offstage: isReturning,
                  child: player!,
                ),
              ),
            )
          else
            plPlayer(width: resolvedWidth, height: resolvedHeight),

        if (returning != null && !_seamlessSnapshotOpacity.isDismissed)
          Positioned.fill(
            child: ValueListenableBuilder<bool>(
              valueListenable: returning,
              child: LayoutBuilder(
                builder: (context, constraints) => Obx(
                  () => coordinator.entryCoverImage(
                    context,
                    seamlessTag,
                    constraints.biggest,
                    opacity: _seamlessSnapshotOpacity,
                    onPlay: videoDetailController.autoPlay ? null : handlePlay,
                  ),
                ),
              ),
              builder: (context, isReturning, child) =>
                  isReturning ? const SizedBox.shrink() : child!,
            ),
          ),

        if (seamlessTag == null || _seamlessDeferredContentReady) ...[
          Obx(() => _buildManualPlay(returning)),
          if (_showSeamlessSnapshot)
            Obx(() {
              final player = videoDetailController.plPlayerController;
              final failed =
                  player.cid == videoDetailController.cid.value &&
                  player.dataStatus.value == .error;
              if (!videoDetailController.autoPlay ||
                  !(_seamlessRetryAvailable || failed)) {
                return const SizedBox.shrink();
              }
              return Center(
                child: FilledButton.tonalIcon(
                  onPressed: _retrySeamlessPlayback,
                  icon: const Icon(Icons.refresh),
                  label: const Text('重试播放'),
                ),
              );
            }),

          if (videoDetailController.plPlayerController.enableBlock ||
              videoDetailController.continuePlayingPart)
            Positioned(
              left: 16,
              top: 0,
              bottom: 0,
              width: min(260.0, resolvedWidth * 0.72),
              child: Obx(
                () => IgnorePointer(
                  ignoring: !videoDetailController.cardsVisible.value,
                  child: PlayerMenuLayout(
                    isFullScreen: isFullScreen,
                    child: AnimatedList(
                      padding: EdgeInsets.zero,
                      key: videoDetailController.listKey,
                      reverse: true,
                      shrinkWrap: true,
                      initialItemCount: videoDetailController.listData.length,
                      itemBuilder: (context, index, animation) =>
                          videoDetailController.buildItem(
                            videoDetailController.listData[index],
                            animation,
                          ),
                    ),
                  ),
                ),
              ),
            ),

          Obx(_buildSteinEdge),
        ],

        ?overlay,
      ],
    );
    return _landscapeFullscreenPlayerHost(child);
  }

  Widget _buildSteinItem(Choice item) {
    return FilledButton.tonal(
      style: FilledButton.styleFrom(
        shape: const RoundedRectangleBorder(
          borderRadius: .all(.circular(6)),
        ),
        backgroundColor: theme.colorScheme.secondaryContainer.withValues(
          alpha: 0.8,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: 15,
          vertical: 10,
        ),
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: () {
        ugcIntroController.onChangeEpisode(item, isStein: true);
        videoDetailController.getSteinEdgeInfo(item.id);
      },
      child: Text(item.option!),
    );
  }

  Widget _buildSteinEdge() {
    if (videoDetailController.showSteinEdgeInfo.value) {
      try {
        return Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              bottom: plPlayerController?.showControls.value == true ? 75 : 16,
            ),
            child: Wrap(
              spacing: 25,
              runSpacing: 10,
              children: videoDetailController
                  .steinEdgeInfo!
                  .edges!
                  .questions!
                  .first
                  .choices!
                  .map(_buildSteinItem)
                  .toList(),
            ),
          ),
        );
      } catch (e) {
        if (kDebugMode) debugPrint('build stein edges: $e');
        return const SizedBox.shrink();
      }
    }
    return const SizedBox.shrink();
  }

  Widget localIntroPanel({
    bool needCtr = true,
    double topInset = 0,
  }) {
    return ScaffoldLayout(
      body: CustomScrollView(
        controller: needCtr
            ? videoDetailController.effectiveIntroScrollCtr
            : null,
        physics: !needCtr ? platformAlwaysClampingPhysics : null,
        key: const PageStorageKey(CommonIntroController),
        slivers: [
          if (topInset > 0) SliverToBoxAdapter(child: SizedBox(height: topInset)),
          SliverPadding(
            padding: .only(top: 7, bottom: padding.bottom + 100),
            sliver: const LocalIntroPanel(),
          ),
        ],
      ),
      fab: Padding(
        padding: .only(
          right: kFloatingActionButtonMargin,
          bottom: kFloatingActionButtonMargin + padding.bottom,
        ),
        child: FloatingActionButton(
          onPressed: localIntroController.jumpToCurr,
          child: const Icon(Icons.gps_fixed),
        ),
      ),
    );
  }

  Widget videoIntro({
    bool needRelated = true,
    bool needCtr = true,
    double topInset = 0,
  }) {
    if (seamlessTransitionTag != null && !_seamlessDeferredContentReady) {
      return const SizedBox.expand();
    }
    if (videoDetailController.isFileSource) {
      return localIntroPanel(needCtr: needCtr, topInset: topInset);
    }

    Widget child = CustomScrollView(
      key: const PageStorageKey(CommonIntroController),
      controller: needCtr
          ? videoDetailController.effectiveIntroScrollCtr
          : null,
      physics: !needCtr ? platformAlwaysClampingPhysics : null,
      slivers: [
        if (topInset > 0) SliverToBoxAdapter(child: SizedBox(height: topInset)),
        if (videoDetailController.isUgc) ...[
          UgcIntroPanel(
            key: videoIntroKey,
            heroTag: heroTag,
            showAiBottomSheet: showAiBottomSheet,
            showEpisodes: showEpisodes,
            onShowMemberPage: onShowMemberPage,
            isPortrait: isPortrait,
          ),
          if (needRelated &&
              videoDetailController.showRelatedVideo &&
              (seamlessTransitionTag == null ||
                  _seamlessSecondaryPanelsReady)) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: Style.safeSpace),
                child: Divider(
                  height: 1,
                  indent: 12,
                  endIndent: 12,
                  color: colorScheme.outline.withValues(alpha: .08),
                ),
              ),
            ),
            RelatedVideoPanel(key: videoRelatedKey, heroTag: heroTag),
          ],
        ] else
          PgcIntroPage(
            key: videoIntroKey,
            heroTag: heroTag,
            showEpisodes: showEpisodes,
            showIntroDetail: showIntroDetail,
            isPortrait: isPortrait,
          ),
        SliverToBoxAdapter(
          child: SizedBox(
            height:
                (videoDetailController.isPlayAll && !isPortrait
                    ? 80
                    : Style.safeSpace) +
                padding.bottom,
          ),
        ),
      ],
    );

    if (videoDetailController.isPlayAll) {
      child = IntroLayout(
        body: child,
        playlist: Padding(
          padding: .only(left: 12, right: 12, bottom: 12 + padding.bottom),
          child: Material(
            type: .transparency,
            child: InkWell(
              onTap: () => videoDetailController.showMediaListPanel(context),
              borderRadius: const .all(.circular(14)),
              child: PiliGlassNavigationSurface(
                radius: 14,
                currentChild: Container(
                  height: 54,
                  padding: const .symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: colorScheme.secondaryContainer.withValues(
                      alpha: 0.95,
                    ),
                    borderRadius: const .all(.circular(14)),
                  ),
                  child: _buildPlaylistBarContent(),
                ),
                child: SizedBox(
                  height: 54,
                  child: Padding(
                    padding: const .symmetric(horizontal: 16),
                    child: _buildPlaylistBarContent(),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return KeepAliveWrapper(child: child);
  }

  Widget _buildPlaylistBarContent() => Row(
    spacing: 10,
    children: [
      const Icon(Icons.playlist_play, size: 24),
      Expanded(
        child: Text(
          videoDetailController.watchLaterTitle,
          style: TextStyle(
            color: colorScheme.onSecondaryContainer,
            fontWeight: .bold,
            letterSpacing: 0.2,
          ),
        ),
      ),
      const Icon(Icons.keyboard_arrow_up_rounded, size: 26),
    ],
  );

  Widget get seasonPanel {
    if (seamlessTransitionTag != null && !_seamlessSecondaryPanelsReady) {
      return const SizedBox.expand();
    }
    if (videoDetailController.isUgc) return ugcSeasonPanel;
    return pgcSeasonPanel;
  }

  Widget get pgcSeasonPanel {
    final topInset = _playbackContentTopInset;
    final hasSeasons = pgcIntroController.pgcItem.hasSeasons;
    Widget child = EpisodePanel(
      type: .pgc,
      isSidePanel: true,
      enableSlide: false,
      introController: introController,
      topInset: hasSeasons ? 0 : topInset,
    );
    if (hasSeasons) {
      child = Column(
        children: [
          Padding(
            padding: EdgeInsets.only(left: 12, top: 8 + topInset, right: 12),
            child: Builder(
              builder: (context) => pgc.SeasonPanel(
                pgcController: pgcIntroController,
                onSeasonChanged: () {
                  if (context.mounted) (context as Element).markNeedsBuild();
                  final introState = videoIntroKey.currentState;
                  if (introState != null && introState.mounted) {
                    introState.setState(() {});
                  }
                },
              ),
            ),
          ),
          Expanded(child: child),
        ],
      );
    }
    return KeepAliveWrapper(child: child);
  }

  Widget get ugcSeasonPanel {
    final videoDetail = ugcIntroController.videoDetail.rawValue;
    final topInset = _playbackContentTopInset;
    final hasHeaderAboveList =
        videoDetail.ugcSeason != null || !videoDetail.hasParts;
    return KeepAliveWrapper(
      child: Column(
        children: [
          if (hasHeaderAboveList && topInset > 0) SizedBox(height: topInset),
          if (videoDetail.hasParts)
            if (videoDetail.ugcSeason != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: PagePanel(
                  showList: false,
                  showEpisodes: showEpisodes,
                  ugcIntroController: ugcIntroController,
                ),
              )
            else
              Expanded(
                child: EpisodePanel(
                  type: .part,
                  isSidePanel: true,
                  enableSlide: false,
                  onReverse: () => onReversePlay(isSeason: false),
                  introController: introController,
                  topInset: topInset,
                ),
              ),
          if (videoDetail.ugcSeason != null) ...[
            if (videoDetail.hasParts) ...[
              const SizedBox(height: 8),
              Divider(
                height: 1,
                color: colorScheme.outline.withValues(alpha: 0.1),
              ),
            ],
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: ugc.SeasonPanel(
                canTap: false,
                showEpisodes: showEpisodes,
                ugcIntroController: ugcIntroController,
              ),
            ),
            Expanded(
              child: EpisodePanel(
                type: .season,
                isSidePanel: true,
                enableSlide: false,
                onReverse: () => onReversePlay(isSeason: true),
                introController: introController,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget videoReplyPanel({bool isNested = false, double topInset = 0}) {
    if (seamlessTransitionTag != null && !_seamlessSecondaryPanelsReady) {
      return const SizedBox.expand();
    }
    return VideoReplyPanel(
      key: videoReplyPanelKey,
      isNested: isNested,
      heroTag: heroTag,
      useLiquidGlass: true,
      topInset: topInset,
    );
  }

  // ai总结
  void showAiBottomSheet() {
    videoDetailController.childKey.currentState?.showBottomSheet(
      constraints: const BoxConstraints(),
      (context) =>
          AiConclusionPanel(item: ugcIntroController.aiConclusionResult!),
    );
  }

  void showIntroDetail(
    PgcInfoModel videoDetail,
    List<VideoTagItem>? videoTags,
  ) {
    videoDetailController.childKey.currentState?.showBottomSheet(
      constraints: const BoxConstraints(),
      (context) => PgcIntroPanel(
        item: videoDetail,
        videoTags: videoTags,
      ),
    );
  }

  void showEpisodes({EpisodeType? type, PgcEpisodeType? episodeType}) {
    final Widget child;
    if (type == null && !videoDetailController.isFileSource) {
      videoDetailController.showMediaListPanel(context);
      return;
    }
    final isModal = isFullScreen || videoDetailController.showVideoSheet;
    if (videoDetailController.isFileSource) {
      WidgetsBinding.instance.addPostFrameCallback(
        localIntroController.jumpToCurr,
      );
      child = SimpleScaffold(
        body: CustomScrollView(
          controller: videoDetailController.effectiveIntroScrollCtr,
          slivers: [
            SliverPadding(
              padding: .only(top: 7, bottom: padding.bottom + 100),
              sliver: const LocalIntroPanel(dismissOnChanged: true),
            ),
          ],
        ),
      );
    } else {
      child = EpisodePanel(
        type: type!,
        episodeType: episodeType,
        isSidePanel: false,
        enableSlide: !isModal,
        onReverse: () => onReversePlay(isSeason: type == .season),
        introController: introController,
      );
    }

    if (isModal) {
      PageUtils.showVideoBottomSheet(context, child: child);
    } else {
      videoDetailController.childKey.currentState?.showBottomSheet(
        constraints: const BoxConstraints(),
        (context) => child,
      );
    }
  }

  void onReversePlay({required bool isSeason}) {
    if (isSeason && videoDetailController.isPlayAll) {
      SmartDialog.showToast('当前为播放全部，合集不支持倒序');
      return;
    }

    final videoDetail = ugcIntroController.videoDetail.value;

    void updateIndex() {
      ugcIntroController.updateIndex(data: videoDetail, force: true);
    }

    if (isSeason) {
      if (!videoDetail.hasSeason) return;
      // reverse season
      final section =
          videoDetail.ugcSeason!.sections![ugcIntroController.sectionIndex];
      section
        ..isReversed = !section.isReversed
        ..episodes = section.episodes!.reversed.toList();

      if (!videoDetailController.plPlayerController.reverseFromFirst) {
        // keep current episode
        updateIndex();
      } else {
        // switch to first episode
        final episode = section.episodes!.first;
        if (episode.cid != videoDetailController.cid.value) {
          ugcIntroController.onChangeEpisode(episode);
        } else {
          updateIndex();
        }
      }
    } else {
      if (!videoDetail.hasParts) return;
      // reverse part
      videoDetail
        ..isPageReversed = !videoDetail.isPageReversed
        ..pages = videoDetail.pages!.reversed.toList();
      if (!videoDetailController.plPlayerController.reverseFromFirst) {
        // keep current episode
        updateIndex();
      } else {
        // switch to first episode
        final episode = videoDetail.pages!.first;
        if (episode.cid != videoDetailController.cid.value) {
          ugcIntroController.onChangeEpisode(episode);
        } else {
          updateIndex();
        }
      }
    }
  }

  void showViewPoints() {
    if (isFullScreen || videoDetailController.showVideoSheet) {
      final child = ViewPointsPage(
        enableSlide: false,
        videoDetailController: videoDetailController,
        plPlayerController: plPlayerController,
      );
      PageUtils.showVideoBottomSheet(
        context,
        child: videoDetailController.plPlayerController.darkVideoPage
            ? Theme(data: theme, child: child)
            : child,
      );
    } else {
      videoDetailController.childKey.currentState?.showBottomSheet(
        constraints: const BoxConstraints(),
        (context) => ViewPointsPage(
          videoDetailController: videoDetailController,
          plPlayerController: plPlayerController,
        ),
      );
    }
  }

  void onShowMemberPage(int mid) {
    videoDetailController.childKey.currentState?.showBottomSheet(
      constraints: const BoxConstraints(),
      dragHeight: 100,
      (context) => HorizontalMemberPage(
        mid: mid,
        videoDetailController: videoDetailController,
        ugcIntroController: ugcIntroController,
      ),
    );
  }
}
