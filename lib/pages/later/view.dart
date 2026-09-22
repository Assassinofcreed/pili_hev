import 'package:PiliPlus/common/widgets/appbar/appbar.dart';
import 'package:PiliPlus/common/widgets/flutter/pop_scope.dart';
import 'package:PiliPlus/common/widgets/gesture/horizontal_drag_gesture_recognizer.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/pili_glass.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/common/widgets/scroll_physics.dart'
    show tabBarScrollPhysics;
import 'package:PiliPlus/common/widgets/view_safe_area.dart';
import 'package:PiliPlus/models/common/later_view_type.dart';
import 'package:PiliPlus/models_new/later/list.dart';
import 'package:PiliPlus/pages/later/base_controller.dart';
import 'package:PiliPlus/pages/later/child_view.dart';
import 'package:PiliPlus/pages/later/controller.dart';
import 'package:PiliPlus/pages/main/controller.dart';
import 'package:PiliPlus/pages/main/main_tab_action_controller.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/extension/get_ext.dart';
import 'package:PiliPlus/utils/extension/scroll_controller_ext.dart';
import 'package:PiliPlus/utils/request_utils.dart';
import 'package:get/get.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';

class LaterPage extends StatefulWidget {
  const LaterPage({super.key, this.isMainTab = false});

  final bool isMainTab;

  @override
  State<LaterPage> createState() => _LaterPageState();
}

class _LaterPageState extends State<LaterPage>
    with SingleTickerProviderStateMixin {
  static int _nextControllerScope = 0;

  final LaterBaseController _baseCtr = LaterBaseController();
  late final String _controllerScope = 'later-page-${_nextControllerScope++}';
  late final TabController _tabController;
  late final MainTabActionController? _mainTabActionController;

  String _controllerTag(LaterViewType type) =>
      LaterController.tagFor(_controllerScope, type);

  LaterController currCtr([int? index]) {
    final type = LaterViewType.values[index ?? _tabController.index];
    return Get.putOrFind(
      () => LaterController(
        type,
        baseCtr: _baseCtr,
        scope: _controllerScope,
      ),
      tag: _controllerTag(type),
    );
  }

  final _sortKey = GlobalKey();
  void listener() {
    _baseCtr.currentIndex = _tabController.index;
    (_sortKey.currentContext as Element?)?.markNeedsBuild();
  }

  Future<void> _handleMainTabActions(Set<MainTabAction> actions) async {
    if (actions.contains(MainTabAction.scrollToTop)) {
      currCtr().scrollController.animToTop();
    }
    if (actions.contains(MainTabAction.refresh)) {
      await WidgetsBinding.instance.endOfFrame;
      final controller = currCtr();
      if (!controller.isLoading) {
        await controller.showRefresh();
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: LaterViewType.values.length,
      vsync: this,
    )..addListener(listener);
    _mainTabActionController = widget.isMainTab
        ? Get.find<MainTabActionController>()
        : null;
    _mainTabActionController?.register(
      type: .toView,
      owner: this,
      handler: _handleMainTabActions,
    );
  }

  @override
  void dispose() {
    _mainTabActionController?.unregister(type: .toView, owner: this);
    _tabController
      ..removeListener(listener)
      ..dispose();
    for (final type in LaterViewType.values) {
      final tag = _controllerTag(type);
      if (Get.isRegistered<LaterController>(tag: tag)) {
        Get.delete<LaterController>(tag: tag);
      }
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () {
        final enableMultiSelect = _baseCtr.enableMultiSelect.value;
        final useLiquidGlass = PiliGlass.enabled;
        final liquidSidebar =
            useLiquidGlass &&
            widget.isMainTab &&
            !Get.find<MainController>().useBottomNav;
        final appBarPrimary = PiliGlass.primaryForMainTab(
          context,
          isMainTab: widget.isMainTab,
        );
        final tabBar = _buildTabBar(
          enableMultiSelect,
          compact: liquidSidebar,
        );
        final topClearance = liquidSidebar
            ? PiliGlassSidebarPageHeader.contentClearance
            : useLiquidGlass
            ? PiliGlass.appBarClearance(
                context,
                primary: appBarPrimary,
                bottomHeight: kTextTabBarHeight,
              )
            : 0.0;
        final pages = TabBarView(
          physics: enableMultiSelect
              ? const NeverScrollableScrollPhysics()
              : tabBarScrollPhysics,
          controller: _tabController,
          horizontalDragGestureRecognizer:
              CustomHorizontalDragGestureRecognizer.new,
          children: LaterViewType.values
              .map(
                (item) => LaterViewChildPage(
                  laterViewType: item,
                  baseController: _baseCtr,
                  controllerScope: _controllerScope,
                ),
              )
              .toList(),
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
            appBar: _buildAppbar(
              enableMultiSelect,
              tabBar,
              appBarPrimary: appBarPrimary,
              liquidSidebar: liquidSidebar,
            ),
            body: useLiquidGlass
                ? MainChromeInsets(
                    insets: MainChromeInsets.merge(
                      MainChromeInsets.of(context),
                      EdgeInsets.only(top: topClearance),
                    ),
                    child: MainChromeSafeArea(child: pages),
                  )
                : ViewSafeArea(
                    child: Column(
                      children: [
                        tabBar,
                        Expanded(child: pages),
                      ],
                    ),
                  ),
          ),
        );
      },
    );
  }

  Widget _buildTabBar(bool enableMultiSelect, {bool compact = false}) {
    final labels = LaterViewType.values.map((item) {
      final count = _baseCtr.counts[item.index];
      return '${item.title}${count != -1 ? '($count)' : ''}';
    }).toList();
    void onTap(int index) {
      if (!_tabController.indexIsChanging) {
        currCtr().scrollController.animToTop();
      } else if (enableMultiSelect) {
        currCtr(_tabController.previousIndex).handleSelect();
      }
    }

    return PiliGlassTabBar(
      controller: _tabController,
      labels: labels,
      onTap: onTap,
      compact: compact,
      height: compact ? 48 : kTextTabBarHeight,
      padding: compact ? 4 : 5,
      current: TabBar(
        controller: _tabController,
        tabs: labels.map((label) => Tab(text: label)).toList(),
        onTap: onTap,
      ),
    );
  }

  PreferredSizeWidget _buildAppbar(
    bool enableMultiSelect,
    Widget tabBar, {
    required bool appBarPrimary,
    required bool liquidSidebar,
  }) {
    final theme = Theme.of(context);
    Color color = theme.colorScheme.secondary;
    final btnStyle = TextButton.styleFrom(visualDensity: .compact);
    final textStyle = TextStyle(color: theme.colorScheme.onSurfaceVariant);
    void copy() {
      final ctr = currCtr();
      RequestUtils.onCopyOrMove<LaterItemModel>(
        context: context,
        isCopy: true,
        ctr: ctr,
        mediaId: null,
        mid: ctr.mid,
      );
    }

    void move() {
      final ctr = currCtr();
      RequestUtils.onCopyOrMove<LaterItemModel>(
        context: context,
        isCopy: false,
        ctr: ctr,
        mediaId: null,
        mid: ctr.mid,
      );
    }

    final selectionActions = [
      TextButton(
        style: btnStyle,
        onPressed: copy,
        child: Text('复制', style: textStyle),
      ),
      TextButton(
        style: btnStyle,
        onPressed: move,
        child: Text('移动', style: textStyle),
      ),
    ];
    final normalActions = _buildNormalActions(color);
    if (liquidSidebar) {
      return PreferredSize(
        preferredSize: const Size.fromHeight(
          PiliGlassSidebarPageHeader.panelHeight +
              PiliGlassSidebarPageHeader.verticalMargin * 2,
        ),
        child: MainChromeSafeArea(
          child: PiliGlassSidebarPageHeader(
            categories: tabBar,
            leading: enableMultiSelect
                ? IconButton(
                    tooltip: '取消',
                    onPressed: currCtr().handleSelect,
                    icon: const Icon(Icons.close_outlined),
                  )
                : null,
            actions: enableMultiSelect
                ? [
                    Obx(
                      () => Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Text('已选 ${currCtr().checkedCount}'),
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: '批量操作',
                      icon: const Icon(Icons.more_vert),
                      onSelected: (value) {
                        switch (value) {
                          case 'all':
                            currCtr().handleSelect(checked: true);
                            return;
                          case 'copy':
                            copy();
                            return;
                          case 'move':
                            move();
                            return;
                          case 'remove':
                            final ctr = currCtr();
                            if (ctr.checkedCount != 0) ctr.onRemove();
                            return;
                        }
                      },
                      itemBuilder: (context) => const [
                        PopupMenuItem(value: 'all', child: Text('全选')),
                        PopupMenuItem(value: 'copy', child: Text('复制')),
                        PopupMenuItem(value: 'move', child: Text('移动')),
                        PopupMenuItem(value: 'remove', child: Text('移除')),
                      ],
                    ),
                  ]
                : normalActions,
          ),
        ),
      );
    }
    final normalAppBar = AppBar(
      primary: !widget.isMainTab,
      centerTitle: false,
      titleSpacing: widget.isMainTab ? 24 : null,
      automaticallyImplyLeading: !widget.isMainTab,
      title: const Text('稍后再看'),
      actions: normalActions,
    );
    final currentAppBar = MultiSelectAppBarWidget(
      visible: enableMultiSelect,
      ctr: currCtr(),
      actions: selectionActions,
      child: normalAppBar,
    );
    return PiliGlassSelectableAppBar(
      current: currentAppBar,
      selecting: enableMultiSelect,
      primary: appBarPrimary,
      titleSpacing: widget.isMainTab ? 24 : null,
      automaticallyImplyLeading: !widget.isMainTab,
      title: const Text('稍后再看'),
      selectionTitle: Obx(() => Text('已选: ${currCtr().checkedCount}')),
      onCancel: currCtr().handleSelect,
      onSelectAll: () => currCtr().handleSelect(checked: true),
      onRemove: () {
        final ctr = currCtr();
        if (ctr.checkedCount != 0) ctr.onRemove();
      },
      actions: normalActions,
      selectionActions: selectionActions,
      bottom: tabBar,
      bottomHeight: kTextTabBarHeight,
    );
  }

  List<Widget> _buildNormalActions(Color color) => [
    IconButton(
      tooltip: '搜索',
      onPressed: () {
        final mid = Accounts.main.mid;
        Get.toNamed(
          '/laterSearch',
          arguments: {
            'type': 0,
            'mediaId': mid,
            'mid': mid,
            'title': '稍后再看',
            'count': _baseCtr.counts[LaterViewType.all.index],
          },
        );
      },
      icon: const Icon(Icons.search),
    ),
    Builder(
      key: _sortKey,
      builder: (context) {
        final value = currCtr().asc.value;
        return PopupMenuButton(
          initialValue: value,
          tooltip: '排序',
          onSelected: (value) => currCtr()
            ..asc.value = value
            ..onReload(),
          borderRadius: const .all(.circular(20)),
          child: Padding(
            padding: const .symmetric(horizontal: 12, vertical: 6),
            child: Text.rich(
              style: TextStyle(fontSize: 14, height: 1, color: color),
              strutStyle: const StrutStyle(
                leading: 0,
                height: 1,
                fontSize: 14,
              ),
              TextSpan(
                children: [
                  TextSpan(text: value ? '最早添加' : '最近添加'),
                  WidgetSpan(
                    alignment: .middle,
                    child: Icon(
                      size: 14,
                      MdiIcons.unfoldMoreHorizontal,
                      color: color,
                    ),
                  ),
                ],
                style: TextStyle(color: color),
              ),
            ),
          ),
          itemBuilder: (_) => [
            const PopupMenuItem(
              value: false,
              child: Text('最近添加'),
            ),
            const PopupMenuItem(
              value: true,
              child: Text('最早添加'),
            ),
          ],
        );
      },
    ),
    PopupMenuButton(
      tooltip: '清空',
      borderRadius: const .all(.circular(20)),
      child: Padding(
        padding: const .symmetric(horizontal: 12, vertical: 6),
        child: Text.rich(
          style: TextStyle(fontSize: 14, height: 1, color: color),
          strutStyle: const StrutStyle(
            leading: 0,
            height: 1,
            fontSize: 14,
          ),
          TextSpan(
            children: [
              const TextSpan(text: '清空'),
              WidgetSpan(
                alignment: .middle,
                child: Icon(
                  size: 14,
                  MdiIcons.unfoldMoreHorizontal,
                  color: color,
                ),
              ),
            ],
            style: TextStyle(color: color),
          ),
        ),
      ),
      itemBuilder: (_) => [
        PopupMenuItem(
          onTap: () => currCtr().toViewClear(context, 1),
          child: const Text('清空失效'),
        ),
        PopupMenuItem(
          onTap: () => currCtr().toViewClear(context, 2),
          child: const Text('清空看完'),
        ),
        PopupMenuItem(
          onTap: () => currCtr().toViewClear(context),
          child: const Text('清空全部'),
        ),
      ],
    ),
    const SizedBox(width: 8),
  ];
}
