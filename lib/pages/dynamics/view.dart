import 'package:PiliPlus/common/widgets/scroll_physics.dart' show tabBarView;
import 'package:PiliPlus/common/widgets/liquid_glass/pili_glass.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models/common/dynamic/up_panel_position.dart';
import 'package:PiliPlus/models/dynamics/up.dart';
import 'package:PiliPlus/pages/common/common_page.dart';
import 'package:PiliPlus/pages/dynamics/controller.dart';
import 'package:PiliPlus/pages/dynamics/widgets/up_panel.dart';
import 'package:PiliPlus/pages/dynamics_tab/view.dart';
import 'package:PiliPlus/pages/main/controller.dart';
import 'package:PiliPlus/utils/extension/get_ext.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart' hide DraggableScrollableSheet;

class DynamicsPage extends StatefulWidget {
  const DynamicsPage({super.key});

  @override
  State<DynamicsPage> createState() => _DynamicsPageState();
}

class _DynamicsPageState extends CommonPageState<DynamicsPage>
    with AutomaticKeepAliveClientMixin {
  static const _liquidHeaderHeight = 58.0;

  final _dynamicsController = Get.putOrFind(DynamicsController.new);
  UpPanelPosition get upPanelPosition => _dynamicsController.upPanelPosition;
  late final MainController _mainController = Get.find<MainController>();

  @override
  bool get wantKeepAlive => true;

  Widget upPanelPart(
    ColorScheme colorScheme, {
    required double liquidTopClearance,
    required double liquidBottomClearance,
  }) {
    final isTop = upPanelPosition == .top;
    final needBg = upPanelPosition.index > 2;
    final useVerticalScrollInsets =
        PiliGlass.enabled &&
        (upPanelPosition == .leftFixed || upPanelPosition == .rightFixed);
    final panel = Material(
      type: needBg ? .canvas : .transparency,
      color: needBg ? colorScheme.surface : null,
      child: SizedBox(
        width: isTop ? null : 64,
        height: isTop ? 76 : null,
        child: NotificationListener<ScrollEndNotification>(
          onNotification: (notification) {
            final metrics = notification.metrics;
            if (metrics.pixels >= metrics.maxScrollExtent - 300) {
              _dynamicsController.onLoadMore();
            }
            return false;
          },
          child: Obx(
            () => _buildUpPanel(
              _dynamicsController.loadingState.value,
              topInset: useVerticalScrollInsets ? liquidTopClearance : 0,
              bottomInset: useVerticalScrollInsets ? liquidBottomClearance : 0,
            ),
          ),
        ),
      ),
    );
    return panel;
  }

  Widget _buildUpPanel(
    LoadingState<FollowUpModel> upState, {
    double topInset = 0,
    double bottomInset = 0,
  }) {
    return switch (upState) {
      Loading() => const SizedBox.shrink(),
      Success(:final response) => UpPanel(
        upData: response,
        dynamicsController: _dynamicsController,
        topInset: topInset,
        bottomInset: bottomInset,
      ),
      Error() => Center(
        child: IconButton(
          icon: const Icon(Icons.refresh),
          onPressed: _dynamicsController.onReload,
        ),
      ),
    };
  }

  bool get checkPage =>
      _mainController.navigationBars[0] != .dynamics &&
      _mainController.selectedIndex.value == 0;

  @override
  bool onNotificationType1(UserScrollNotification notification) {
    if (checkPage) {
      return false;
    }
    return super.onNotificationType1(notification);
  }

  @override
  bool onNotificationType2(ScrollNotification notification) {
    if (checkPage) {
      return false;
    }
    return super.onNotificationType2(notification);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final colorScheme = ColorScheme.of(context);
    final useLiquidGlass = PiliGlass.enabled;
    final liquidSidebar = useLiquidGlass && !_mainController.useBottomNav;
    final statusBarInset = PiliGlass.mainStatusBarInset(context);
    final liquidHeaderClearance = liquidSidebar
        ? PiliGlassSidebarPageHeader.contentClearance
        : statusBarInset + _liquidHeaderHeight;

    Widget? drawer;
    Widget? endDrawer;

    Widget? leading;
    Widget? actions;

    Widget child = tabBarView(
      controller: _dynamicsController.tabController,
      children: _dynamicsController.tabs
          .map((e) => DynamicsTabPage(dynamicsType: e))
          .toList(),
    );

    final parentInsets = MainChromeInsets.of(context);
    switch (upPanelPosition) {
      case .top:
        final upBar = upPanelPart(
          colorScheme,
          liquidTopClearance: liquidHeaderClearance,
          liquidBottomClearance: parentInsets.bottom,
        );
        child = useLiquidGlass
            ? Stack(
                fit: StackFit.expand,
                children: [
                  child,
                  Positioned(
                    top: liquidHeaderClearance,
                    left: 10,
                    right: 10,
                    child: PiliGlassSurface(
                      radius: 22,
                      role: PiliGlassMaterialRole.panel,
                      child: upBar,
                    ),
                  ),
                ],
              )
            : Column(
                children: [
                  upBar,
                  Expanded(child: child),
                ],
              );
      case .leftFixed:
        child = Row(
          children: [
            upPanelPart(
              colorScheme,
              liquidTopClearance: liquidHeaderClearance,
              liquidBottomClearance: parentInsets.bottom,
            ),
            Expanded(child: child),
          ],
        );
      case .rightFixed:
        child = Row(
          children: [
            Expanded(child: child),
            upPanelPart(
              colorScheme,
              liquidTopClearance: liquidHeaderClearance,
              liquidBottomClearance: parentInsets.bottom,
            ),
          ],
        );
      case .leftDrawer:
        drawer = upPanelPart(
          colorScheme,
          liquidTopClearance: liquidHeaderClearance,
          liquidBottomClearance: parentInsets.bottom,
        );
        leading = const DrawerButton();
      case .rightDrawer:
        endDrawer = upPanelPart(
          colorScheme,
          liquidTopClearance: liquidHeaderClearance,
          liquidBottomClearance: parentInsets.bottom,
        );
        actions = const EndDrawerButton();
    }

    final body = onBuild(child);
    final tabLabels = _dynamicsController.tabs.map((e) => e.label).toList();
    final tabLabelStyle =
        TabBarTheme.of(context).labelStyle?.copyWith(fontSize: 13) ??
        const TextStyle(fontSize: 13);
    void onTabTap(int index) {
      if (!_dynamicsController.tabController.indexIsChanging) {
        _dynamicsController.animateToTop();
      }
    }

    final liquidTabBar = PiliGlassTabBar(
      controller: _dynamicsController.tabController,
      labels: tabLabels,
      selectedColor: colorScheme.primary,
      unselectedColor: colorScheme.onSurface,
      labelStyle: tabLabelStyle,
      height: liquidSidebar ? 48 : kTextTabBarHeight,
      padding: liquidSidebar ? 4 : 5,
      compact: liquidSidebar,
      onTap: onTabTap,
      current: TabBar(
        dividerHeight: 0,
        isScrollable: true,
        tabAlignment: .start,
        dividerColor: Colors.transparent,
        labelColor: colorScheme.primary,
        indicatorColor: colorScheme.primary,
        controller: _dynamicsController.tabController,
        unselectedLabelColor: colorScheme.onSurface,
        labelStyle: tabLabelStyle,
        tabs: tabLabels.map((label) => Tab(text: label)).toList(),
        onTap: onTabTap,
      ),
    );
    final PreferredSizeWidget header = liquidSidebar
        ? PiliGlassSidebarPageHeader(
            categories: liquidTabBar,
            leading: leading,
            actions: actions == null ? null : [actions],
          )
        : PreferredSize(
            preferredSize: Size.fromHeight(
              useLiquidGlass ? liquidHeaderClearance : 50,
            ),
            child: PiliGlassHeader(
              primary: statusBarInset > 0,
              margin: const EdgeInsets.fromLTRB(10, 5, 10, 3),
              child: Row(
                children: [
                  ?leading,
                  Expanded(child: liquidTabBar),
                  ?actions,
                ],
              ),
            ),
          );
    final liquidBodyInsets = EdgeInsets.fromLTRB(
      parentInsets.left,
      upPanelPosition == .top
          ? liquidHeaderClearance + 76 + 6
          : liquidHeaderClearance,
      parentInsets.right,
      parentInsets.bottom,
    );

    return MainChromeSafeArea(
      child: Scaffold(
        primary: false,
        resizeToAvoidBottomInset: false,
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: useLiquidGlass,
        appBar: header,
        drawer: drawer,
        endDrawer: endDrawer,
        body: useLiquidGlass
            ? MainChromeInsets(
                insets: liquidBodyInsets,
                child: body,
              )
            : body,
      ),
    );
  }
}
