import 'dart:async' show StreamSubscription, Timer, unawaited;
import 'dart:io' show Platform;
import 'dart:math';

import 'package:PiliPlus/build_config.dart';
import 'package:PiliPlus/common/assets.dart';
import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/custom_icon.dart';
import 'package:PiliPlus/common/widgets/flutter/pop_scope.dart';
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
import 'package:PiliPlus/common/widgets/sliver/video_header.dart';
import 'package:PiliPlus/common/widgets/svg/play_icon.dart';
import 'package:PiliPlus/models/common/episode_panel_type.dart';
import 'package:PiliPlus/models_new/pgc/pgc_info_model/result.dart';
import 'package:PiliPlus/models_new/video/video_detail/episode.dart' as ugc;
import 'package:PiliPlus/models_new/video/video_detail/page.dart';
import 'package:PiliPlus/models_new/video/video_detail/ugc_season.dart';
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
import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/plugin/pl_player/models/fullscreen_mode.dart';
import 'package:PiliPlus/plugin/pl_player/models/play_repeat.dart';
import 'package:PiliPlus/plugin/pl_player/models/play_status.dart';
import 'package:PiliPlus/plugin/pl_player/utils/fullscreen.dart';
import 'package:PiliPlus/plugin/pl_player/utils/pili_video_draw_policy.dart';
import 'package:PiliPlus/plugin/pl_player/view/view.dart';
import 'package:PiliPlus/plugin/pl_player/widgets/pili_filtered_video_surface.dart';
import 'package:PiliPlus/services/service_locator.dart';
import 'package:PiliPlus/services/shutdown_timer_service.dart'
    show shutdownTimerService;
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/android/bindings.g.dart';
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
import 'package:flutter/foundation.dart' show kDebugMode, clampDouble;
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
  bool _seamlessFirstFrameWatchStarted = false;
  late final AnimationController _seamlessSnapshotOpacity;
  late final Future<void> _seamlessTransitionFinished;
  AnimationController? _landscapeFullscreenTransition;
  AnimationController? _landscapeFullscreenOverlayTransition;
  StreamSubscription<bool>? _landscapeFullscreenSubscription;
  Timer? _landscapeFullscreenOverlayCleanupTimer;
  static const _landscapeFullscreenOverlayTimeout = Duration(
    milliseconds: 700,
  );
  Size? _landscapeFullscreenViewport;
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
    if (videoDetailController.videoType == .pgc) {
      return pgcIntroController.pgcItem.hasEpisodes;
    }
    return false;
  }

  final videoReplyPanelKey = GlobalKey();
  final videoRelatedKey = GlobalKey();
  final videoIntroKey = GlobalKey();

  @override
  void initState() {
    super.initState();

    _showSeamlessSnapshot = seamlessTransitionTag != null;
    _mountSeamlessPlayer = seamlessTransitionTag == null;
    _seamlessSnapshotOpacity = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
      value: seamlessTransitionTag == null ? 0 : 1,
    );
    _seamlessTransitionFinished = seamlessTransitionTag == null
        ? Future<void>.value()
        : SeamlessVideoTransitionCoordinator.instance.waitForArrival(
            seamlessTransitionTag,
          );

    videoDetailController = Get.put(VideoDetailController(), tag: heroTag);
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
      _videoReplyController = Get.put(
        VideoReplyController(
          aid: videoDetailController.aid,
          videoType: videoDetailController.videoType,
          heroTag: heroTag,
        ),
        tag: heroTag,
      );
    }

    videoSourceInit();

    if (seamlessTransitionTag != null) {
      unawaited(_waitForSeamlessTransition());
      Future<void>.delayed(const Duration(seconds: 15), () {
        if (mounted && _showSeamlessSnapshot) {
          setState(() {
            _mountSeamlessPlayer = true;
            _seamlessDeferredContentReady = true;
          });
          _hideSeamlessSnapshot();
        }
      });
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

  Future<void> _waitForSeamlessTransition() async {
    await _seamlessTransitionFinished;
    if (!mounted || !_showSeamlessSnapshot) {
      return;
    }
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || !_showSeamlessSnapshot) {
      return;
    }
    setState(() => _seamlessDeferredContentReady = true);
    if (!videoDetailController.autoPlay) {
      _hideSeamlessSnapshot(animate: false);
    }
  }

  void _hideSeamlessSnapshot({bool animate = true}) {
    if (!_showSeamlessSnapshot) {
      return;
    }
    setState(() => _showSeamlessSnapshot = false);
    if (animate) {
      _seamlessSnapshotOpacity.animateTo(0);
    } else {
      _seamlessSnapshotOpacity.value = 0;
    }
  }

  Future<void> _watchSeamlessFirstFrame() async {
    if (!_showSeamlessSnapshot || _seamlessFirstFrameWatchStarted) {
      return;
    }
    final videoController =
        videoDetailController.plPlayerController.videoController;
    if (videoController == null) {
      return;
    }
    _seamlessFirstFrameWatchStarted = true;
    try {
      await _seamlessTransitionFinished;
      if (!mounted || !_showSeamlessSnapshot) return;
      // Android now reports the first consumed texture frame. Mount behind the
      // snapshot after arrival so that consuming that frame can actually occur.
      setState(() => _mountSeamlessPlayer = true);
      await WidgetsBinding.instance.endOfFrame;
      await videoController.waitUntilFirstFrameRendered.timeout(
        const Duration(seconds: 15),
      );
    } catch (_) {}
    if (!mounted || !_showSeamlessSnapshot) {
      return;
    }
    setState(() => _mountSeamlessPlayer = true);
    await WidgetsBinding.instance.endOfFrame;
    await Future<void>.delayed(const Duration(milliseconds: 96));
    await WidgetsBinding.instance.endOfFrame;
    if (mounted && _showSeamlessSnapshot) {
      _hideSeamlessSnapshot();
    }
  }

  void positionListener(Duration position) {
    videoDetailController.playedTime = position;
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
    _watchSeamlessFirstFrame();
    final isPlaying = status.isPlaying;
    try {
      if (videoDetailController.scrollCtr.hasClients) {
        if (isPlaying) {
          if (!videoDetailController.isExpanding &&
              videoDetailController.scrollCtr.offset != 0 &&
              !videoDetailController.animationController.isAnimating) {
            videoDetailController.isExpanding = true;
            videoDetailController.animationController.forward(
              from:
                  1 -
                  videoDetailController.scrollCtr.offset /
                      videoDetailController.videoHeight,
            );
          } else {
            videoDetailController.refreshPage();
          }
        } else {
          videoDetailController.refreshPage();
        }
      }
    } catch (e) {
      if (kDebugMode) debugPrint('handle player status: $e');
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
    videoDetailController.autoPlay = true;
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
        ugcIntroController
          ..cancelTimer()
          ..videoDetail.close();
      } else {
        pgcIntroController.cancelTimer();
      }
    }

    if (!videoDetailController.removeSafeArea) {
      showSystemBar();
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
    final activeOverlayRect = _currentLandscapeFullscreenOverlayRect;
    if (previousFullscreenViewport case final previousSize?
        when previousSize != size && _isLandscapeFullscreenOverlayActive) {
      _syncLandscapeFullscreenLayout(
        targetFullscreen: isFullScreen,
        rebuild: false,
      );
    }
    _landscapeFullscreenViewport = size;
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
    final minVideoHeight = shortestSide / Style.aspectRatio16x9;
    final maxVideoHeight = max(size.longestSide * 0.65, shortestSide);
    videoDetailController
      ..isPortrait = isPortrait = maxHeight >= maxWidth
      ..minVideoHeight = minVideoHeight
      ..maxVideoHeight = maxVideoHeight
      ..videoHeight = videoDetailController.isVertical.value
          ? maxVideoHeight
          : minVideoHeight;

    theme = videoDetailController.plPlayerController.darkVideoPage
        ? ThemeUtils.darkTheme
        : Theme.of(context);
  }

  bool removeAppBar(bool isFullScreen) =>
      PlatformUtils.isDesktop ||
      videoDetailController.removeSafeArea ||
      (isWindowMode && isFullScreen && !isPortrait);

  Widget get childWhenDisabled {
    return Obx(
      () {
        final isFullScreen = this.isFullScreen;
        return SimpleScaffold(
          appBar: removeAppBar(isFullScreen)
              ? null
              : Obx(
                  () {
                    final scrollRatio = videoDetailController.scrollRatio.value;
                    final brightness = colorScheme.brightness;
                    final Brightness statusBarBrightness;
                    final Brightness statusBarIconBrightness;
                    final backgroundColor = isPortrait && scrollRatio > 0
                        ? Color.lerp(
                            Colors.black,
                            colorScheme.surface,
                            scrollRatio,
                          )!
                        : Colors.black;
                    if (isPortrait && scrollRatio >= 0.5) {
                      statusBarBrightness = brightness;
                      statusBarIconBrightness = brightness.reverse;
                    } else {
                      statusBarBrightness = .dark;
                      statusBarIconBrightness = .light;
                    }
                    return SimpleAppBar(
                      height: padding.top,
                      backgroundColor: backgroundColor,
                      brightness: brightness,
                      statusBarBrightness: statusBarBrightness,
                      statusBarIconBrightness: statusBarIconBrightness,
                    );
                  },
                ),
          body: ExtendedNestedScrollView(
            onlyOneScrollInBody: true,
            physics: platformClampingPhysics,
            key: videoDetailController.scrollKey,
            controller: videoDetailController.scrollCtr,
            scrollBehavior: const NoOverscrollIndicator(),
            pinnedHeaderSliverHeightBuilder: () {
              double pinnedHeight = this.isFullScreen || !isPortrait
                  ? maxHeight - (isWindowMode && !isPortrait ? 0 : padding.top)
                  : videoDetailController.isExpanding ||
                        videoDetailController.isCollapsing
                  ? videoDetailController.animHeight
                  : videoDetailController.isCollapsing ||
                        (plPlayerController?.playerStatus.isPlaying ?? false)
                  ? videoDetailController.minVideoHeight
                  : kToolbarHeight;
              if (videoDetailController.isExpanding &&
                  videoDetailController.animationController.value == 1) {
                videoDetailController.isExpanding = false;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  videoDetailController.scrollRatio.value = 0;
                  videoDetailController.refreshPage();
                });
              } else if (videoDetailController.isCollapsing &&
                  videoDetailController.animationController.value == 1) {
                videoDetailController.isCollapsing = false;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  videoDetailController.refreshPage();
                });
              }
              return pinnedHeight;
            },
            headerSliverBuilder: (context, innerBoxIsScrolled) {
              final height = isFullScreen || !isPortrait
                  ? maxHeight - (isWindowMode && !isPortrait ? 0 : padding.top)
                  : videoDetailController.isExpanding ||
                        videoDetailController.isCollapsing
                  ? videoDetailController.animHeight
                  : videoDetailController.videoHeight;
              return [
                VideoHeader(
                  minExtent: kToolbarHeight,
                  maxExtent: height,
                  minVideoHeight: videoDetailController.minVideoHeight,
                  onScrollRatioChanged: videoDetailController.scrollRatio.call,
                  child: Stack(
                    clipBehavior: .none,
                    children: [
                      SizedBox(
                        width: maxWidth,
                        height: height,
                        child: videoPlayer(width: maxWidth, height: height),
                      ),
                      _buildHeaderOverlay(),
                    ],
                  ),
                ),
              ];
            },
            body: MiniScaffold(
              key: videoDetailController.childKey,
              body: PiliGlassPlaybackLayout(
                bar: buildTabBar(onTap: videoDetailController.animToTop),
                child: tabBarView(
                  hitTestBehavior: .translucent,
                  controller: videoDetailController.tabCtr,
                  children: [
                    videoIntro(
                      isHorizontal: false,
                      needCtr: false,
                      topInset: _playbackContentTopInset,
                    ),
                    if (videoDetailController.showReply)
                      videoReplyPanel(
                        isNested: true,
                        topInset: _playbackContentTopInset,
                      ),
                    if (_shouldShowSeasonPanel)
                      _withPlaybackTopInset(seasonPanel),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  double get _playbackContentTopInset =>
      PiliGlass.enabled ? PiliGlass.playbackBarHeight : 0;

  Widget _withPlaybackTopInset(Widget child) {
    final topInset = _playbackContentTopInset;
    if (topInset == 0) return child;
    return Padding(
      padding: EdgeInsets.only(top: topInset),
      child: child,
    );
  }

  Widget _buildOverlayToolBar(double scrollRatio) {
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
    return Opacity(
      opacity: videoDetailController.scrollRatio.value,
      child: Container(
        color: colorScheme.surface,
        alignment: .topCenter,
        child: SizedBox(
          height: kToolbarHeight,
          child: Stack(
            clipBehavior: .none,
            children: [
              Align(
                alignment: .centerLeft,
                child: Row(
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
                        onPressed:
                            videoDetailController.plPlayerController.onCloseAll,
                      ),
                    ),
                  ],
                ),
              ),
              Center(child: playBtn),
              Align(
                alignment: .centerRight,
                child: videoDetailController.playedTime == null
                    ? _moreBtn(colorScheme.onSurface)
                    : SizedBox(
                        width: 42,
                        height: 34,
                        child: IconButton(
                          tooltip: "更多设置",
                          style: const ButtonStyle(
                            padding: WidgetStatePropertyAll(EdgeInsets.zero),
                          ),
                          onPressed: () =>
                              (videoDetailController.headerCtrKey.currentState
                                      as HeaderControlState?)
                                  ?.showSettingSheet(),
                          icon: Icon(
                            Icons.more_vert_outlined,
                            size: 19,
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderOverlay() {
    return Obx(
      () {
        final scrollRatio = videoDetailController.scrollRatio.value;
        if (scrollRatio == 0) {
          return const SizedBox.shrink();
        }
        return Positioned.fill(
          bottom: -1,
          child: GestureDetector(
            onTap: () {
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
            },
            behavior: .opaque,
            child: _buildOverlayToolBar(scrollRatio),
          ),
        );
      },
    );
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
      child: SimpleVideo(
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
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: transition,
          builder: (context, _) {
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
                  child: _buildLandscapeFullscreenTexture(rect.size),
                ),
              ],
            );
          },
        ),
      ),
    );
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
              child: SimpleVideo(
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
              : SimpleAppBar(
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
    final double videoHeight = maxHeight - padding.vertical;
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
                    width: introWidth,
                    height: maxHeight,
                    topInset: _playbackContentTopInset,
                  ),
                  if (videoDetailController.showReply)
                    videoReplyPanel(topInset: _playbackContentTopInset),
                  if (_shouldShowSeasonPanel)
                    _withPlaybackTopInset(seasonPanel),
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
          final double videoHeight = maxHeight - padding.vertical;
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
                child: videoIntro(
                  width: introWidth,
                  height: introHeight,
                ),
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
                        if (_shouldShowSeasonPanel)
                          _withPlaybackTopInset(seasonPanel),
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
    double width =
        clampDouble(maxHeight / maxWidth * 1.08, 0.5, 0.7) * maxWidth;
    if (maxWidth >= 560) {
      width = maxWidth - clampDouble(maxWidth - width, 280, 425);
    }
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
                  width: width,
                  height: introHeight,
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
                          RelatedVideoPanel(
                            key: videoRelatedKey,
                            heroTag: heroTag,
                          ),
                        ],
                      ),
                    ),
                  if (videoDetailController.showReply)
                    videoReplyPanel(topInset: _playbackContentTopInset),
                  if (_shouldShowSeasonPanel)
                    _withPlaybackTopInset(seasonPanel),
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
          : SimpleAppBar(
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

  Widget _childWhenDisabledAlmostSquareInner(bool isFullScreen) {
    final shouldShowSeasonPanel = _shouldShowSeasonPanel;
    final double height = maxHeight / 2.5;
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
                        width: () {
                          double flex = 1;
                          if (videoDetailController.showReply) flex++;
                          if (shouldShowSeasonPanel) flex++;
                          return maxWidth / flex;
                        }(),
                        height: bottomHeight,
                        topInset: _playbackContentTopInset,
                      ),
                    ),
                    if (videoDetailController.showReply)
                      Expanded(
                        child: videoReplyPanel(
                          topInset: _playbackContentTopInset,
                        ),
                      ),
                    if (shouldShowSeasonPanel)
                      Expanded(child: _withPlaybackTopInset(seasonPanel)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget manualPlayerWidget(double height) => Obx(() {
    if (!videoDetailController.autoPlay) {
      return Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: kToolbarHeight,
            child: Row(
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
                      shadows: [
                        Shadow(
                          blurRadius: 1.5,
                          color: Colors.black,
                        ),
                      ],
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
                      shadows: [
                        Shadow(
                          blurRadius: 1.5,
                          color: Colors.black,
                        ),
                      ],
                    ),
                    onPressed:
                        videoDetailController.plPlayerController.onCloseAll,
                  ),
                ),
                const Spacer(),
                _moreBtn(
                  Colors.white,
                  shadows: const [
                    Shadow(
                      blurRadius: 1.5,
                      color: Colors.black,
                    ),
                  ],
                ),
              ],
            ),
          ),
          Positioned(
            right: 12,
            top: height - 70,
            child: const PlayIcon(),
          ),
        ],
      );
    }
    return const SizedBox.shrink();
  });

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
    required double width,
    required double height,
    bool isPipMode = false,
  }) {
    _syncLandscapeVideoDrawDescription();
    _logLandscapeStableDraw(width: width, height: height);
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
                maxWidth: width,
                maxHeight: height,
                transformationController: _landscapeVideoTransformation,
                sharedVideoDrawDescription: isPipMode
                    ? null
                    : _landscapeVideoDrawDescription,
                plPlayerController: plPlayerController!,
                videoDetailController: videoDetailController,
                introController: introController,
                headerControl: HeaderControl(
                  key: videoDetailController.headerCtrKey,
                  isPortrait: isPortrait,
                  controller: videoDetailController.plPlayerController,
                  videoDetailCtr: videoDetailController,
                  heroTag: heroTag,
                ),
                danmuWidget: isPipMode && pipNoDanmaku
                    ? null
                    : Obx(
                        () => PlDanmaku(
                          key: ValueKey(videoDetailController.cid.value),
                          isPipMode: isPipMode,
                          cid: videoDetailController.cid.value,
                          playerController: plPlayerController!,
                          isFullScreen: plPlayerController!.isFullScreen.value,
                          isFileSource: videoDetailController.isFileSource,
                          mask: videoDetailController.danmakuMask.value,
                          size: Size(width, height),
                        ),
                      ),
                showEpisodes: showEpisodes,
                showViewPoints: showViewPoints,
              ),
      ),
    );
  }

  late ThemeData theme;
  ColorScheme get colorScheme => theme.colorScheme;
  late bool isPortrait;
  late double maxWidth;
  late double maxHeight;
  bool isWindowMode = false;
  late EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    Widget child;
    if (videoDetailController.plPlayerController.isPipMode) {
      child = plPlayer(width: maxWidth, height: maxHeight, isPipMode: true);
    } else if (!videoDetailController.horizontalScreen) {
      child = childWhenDisabled;
    } else if (maxWidth / maxHeight >= kScreenRatio) {
      child = childWhenDisabledLandscape;
    } else if (maxWidth / Style.aspectRatio16x9 < 0.4 * maxHeight) {
      child = childWhenDisabled;
    } else {
      child = childWhenDisabledAlmostSquare;
    }
    if (videoDetailController.plPlayerController.keyboardControl) {
      child = PlayerFocus(
        plPlayerController: videoDetailController.plPlayerController,
        introController: introController,
        onSendDanmaku: videoDetailController.showShootDanmakuSheet,
        canPlay: () {
          if (videoDetailController.autoPlay) {
            return true;
          }
          handlePlay();
          return false;
        },
        onSkipSegment: videoDetailController.onSkipSegment,
        child: child,
      );
    }
    child = videoDetailController.plPlayerController.darkVideoPage
        ? Theme(data: theme, child: child)
        : child;
    if (!PiliPlaybackDiagnostics.enabled) return child;
    return PiliGlassPlaybackPerformanceMonitor(
      label: heroTag,
      child: child,
    );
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

    return PiliGlassPlaybackBar(
      currentChild: currentBar,
      child: barContent(liquid: true),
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

  Widget videoPlayer({required double width, required double height}) {
    final isFullScreen = this.isFullScreen;
    final seamlessTag = seamlessTransitionTag;
    final seamlessReturning = SeamlessVideoTransitionCoordinator.instance
        .isReturning(seamlessTag);
    if (seamlessTag != null && !_seamlessDeferredContentReady) {
      return Stack(
        children: [
          const Positioned.fill(child: ColoredBox(color: Colors.black)),
          Positioned.fill(
            child: SeamlessVideoTransitionDestination(
              tag: seamlessTag,
              child: SeamlessVideoTransitionSnapshot(
                tag: seamlessTag,
                opacity: _seamlessSnapshotOpacity,
              ),
            ),
          ),
        ],
      );
    }
    final child = Stack(
      clipBehavior: Clip.none,
      children: [
        const Positioned.fill(
          child: ColoredBox(
            color: Colors.black,
            isAntiAlias: false,
          ),
        ),

        if (seamlessTag == null)
          plPlayer(width: width, height: height)
        else if (_mountSeamlessPlayer)
          if (seamlessReturning == null)
            plPlayer(width: width, height: height)
          else
            Positioned.fill(
              child: ValueListenableBuilder<bool>(
                valueListenable: seamlessReturning,
                child: plPlayer(width: width, height: height),
                builder: (context, isReturning, player) => Stack(
                  fit: StackFit.expand,
                  children: [
                    if (isReturning)
                      SeamlessVideoTransitionSnapshot(tag: seamlessTag),
                    Offstage(offstage: isReturning, child: player!),
                  ],
                ),
              ),
            ),

        if (seamlessTag != null)
          Positioned.fill(
            child: SeamlessVideoTransitionDestination(
              tag: seamlessTag,
              child: SeamlessVideoTransitionSnapshot(
                tag: seamlessTag,
                opacity: _seamlessSnapshotOpacity,
              ),
            ),
          ),

        Obx(() {
          if (!videoDetailController.autoPlay) {
            return Positioned.fill(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  GestureDetector(
                    onTap: handlePlay,
                    behavior: .opaque,
                    child: Obx(
                      () => NetworkImgLayer(
                        type: .emote,
                        quality: 60,
                        src: videoDetailController.cover.value,
                        width: width,
                        height: height,
                        cacheWidth: true,
                        getPlaceHolder: () => Center(
                          child: Image.asset(Assets.loading),
                        ),
                      ),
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
            );
          }
          return const SizedBox.shrink();
        }),
        manualPlayerWidget(height),

        if (videoDetailController.plPlayerController.enableBlock ||
            videoDetailController.continuePlayingPart)
          Positioned(
            left: 16,
            bottom: isFullScreen ? max(75, maxHeight * 0.25) : 75,
            width: MediaQuery.textScalerOf(context).scale(120),
            child: AnimatedList(
              padding: EdgeInsets.zero,
              key: videoDetailController.listKey,
              reverse: true,
              shrinkWrap: true,
              initialItemCount: videoDetailController.listData.length,
              itemBuilder: (context, index, animation) {
                return videoDetailController.buildItem(
                  videoDetailController.listData[index],
                  animation,
                );
              },
            ),
          ),

        // for debug
        // Positioned(
        //   right: 16,
        //   bottom: 75,
        //   child: FilledButton.tonal(
        //     onPressed: () {
        //       videoDetailController.onAddItem(
        //         SegmentModel(
        //           UUID: '',
        //           segmentType:
        //               SegmentType.values[Utils.random.nextInt(
        //                 SegmentType.values.length,
        //               )],
        //           segment: Pair(first: 0, second: 0),
        //           skipType: SkipType.alwaysSkip,
        //         ),
        //       );
        //     },
        //     child: const Text('skip'),
        //   ),
        // ),
        // Positioned(
        //   right: 16,
        //   bottom: 120,
        //   child: FilledButton.tonal(
        //     onPressed: () {
        //       videoDetailController.onAddItem(2);
        //     },
        //     child: const Text('index'),
        //   ),
        // ),
        Obx(
          () {
            if (videoDetailController.showSteinEdgeInfo.value) {
              try {
                return Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: 16,
                      right: 16,
                      bottom: plPlayerController?.showControls.value == true
                          ? 75
                          : 16,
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
                          .map((item) {
                            return FilledButton.tonal(
                              style: FilledButton.styleFrom(
                                shape: const RoundedRectangleBorder(
                                  borderRadius: .all(.circular(6)),
                                ),
                                backgroundColor: theme
                                    .colorScheme
                                    .secondaryContainer
                                    .withValues(alpha: 0.8),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 15,
                                  vertical: 10,
                                ),
                                visualDensity: VisualDensity.compact,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () {
                                ugcIntroController.onChangeEpisode(
                                  item,
                                  isStein: true,
                                );
                                videoDetailController.getSteinEdgeInfo(item.id);
                              },
                              child: Text(item.option!),
                            );
                          })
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
          },
        ),
      ],
    );
    return _landscapeFullscreenPlayerHost(child);
  }

  Widget localIntroPanel({
    bool needCtr = true,
    double topInset = 0,
  }) {
    return CustomScrollView(
      controller: needCtr
          ? videoDetailController.effectiveIntroScrollCtr
          : null,
      physics: !needCtr ? platformAlwaysClampingPhysics : null,
      key: const PageStorageKey(CommonIntroController),
      slivers: [
        if (topInset > 0) SliverToBoxAdapter(child: SizedBox(height: topInset)),
        SliverPadding(
          padding: EdgeInsets.only(top: 7, bottom: padding.bottom + 100),
          sliver: LocalIntroPanel(
            key: videoRelatedKey,
            heroTag: heroTag,
          ),
        ),
      ],
    );
  }

  Widget videoIntro({
    double? width,
    double? height,
    bool? isHorizontal,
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
            isHorizontal: isHorizontal ?? width! / height! >= kScreenRatio,
          ),
          if (needRelated && videoDetailController.showRelatedVideo) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(
                  top: Style.safeSpace,
                ),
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
            maxWidth: width ?? maxWidth,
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
    if (seamlessTransitionTag != null && !_seamlessDeferredContentReady) {
      return const SizedBox.expand();
    }
    if (videoDetailController.isUgc) return ugcSeasonPanel;
    if (videoDetailController.videoType == .pgc) return pgcSeasonPanel;
    throw UnimplementedError();
  }

  Widget get pgcSeasonPanel {
    Widget child = Obx(
      () => EpisodePanel(
        heroTag: heroTag,
        enableSlide: false,
        ugcIntroController: null,
        type: .pgc,
        cover: null,
        list: [pgcIntroController.pgcItem.episodes!],
        bvid: videoDetailController.bvid,
        aid: videoDetailController.aid,
        cid: videoDetailController.cid.value,
        onChangeEpisode: pgcIntroController.onChangeEpisode,
        showTitle: false,
        isSupportReverse: false,
      ),
    );
    if (pgcIntroController.pgcItem.hasSeasons) {
      child = Column(
        children: [
          Padding(
            padding: const .only(left: 12, top: 8, right: 12),
            child: Builder(
              builder: (context) {
                return pgc.SeasonPanel(
                  seasons: pgcIntroController.pgcItem.seasons!,
                  pgcController: pgcIntroController,
                  onSeasonChanged: () {
                    if (context.mounted) (context as Element).markNeedsBuild();
                  },
                );
              },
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
    return KeepAliveWrapper(
      child: Column(
        children: [
          if (videoDetail.hasParts)
            if (videoDetail.ugcSeason != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: PagesPanel(
                  heroTag: heroTag,
                  ugcIntroController: ugcIntroController,
                  bvid: ugcIntroController.bvid,
                  showEpisodes: showEpisodes,
                ),
              )
            else
              Expanded(
                child: Obx(
                  () => EpisodePanel(
                    heroTag: heroTag,
                    enableSlide: false,
                    ugcIntroController: ugcIntroController,
                    type: .part,
                    list: [videoDetail.pages!],
                    cover: videoDetailController.cover.value,
                    bvid: videoDetailController.bvid,
                    aid: videoDetailController.aid,
                    cid: videoDetailController.cid.value,
                    isReversed: videoDetail.isPageReversed,
                    onChangeEpisode: ugcIntroController.onChangeEpisode,
                    showTitle: false,
                    isSupportReverse: true,
                    onReverse: () => onReversePlay(isSeason: false),
                  ),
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
              child: Obx(
                () => ugc.SeasonPanel(
                  key: ValueKey(introController.videoDetail.value),
                  heroTag: heroTag,
                  canTap: false,
                  showEpisodes: showEpisodes,
                  ugcIntroController: ugcIntroController,
                ),
              ),
            ),
            Expanded(
              child: Obx(
                () => EpisodePanel(
                  heroTag: heroTag,
                  enableSlide: false,
                  ugcIntroController: ugcIntroController,
                  type: .season,
                  initialTabIndex: videoDetailController.seasonIndex.value,
                  cover: videoDetailController.cover.value,
                  seasonId: videoDetail.ugcSeason!.id,
                  list: videoDetail.ugcSeason!.sections!,
                  bvid: videoDetailController.bvid,
                  aid: videoDetailController.aid,
                  cid: videoDetailController.seasonCid ?? 0,
                  isReversed: ugcIntroController
                      .videoDetail
                      .value
                      .ugcSeason!
                      .sections![videoDetailController.seasonIndex.value]
                      .isReversed,
                  onChangeEpisode: ugcIntroController.onChangeEpisode,
                  showTitle: false,
                  isSupportReverse: true,
                  onReverse: () => onReversePlay(isSeason: true),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget videoReplyPanel({bool isNested = false, double topInset = 0}) {
    if (seamlessTransitionTag != null && !_seamlessDeferredContentReady) {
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

  void showEpisodes([
    int? index,
    UgcSeason? season,
    List<ugc.BaseEpisodeItem>? episodes,
    String? bvid,
    int? aid,
    int? cid,
  ]) {
    assert((cid == null) == (bvid == null));
    final isFullScreen = this.isFullScreen;
    if (cid == null) {
      videoDetailController.showMediaListPanel(context);
      return;
    }
    Widget listSheetContent({bool enableSlide = true}) => EpisodePanel(
      heroTag: heroTag,
      ugcIntroController: videoDetailController.isUgc
          ? ugcIntroController
          : null,
      type: season != null
          ? EpisodeType.season
          : episodes is List<Part>
          ? EpisodeType.part
          : EpisodeType.pgc,
      cover: videoDetailController.cover.value,
      enableSlide: enableSlide,
      initialTabIndex: index ?? 0,
      bvid: bvid!,
      aid: aid,
      cid: cid,
      seasonId: season?.id,
      list: season != null ? season.sections! : [episodes],
      isReversed: !videoDetailController.isUgc
          ? null
          : season != null
          ? ugcIntroController
                .videoDetail
                .value
                .ugcSeason!
                .sections![videoDetailController.seasonIndex.value]
                .isReversed
          : ugcIntroController.videoDetail.value.isPageReversed,
      isSupportReverse: videoDetailController.isUgc,
      onChangeEpisode: videoDetailController.isUgc
          ? ugcIntroController.onChangeEpisode
          : pgcIntroController.onChangeEpisode,
      onClose: Get.back,
      onReverse: () {
        Get.back();
        onReversePlay(isSeason: season != null);
      },
    );
    if (isFullScreen || videoDetailController.showVideoSheet) {
      final child = listSheetContent(enableSlide: false);
      PageUtils.showVideoBottomSheet(
        context,
        child: videoDetailController.plPlayerController.darkVideoPage
            ? Theme(data: theme, child: child)
            : child,
      );
    } else {
      videoDetailController.childKey.currentState?.showBottomSheet(
        constraints: const BoxConstraints(),
        (context) => listSheetContent(),
      );
    }
  }

  void onReversePlay({required bool isSeason}) {
    if (isSeason && videoDetailController.isPlayAll) {
      SmartDialog.showToast('当前为播放全部，合集不支持倒序');
      return;
    }

    final videoDetail = ugcIntroController.videoDetail.value;
    if (isSeason) {
      // reverse season
      final item = videoDetail
          .ugcSeason!
          .sections![videoDetailController.seasonIndex.value];
      item
        ..isReversed = !item.isReversed
        ..episodes = item.episodes!.reversed.toList();

      if (!videoDetailController.plPlayerController.reverseFromFirst) {
        // keep current episode
        videoDetailController
          ..seasonIndex.refresh()
          ..cid.refresh();
      } else {
        // switch to first episode
        final episode = ugcIntroController
            .videoDetail
            .value
            .ugcSeason!
            .sections![videoDetailController.seasonIndex.value]
            .episodes!
            .first;
        if (episode.cid != videoDetailController.cid.value) {
          ugcIntroController.onChangeEpisode(episode);
          videoDetailController.seasonCid = episode.cid;
        } else {
          videoDetailController
            ..seasonIndex.refresh()
            ..cid.refresh();
        }
      }
    } else {
      // reverse part
      videoDetail
        ..isPageReversed = !videoDetail.isPageReversed
        ..pages = videoDetail.pages!.reversed.toList();
      if (!videoDetailController.plPlayerController.reverseFromFirst) {
        // keep current episode
        videoDetailController.cid.refresh();
      } else {
        // switch to first episode
        final episode = videoDetail.pages!.first;
        if (episode.cid != videoDetailController.cid.value) {
          ugcIntroController.onChangeEpisode(episode);
        } else {
          videoDetailController.cid.refresh();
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

  void onShowMemberPage(int? mid) {
    videoDetailController.childKey.currentState?.showBottomSheet(
      constraints: const BoxConstraints(),
      dragHeight: 100,
      (context) {
        return HorizontalMemberPage(
          mid: mid,
          videoDetailController: videoDetailController,
          ugcIntroController: ugcIntroController,
        );
      },
    );
  }
}
