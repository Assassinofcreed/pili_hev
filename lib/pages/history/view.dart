import 'package:PiliPlus/common/widgets/appbar/appbar.dart';
import 'package:PiliPlus/common/widgets/flutter/pop_scope.dart';
import 'package:PiliPlus/common/widgets/flutter/refresh_indicator.dart';
import 'package:PiliPlus/common/widgets/gesture/horizontal_drag_gesture_recognizer.dart';
import 'package:PiliPlus/common/widgets/keep_alive_wrapper.dart';
import 'package:PiliPlus/common/widgets/loading_widget/http_error.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/pili_glass.dart';
import 'package:PiliPlus/common/widgets/route_transition_coordinator.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/common/widgets/scroll_physics.dart'
    show tabBarScrollPhysics;
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models_new/history/list.dart';
import 'package:PiliPlus/models_new/history/tab.dart';
import 'package:PiliPlus/pages/history/base_controller.dart';
import 'package:PiliPlus/pages/history/controller.dart';
import 'package:PiliPlus/pages/history/widgets/item.dart';
import 'package:PiliPlus/pages/main/controller.dart';
import 'package:PiliPlus/pages/main/main_tab_action_controller.dart';
import 'package:PiliPlus/utils/extension/programmatic_refresh_ext.dart';
import 'package:PiliPlus/utils/extension/scroll_controller_ext.dart';
import 'package:PiliPlus/utils/grid.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({
    super.key,
    this.type,
    this.isMainTab = false,
    this.baseController,
    this.controllerScope,
  });

  final String? type;
  final bool isMainTab;
  final HistoryBaseController? baseController;
  final Object? controllerScope;

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage>
    with AutomaticKeepAliveClientMixin, GridMixin {
  late final HistoryController _historyController;
  late final HistoryBaseController _baseController;
  late final Object _controllerScope;
  late final String _controllerTag;
  late final MainTabActionController? _mainTabActionController;

  @override
  void initState() {
    super.initState();
    _baseController = widget.baseController ?? HistoryBaseController();
    _controllerScope = widget.controllerScope ?? Object();
    _controllerTag = HistoryController.tagFor(
      _controllerScope,
      widget.type,
    );
    _historyController = Get.put(
      HistoryController(
        widget.type,
        baseCtr: _baseController,
        scope: _controllerScope,
      ),
      tag: _controllerTag,
    );
    _mainTabActionController = widget.isMainTab
        ? Get.find<MainTabActionController>()
        : null;
    _mainTabActionController?.register(
      type: .history,
      owner: this,
      handler: _handleMainTabActions,
    );
  }

  Future<void> _handleMainTabActions(Set<MainTabAction> actions) async {
    if (actions.contains(MainTabAction.scrollToTop)) {
      currCtr().scrollController.animToTop();
    }
    if (actions.contains(MainTabAction.refresh)) {
      if (RouteTransitionCoordinator.instance.isTransitioning) {
        await RouteTransitionCoordinator.instance.waitForTransitionEnd();
        if (!mounted) return;
      }
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final controller = currCtr();
      if (!controller.isLoading) {
        await controller.showProgrammaticRefresh();
      }
    }
  }

  HistoryController currCtr([int? index]) {
    try {
      index ??= _historyController.tabController!.index;
      if (index != 0) {
        return Get.find<HistoryController>(
          tag: HistoryController.tagFor(
            _controllerScope,
            _historyController.tabs[index - 1].type,
          ),
        );
      }
    } catch (_) {}
    return _historyController;
  }

  @override
  void dispose() {
    _mainTabActionController?.unregister(type: .history, owner: this);
    Get.delete<HistoryController>(tag: _controllerTag);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final padding = MediaQuery.viewPaddingOf(context);
    final child = Builder(builder: _buildHistoryList);
    if (widget.type != null) {
      return child;
    }
    return Obx(
      () {
        final enableMultiSelect =
            _historyController.baseCtr.enableMultiSelect.value;
        final useLiquidGlass = PiliGlass.enabled;
        final liquidSidebar =
            useLiquidGlass &&
            widget.isMainTab &&
            !Get.find<MainController>().useBottomNav;
        final appBarPrimary = PiliGlass.primaryForMainTab(
          context,
          isMainTab: widget.isMainTab,
        );
        final tabs = _historyController.tabs;
        final tabBar = tabs.isEmpty
            ? null
            : _buildTabBar(
                enableMultiSelect,
                tabs,
                compact: liquidSidebar,
              );
        final pauseTip = _buildPauseTip(
          liquid: useLiquidGlass,
          sidebar: liquidSidebar,
        );
        final liquidBottomHeight = liquidSidebar
            ? 0.0
            : (tabBar == null ? 0.0 : kTextTabBarHeight) +
                  (pauseTip?.preferredSize.height ?? 0.0);
        final liquidBottom = liquidBottomHeight == 0
            ? null
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [?pauseTip, ?tabBar],
              );
        final topClearance = liquidSidebar
            ? PiliGlassSidebarPageHeader.contentClearance +
                  (pauseTip?.preferredSize.height ?? 0.0)
            : useLiquidGlass
            ? PiliGlass.appBarClearance(
                context,
                primary: appBarPrimary,
                bottomHeight: liquidBottomHeight,
              )
            : 0.0;
        final pages = tabs.isEmpty
            ? child
            : TabBarView(
                physics: enableMultiSelect
                    ? const NeverScrollableScrollPhysics()
                    : tabBarScrollPhysics,
                controller: _historyController.tabController,
                horizontalDragGestureRecognizer:
                    CustomHorizontalDragGestureRecognizer.new,
                children: [
                  KeepAliveWrapper(child: child),
                  ...tabs.map(
                    (item) => HistoryPage(
                      type: item.type,
                      baseController: _baseController,
                      controllerScope: _controllerScope,
                    ),
                  ),
                ],
              );
        final currentAppBar = MultiSelectAppBarWidget(
          visible: enableMultiSelect,
          ctr: currCtr(),
          child: _buildAppBar,
        );
        final PreferredSizeWidget appBar = liquidSidebar
            ? PreferredSize(
                preferredSize: Size.fromHeight(
                  PiliGlassSidebarPageHeader.panelHeight +
                      PiliGlassSidebarPageHeader.verticalMargin * 2 +
                      (pauseTip?.preferredSize.height ?? 0.0),
                ),
                child: MainChromeSafeArea(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PiliGlassSidebarPageHeader(
                        title: tabBar == null ? const Text('观看记录') : null,
                        categories: tabBar,
                        leading: enableMultiSelect
                            ? IconButton(
                                tooltip: '取消',
                                onPressed: currCtr().handleSelect,
                                icon: const Icon(Icons.close_outlined),
                              )
                            : null,
                        actions: enableMultiSelect
                            ? _buildSidebarSelectionActions()
                            : _buildAppBar.actions,
                      ),
                      ?pauseTip,
                    ],
                  ),
                ),
              )
            : PiliGlassSelectableAppBar(
                current: currentAppBar,
                selecting: enableMultiSelect,
                primary: appBarPrimary,
                titleSpacing: widget.isMainTab ? 24 : null,
                automaticallyImplyLeading: !widget.isMainTab,
                title: const Text('观看记录'),
                selectionTitle: Obx(
                  () => Text('已选: ${currCtr().checkedCount}'),
                ),
                onCancel: currCtr().handleSelect,
                onSelectAll: () => currCtr().handleSelect(checked: true),
                onRemove: () {
                  final ctr = currCtr();
                  if (ctr.checkedCount != 0) ctr.onRemove();
                },
                actions: _buildAppBar.actions,
                bottom: liquidBottom,
                bottomHeight: liquidBottomHeight,
              );
        return popScope(
          canPop: !enableMultiSelect,
          onPopInvokedWithResult: (didPop, result) {
            if (enableMultiSelect) {
              currCtr().handleSelect();
            }
          },
          child: SimpleScaffold(
            extendBodyBehindAppBar: useLiquidGlass,
            appBar: appBar,
            body: useLiquidGlass
                ? MainChromeInsets(
                    insets: MainChromeInsets.merge(
                      MainChromeInsets.of(context),
                      EdgeInsets.only(top: topClearance),
                    ),
                    child: MainChromeSafeArea(child: pages),
                  )
                : Padding(
                    padding: .only(left: padding.left, right: padding.right),
                    child: tabs.isEmpty
                        ? child
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ?pauseTip,
                              tabBar!,
                              Expanded(child: pages),
                            ],
                          ),
                  ),
          ),
        );
      },
    );
  }

  Widget _buildHistoryList(BuildContext context) => refreshIndicator(
    key: _historyController.programmaticRefreshKey,
    onRefresh: _historyController.onRefresh,
    child: CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      controller: _historyController.scrollController,
      slivers: [
        SliverPadding(
          padding: MainChromeInsets.resolveScrollPadding(
            context,
            current: EdgeInsets.only(
              top: 7,
              bottom: MediaQuery.viewPaddingOf(context).bottom + 100,
            ),
            liquidMinimum: const EdgeInsets.only(top: 7, bottom: 16),
          ),
          sliver: Obx(
            () => _buildBody(_historyController.loadingState.value),
          ),
        ),
      ],
    ),
  );

  Widget _buildTabBar(
    bool enableMultiSelect,
    List<HistoryTab> tabs, {
    bool compact = false,
  }) {
    final labels = ['全部', ...tabs.map((item) => item.name ?? '')];
    void onTap(int index) {
      if (!_historyController.tabController!.indexIsChanging) {
        currCtr().scrollController.animToTop();
      } else if (enableMultiSelect) {
        currCtr(
          _historyController.tabController!.previousIndex,
        ).handleSelect();
      }
    }

    return PiliGlassTabBar(
      controller: _historyController.tabController!,
      labels: labels,
      onTap: onTap,
      compact: compact,
      height: compact ? 48 : kTextTabBarHeight,
      padding: compact ? 4 : 5,
      current: TabBar(
        controller: _historyController.tabController,
        onTap: onTap,
        tabs: labels.map((label) => Tab(text: label)).toList(),
      ),
    );
  }

  List<Widget> _buildSidebarSelectionActions() => [
    Obx(
      () => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Text('已选 ${currCtr().checkedCount}'),
      ),
    ),
    TextButton(
      style: TextButton.styleFrom(visualDensity: .compact),
      onPressed: () => currCtr().handleSelect(checked: true),
      child: const Text('全选'),
    ),
    TextButton(
      style: TextButton.styleFrom(visualDensity: .compact),
      onPressed: () {
        final ctr = currCtr();
        if (ctr.checkedCount != 0) ctr.onRemove();
      },
      child: Text(
        '移除',
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
    ),
    const SizedBox(width: 6),
  ];

  AppBar get _buildAppBar => AppBar(
    primary: !widget.isMainTab,
    centerTitle: false,
    titleSpacing: widget.isMainTab ? 24 : null,
    automaticallyImplyLeading: !widget.isMainTab,
    title: const Text('观看记录'),
    actions: [
      IconButton(
        tooltip: '搜索',
        onPressed: () => Get.toNamed('/historySearch'),
        icon: const Icon(Icons.search_outlined),
      ),
      PopupMenuButton(
        itemBuilder: (_) => [
          PopupMenuItem(
            onTap: () => _historyController.baseCtr.onPauseHistory(context),
            child: Text(
              !_historyController.baseCtr.pauseStatus.value
                  ? '暂停观看记录'
                  : '恢复观看记录',
            ),
          ),
          PopupMenuItem(
            onTap: () => _historyController.baseCtr.onClearHistory(
              context,
              () {
                _historyController.loadingState.value = const Success(null);
                if (_historyController.tabController != null) {
                  for (final item in _historyController.tabs) {
                    try {
                      Get.find<HistoryController>(
                        tag: HistoryController.tagFor(
                          _controllerScope,
                          item.type,
                        ),
                      ).loadingState.value = const Success(
                        null,
                      );
                    } catch (_) {}
                  }
                }
              },
            ),
            child: const Text('清空观看记录'),
          ),
          PopupMenuItem(
            onTap: currCtr().onDelViewedHistory,
            child: const Text('删除已看记录'),
          ),
        ],
      ),
      const SizedBox(width: 6),
    ],
  );

  Widget _buildBody(LoadingState<List<HistoryItemModel>?> loadingState) {
    return switch (loadingState) {
      Loading() => gridSkeleton,
      Success(:final response) =>
        response != null && response.isNotEmpty
            ? SliverGrid.builder(
                gridDelegate: gridDelegate,
                itemBuilder: (context, index) {
                  if (index == response.length - 1) {
                    _historyController.onLoadMore();
                  }
                  final item = response[index];
                  return HistoryItem(
                    item: item,
                    ctr: _historyController,
                    onDelete: (kid, business) =>
                        _historyController.delHistory(item),
                  );
                },
                itemCount: response.length,
              )
            : HttpError(onReload: _historyController.onReload),
      Error(:final errMsg) => HttpError(
        errMsg: errMsg,
        onReload: _historyController.onReload,
      ),
    };
  }

  PreferredSizeWidget? _buildPauseTip({
    bool liquid = false,
    bool sidebar = false,
  }) {
    if (_historyController.baseCtr.pauseStatus.value) {
      final theme = Theme.of(context).colorScheme;
      Widget bar = Container(
        height: 38,
        color: theme.secondaryContainer.withValues(
          alpha: liquid ? 0.26 : 0.8,
        ),
        padding: const EdgeInsets.only(left: 16, right: 6),
        child: Row(
          children: [
            Expanded(
              child: Text.rich(
                strutStyle: const StrutStyle(height: 1, leading: 0),
                style: TextStyle(
                  height: 1,
                  color: theme.onSecondaryContainer,
                ),
                TextSpan(
                  children: [
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Icon(
                        Icons.info_outline,
                        size: 18,
                        color: theme.onSecondaryContainer,
                      ),
                    ),
                    const TextSpan(text: ' 历史记录功能已关闭'),
                  ],
                ),
              ),
            ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _historyController.baseCtr.onPauseHistory(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 6,
                  horizontal: 10,
                ),
                child: Text(
                  '点击开启',
                  strutStyle: const StrutStyle(height: 1, leading: 0),
                  style: TextStyle(height: 1, color: theme.primary),
                ),
              ),
            ),
          ],
        ),
      );
      if (liquid && sidebar) {
        bar = Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 4),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: bar,
          ),
        );
      }
      return PreferredSize(
        preferredSize: Size.fromHeight(liquid && sidebar ? 42 : 38),
        child: bar,
      );
    }

    return null;
  }

  @override
  bool get wantKeepAlive => widget.type != null;
}
