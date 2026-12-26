import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/custom_height_widget.dart';
import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/pili_glass.dart';
import 'package:PiliPlus/common/widgets/route_transition_coordinator.dart';
import 'package:PiliPlus/common/widgets/scroll_physics.dart' show tabBarView;
import 'package:PiliPlus/pages/common/common_page.dart';
import 'package:PiliPlus/pages/home/controller.dart';
import 'package:PiliPlus/pages/main/controller.dart';
import 'package:PiliPlus/pages/mine/controller.dart';
import 'package:PiliPlus/utils/extension/get_ext.dart';
import 'package:PiliPlus/utils/feed_back.dart';
import 'package:get/get.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends CommonPageState<HomePage>
    with AutomaticKeepAliveClientMixin {
  late ColorScheme _colorScheme;
  final _homeController = Get.putOrFind(HomeController.new);
  final _mainController = Get.find<MainController>();

  @override
  bool get needsCorrection => _homeController.hideTopBar;

  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _colorScheme = ColorScheme.of(context);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final liquidSidebar = PiliGlass.enabled && !_mainController.useBottomNav;
    final liquidPortrait =
        PiliGlass.enabled &&
        _mainController.useBottomNav &&
        MediaQuery.isPortraitOf(context);
    Widget tabBar;
    if (_homeController.tabs.length > 1 || liquidSidebar) {
      final labels = _homeController.tabs.map((e) => e.label).toList();
      void onTap(int index) {
        feedBack();
        if (!_homeController.tabController.indexIsChanging) {
          _homeController.animateToTop();
        } else {
          RouteTransitionCoordinator.instance.trackAnimation(
            _homeController.tabController,
            _homeController.tabController.animation,
          );
        }
      }

      final tabs = SizedBox(
        height: liquidSidebar ? 48 : 42,
        width: double.infinity,
        child: PiliGlassTabBar(
          controller: _homeController.tabController,
          labels: labels,
          height: liquidSidebar ? 48 : 42,
          padding: liquidSidebar ? 4 : 5,
          compact: liquidSidebar,
          onTap: onTap,
          current: TabBar(
            controller: _homeController.tabController,
            tabs: labels.map((label) => Tab(text: label)).toList(),
            isScrollable: true,
            dividerColor: Colors.transparent,
            dividerHeight: 0,
            splashBorderRadius: Style.mdRadius,
            tabAlignment: TabAlignment.center,
            onTap: onTap,
          ),
        ),
      );
      tabBar = Padding(
        padding: EdgeInsets.fromLTRB(
          liquidPortrait ? 8 : 0,
          liquidPortrait || liquidSidebar ? 0 : 4,
          liquidPortrait ? 8 : 0,
          liquidPortrait ? 6 : 0,
        ),
        child: tabs,
      );
      if (!PiliGlass.enabled &&
          _homeController.hideTopBar &&
          _mainController.barHideType == .instant) {
        tabBar = Material(
          color: _colorScheme.surface,
          child: tabBar,
        );
      }
    } else {
      tabBar = const SizedBox(height: 6);
    }

    final pages = onBuild(
      tabBarView(
        controller: _homeController.tabController,
        children: _homeController.tabs.map((e) => e.page).toList(),
      ),
    );

    if (liquidSidebar) {
      final parentInsets = MainChromeInsets.of(context);
      return MainChromeInsets(
        insets: MainChromeInsets.merge(
          parentInsets,
          const EdgeInsets.only(
            top: PiliGlassSidebarPageHeader.contentClearance,
          ),
        ),
        child: MainChromeSafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              pages,
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: PiliGlassSidebarPageHeader(categories: tabBar),
              ),
            ],
          ),
        ),
      );
    }

    if (liquidPortrait) {
      final parentInsets = MainChromeInsets.of(context);
      final statusBarInset = PiliGlass.mainStatusBarInset(context);
      final topInset =
          statusBarInset +
          Style.topBarHeight +
          (_homeController.tabs.length > 1 ? 50 : 6) +
          8;
      return MainChromeSafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            MainChromeInsets(
              insets: MainChromeInsets.merge(
                parentInsets,
                EdgeInsets.only(top: topInset),
              ),
              child: pages,
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: PiliGlassHeader(
                primary: statusBarInset > 0,
                margin: const EdgeInsets.fromLTRB(10, 4, 10, 4),
                radius: 30,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _liquidAppBar(),
                    tabBar,
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return MainChromeSafeArea(
      child: Column(
        children: [
          if (!_mainController.useSideBar && MediaQuery.isPortraitOf(context))
            customAppBar(),
          tabBar,
          Expanded(child: pages),
        ],
      ),
    );
  }

  Widget _liquidAppBar() {
    const padding = EdgeInsets.fromLTRB(8, 4, 8, 0);
    final child = Row(
      children: [
        searchBar(useGlass: false),
        Obx(
          () => _mainController.accountService.isLogin.value
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(width: 4),
                    SizedBox.square(
                      dimension: 44,
                      child: Center(child: msgBadge(_mainController)),
                    ),
                  ],
                )
              : const SizedBox.shrink(),
        ),
        const SizedBox(width: 4),
        SizedBox.square(
          dimension: 44,
          child: Center(
            child: userAvatar(
              colorScheme: _colorScheme,
              mainController: _mainController,
              unifiedGlass: true,
            ),
          ),
        ),
      ],
    );
    if (_homeController.hideTopBar) {
      if (_mainController.barOffset case final barOffset?) {
        return Obx(
          () {
            final offset = barOffset.value;
            return CustomHeightWidget(
              offset: Offset(0, -offset),
              height: Style.topBarHeight - offset,
              child: Padding(padding: padding, child: child),
            );
          },
        );
      }
      if (_homeController.showTopBar case final showTopBar?) {
        return Obx(() {
          final visible = showTopBar.value;
          return AnimatedOpacity(
            opacity: visible ? 1 : 0,
            duration: const Duration(milliseconds: 200),
            child: AnimatedContainer(
              curve: Curves.easeInOutCubicEmphasized,
              duration: PiliGlass.motionDuration(context),
              height: visible ? Style.topBarHeight : 0,
              padding: padding,
              child: child,
            ),
          );
        });
      }
    }
    return SizedBox(
      height: Style.topBarHeight,
      child: Padding(padding: padding, child: child),
    );
  }

  Widget customAppBar() {
    const padding = EdgeInsets.fromLTRB(14, 6, 14, 0);
    final child = Row(
      children: [
        searchBar(),
        const SizedBox(width: 4),
        msgBadge(_mainController),
        const SizedBox(width: 8),
        userAvatar(colorScheme: _colorScheme, mainController: _mainController),
      ],
    );
    if (_homeController.hideTopBar) {
      if (_mainController.barOffset case final barOffset?) {
        return Obx(
          () {
            final offset = barOffset.value;
            return CustomHeightWidget(
              offset: Offset(0, -offset),
              height: Style.topBarHeight - offset,
              child: Padding(
                padding: padding,
                child: child,
              ),
            );
          },
        );
      }
      if (_homeController.showTopBar case final showTopBar?) {
        return Obx(() {
          final showSearchBar = showTopBar.value;
          return AnimatedOpacity(
            opacity: showSearchBar ? 1 : 0,
            duration: const Duration(milliseconds: 300),
            child: AnimatedContainer(
              curve: Curves.easeInOutCubicEmphasized,
              duration: const Duration(milliseconds: 500),
              height: showSearchBar ? Style.topBarHeight : 0,
              padding: padding,
              child: child,
            ),
          );
        });
      }
    }
    return Container(
      height: Style.topBarHeight,
      padding: padding,
      child: child,
    );
  }

  Widget searchBar({bool useGlass = true}) {
    const borderRadius = BorderRadius.all(Radius.circular(25));
    final currentChild = Material(
      borderRadius: borderRadius,
      color: _colorScheme.onSecondaryContainer.withValues(alpha: 0.05),
      child: _searchInk(borderRadius),
    );
    final glassChild = Material(
      type: MaterialType.transparency,
      child: _searchInk(borderRadius),
    );
    return Expanded(
      child: SizedBox(
        height: 44,
        child: useGlass
            ? PiliGlassSurface(
                radius: 22,
                currentChild: currentChild,
                child: glassChild,
              )
            : Material(
                color: _colorScheme.onSurface.withValues(alpha: 0.035),
                borderRadius: borderRadius,
                child: _searchInk(borderRadius),
              ),
      ),
    );
  }

  Widget _searchInk(BorderRadius borderRadius) {
    return InkWell(
      borderRadius: borderRadius,
      splashColor: _colorScheme.primaryContainer.withValues(alpha: 0.3),
      onTap: () => Get.toNamed(
        '/search',
        parameters: _homeController.enableSearchWord
            ? {'hintText': _homeController.defaultSearch.value}
            : null,
      ),
      child: Row(
        children: [
          const SizedBox(width: 14),
          Icon(
            Icons.search_outlined,
            color: _colorScheme.onSecondaryContainer,
            semanticLabel: '搜索',
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Obx(
              () => Text(
                _homeController.defaultSearch.value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: _colorScheme.outline),
              ),
            ),
          ),
          const SizedBox(width: 5),
        ],
      ),
    );
  }
}

Widget userAvatar({
  required ColorScheme colorScheme,
  required MainController mainController,
  bool unifiedGlass = false,
}) {
  return Semantics(
    label: "我的",
    child: Obx(
      () {
        if (mainController.accountService.isLogin.value) {
          final avatar = Stack(
            clipBehavior: .none,
            children: [
              NetworkImgLayer(
                type: .avatar,
                width: 34,
                height: 34,
                src: mainController.accountService.face.value,
              ),
              Positioned.fill(
                child: Material(
                  type: .transparency,
                  child: InkWell(
                    onTap: mainController.toMinePage,
                    splashColor: colorScheme.primaryContainer.withValues(
                      alpha: 0.3,
                    ),
                    customBorder: const CircleBorder(),
                  ),
                ),
              ),
              Positioned(
                right: -4,
                bottom: -4,
                child: Obx(
                  () => MineController.anonymity.value
                      ? IgnorePointer(
                          child: Container(
                            padding: const .all(2),
                            decoration: BoxDecoration(
                              shape: .circle,
                              color: colorScheme.secondaryContainer,
                            ),
                            child: Icon(
                              size: 14,
                              MdiIcons.incognito,
                              color: colorScheme.onSecondaryContainer,
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ],
          );
          if (!unifiedGlass) return avatar;
          return DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: colorScheme.primary.withValues(alpha: 0.38),
              ),
            ),
            child: Padding(padding: const EdgeInsets.all(1.5), child: avatar),
          );
        }
        return SizedBox(
          width: 38,
          height: 38,
          child: IconButton(
            tooltip: '点击登录',
            style: IconButton.styleFrom(
              padding: .zero,
              backgroundColor: unifiedGlass
                  ? colorScheme.primary.withValues(alpha: 0.10)
                  : colorScheme.onInverseSurface,
              side: unifiedGlass
                  ? BorderSide(
                      color: colorScheme.primary.withValues(alpha: 0.24),
                    )
                  : null,
            ),
            onPressed: mainController.toMinePage,
            icon: Icon(
              Icons.person_rounded,
              size: 22,
              color: colorScheme.primary,
            ),
          ),
        );
      },
    ),
  );
}

Widget msgBadge(MainController mainController) {
  return Obx(
    () {
      if (mainController.accountService.isLogin.value) {
        final count = mainController.msgUnReadCount.value;
        final isNumBadge = mainController.msgBadgeMode == .number;
        return IconButton(
          tooltip: '消息',
          onPressed: () {
            mainController
              ..clearUnreadMsg()
              ..lastCheckUnreadAt = DateTime.now().millisecondsSinceEpoch;
            Get.toNamed('/whisper');
          },
          icon: Badge(
            isLabelVisible:
                mainController.msgBadgeMode != .hidden && count != null,
            alignment: isNumBadge
                ? const Alignment(0.0, -0.85)
                : const Alignment(1.0, -0.85),
            label: isNumBadge && count != null ? Text(count) : null,
            child: const Icon(Icons.notifications_none),
          ),
        );
      }
      return const SizedBox.shrink();
    },
  );
}
