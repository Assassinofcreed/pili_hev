import 'package:PiliPlus/common/widgets/liquid_glass/pili_glass.dart';
import 'package:PiliPlus/common/widgets/route_transition_coordinator.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/common/widgets/scroll_physics.dart' show tabBarView;
import 'package:PiliPlus/common/widgets/view_safe_area.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models/common/fav_type.dart';
import 'package:PiliPlus/pages/fav/article/controller.dart';
import 'package:PiliPlus/pages/fav/article/view.dart';
import 'package:PiliPlus/pages/fav/cheese/controller.dart';
import 'package:PiliPlus/pages/fav/cheese/view.dart';
import 'package:PiliPlus/pages/fav/main_tab_controller.dart';
import 'package:PiliPlus/pages/fav/note/controller.dart';
import 'package:PiliPlus/pages/fav/note/view.dart';
import 'package:PiliPlus/pages/fav/pgc/controller.dart';
import 'package:PiliPlus/pages/fav/pgc/view.dart';
import 'package:PiliPlus/pages/fav/topic/controller.dart';
import 'package:PiliPlus/pages/fav/topic/view.dart';
import 'package:PiliPlus/pages/fav/video/controller.dart';
import 'package:PiliPlus/pages/fav/video/view.dart';
import 'package:PiliPlus/pages/fav_folder_sort/view.dart';
import 'package:PiliPlus/pages/main/controller.dart';
import 'package:PiliPlus/pages/main/main_tab_action_controller.dart';
import 'package:PiliPlus/utils/extension/scroll_controller_ext.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class FavPage extends StatefulWidget {
  const FavPage({super.key, this.isMainTab = false});

  final bool isMainTab;

  @override
  State<FavPage> createState() => _FavPageState();
}

class _FavPageState extends State<FavPage> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final FavController _favController = Get.put(FavController());
  late final RxBool _showVideoFavMenu;
  late final FavMainTabController? _mainTabController;
  late final MainTabActionController? _mainTabActionController;
  final Object _controllerScope = Object();

  void listener() {
    _showVideoFavMenu.value = _tabController.index == 0;
    _mainTabController?.selectTab(_tabController.index);
  }

  Future<void> _handleMainTabActions(Set<MainTabAction> actions) async {
    if (actions.contains(MainTabAction.scrollToTop)) {
      _mainTabController?.toTopCurrent();
    }
    if (actions.contains(MainTabAction.refresh)) {
      if (RouteTransitionCoordinator.instance.isTransitioning) {
        await RouteTransitionCoordinator.instance.waitForTransitionEnd();
        if (!mounted) return;
      }
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      _mainTabController?.refreshCurrent();
    }
  }

  @override
  void initState() {
    super.initState();
    int initialIndex = Get.arguments is int ? Get.arguments as int : 0;
    _showVideoFavMenu = (initialIndex == 0).obs;
    _mainTabController = widget.isMainTab
        ? Get.find<FavMainTabController>()
        : null;
    _mainTabActionController = widget.isMainTab
        ? Get.find<MainTabActionController>()
        : null;
    _mainTabController
      ?..selectScope(_controllerScope)
      ..selectTab(initialIndex);
    _tabController = TabController(
      length: FavTabType.values.length,
      vsync: this,
      initialIndex: initialIndex,
    );
    _tabController.addListener(listener);
    _mainTabActionController?.register(
      type: .fav,
      owner: this,
      handler: _handleMainTabActions,
    );
  }

  @override
  void dispose() {
    _mainTabActionController?.unregister(type: .fav, owner: this);
    _tabController
      ..removeListener(listener)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final useLiquidGlass = PiliGlass.enabled;
    final liquidSidebar =
        useLiquidGlass &&
        widget.isMainTab &&
        !Get.find<MainController>().useBottomNav;
    final appBarPrimary = PiliGlass.primaryForMainTab(
      context,
      isMainTab: widget.isMainTab,
    );
    final actions = _buildActions();
    final tabBar = _buildTabBar(compact: liquidSidebar);
    final currentAppBar = AppBar(
      primary: !widget.isMainTab,
      centerTitle: false,
      titleSpacing: widget.isMainTab ? 24 : null,
      title: const Text('我的收藏'),
      actions: actions,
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
    final pages = tabBarView(
      controller: _tabController,
      children: FavTabType.values.map(_buildPage).toList(),
    );

    return SimpleScaffold(
      extendBodyBehindAppBar: useLiquidGlass,
      appBar: liquidSidebar
          ? PreferredSize(
              preferredSize: const Size.fromHeight(
                PiliGlassSidebarPageHeader.panelHeight +
                    PiliGlassSidebarPageHeader.verticalMargin * 2,
              ),
              child: MainChromeSafeArea(
                child: PiliGlassSidebarPageHeader(
                  categories: tabBar,
                  actions: actions,
                ),
              ),
            )
          : PiliGlassAppBar(
              current: currentAppBar,
              primary: appBarPrimary,
              centerTitle: false,
              titleSpacing: widget.isMainTab ? 24 : null,
              title: const Text('我的收藏'),
              actions: actions,
              bottom: tabBar,
              bottomHeight: kTextTabBarHeight,
            ),
      body: useLiquidGlass
          ? MainChromeInsets(
              insets: MainChromeInsets.merge(
                MainChromeInsets.of(context),
                EdgeInsets.only(top: topClearance),
              ),
              child: MainChromeSafeArea(child: pages),
            )
          : ViewSafeArea.horizontal(
              child: Column(
                children: [
                  tabBar,
                  Expanded(child: pages),
                ],
              ),
            ),
    );
  }

  Widget _buildTabBar({bool compact = false}) {
    final labels = FavTabType.values.map((item) => item.title).toList();
    void onTap(int index) {
      try {
        if (!_tabController.indexIsChanging) {
          switch (FavTabType.values[index]) {
            case FavTabType.video:
              _favController.scrollController.animToTop();
            case FavTabType.article:
              Get.find<FavArticleController>().scrollController.animToTop();
            case FavTabType.topic:
              Get.find<FavTopicController>().scrollController.animToTop();
            case FavTabType.cheese:
              Get.find<FavCheeseController>().scrollController.animToTop();
            default:
          }
        } else {
          _cancelMultiSelect(FavTabType.values[_tabController.previousIndex]);
        }
      } catch (_) {}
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
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        tabs: labels.map((label) => Tab(text: label)).toList(),
        onTap: onTap,
      ),
    );
  }

  Widget _buildPage(FavTabType type) => switch (type) {
    FavTabType.video => const FavVideoPage(),
    FavTabType.bangumi => FavPgcPage(
      type: 1,
      controllerScope: _controllerScope,
    ),
    FavTabType.cinema => FavPgcPage(
      type: 2,
      controllerScope: _controllerScope,
    ),
    FavTabType.article => const FavArticlePage(),
    FavTabType.note => FavNotePage(controllerScope: _controllerScope),
    FavTabType.topic => const FavTopicPage(),
    FavTabType.cheese => const FavCheesePage(),
  };

  void _cancelMultiSelect(FavTabType type) {
    switch (type) {
      case FavTabType.bangumi:
      case FavTabType.cinema:
        final pgcType = type == FavTabType.bangumi ? 1 : 2;
        for (var followStatus = 1; followStatus <= 3; followStatus++) {
          try {
            Get.find<FavPgcController>(
              tag: FavPgcController.tagFor(
                _controllerScope,
                pgcType,
                followStatus,
              ),
            ).onDisable();
          } catch (_) {}
        }
      case FavTabType.note:
        for (final isPublish in const [false, true]) {
          try {
            Get.find<FavNoteController>(
              tag: FavNoteController.tagFor(
                _controllerScope,
                isPublish,
              ),
            ).onDisable();
          } catch (_) {}
        }
      default:
    }
  }

  List<Widget> _buildActions() => [
    Obx(
      () => _showVideoFavMenu.value
          ? IconButton(
              onPressed: () => Get.toNamed('/createFav')?.then(
                (data) {
                  if (data != null) {
                    final list = _favController.loadingState.value.dataOrNull;
                    if (list != null && list.isNotEmpty) {
                      list.insert(1, data);
                      _favController.loadingState.refresh();
                    } else {
                      _favController.loadingState.value = Success([data]);
                    }
                  }
                },
              ),
              icon: const Icon(Icons.add),
              tooltip: '新建收藏夹',
            )
          : const SizedBox.shrink(),
    ),
    Obx(
      () => _showVideoFavMenu.value
          ? IconButton(
              onPressed: () {
                if (_favController.loadingState.value.isSuccess) {
                  if (!_favController.isEnd) {
                    SmartDialog.showToast('加载全部收藏夹再排序');
                    return;
                  }
                  Get.to(FavFolderSortPage(favController: _favController));
                }
              },
              icon: const Icon(Icons.sort),
              tooltip: '收藏夹排序',
            )
          : const SizedBox.shrink(),
    ),
    Obx(
      () => _showVideoFavMenu.value
          ? IconButton(
              onPressed: () {
                if (_favController.loadingState.value case Success(
                  :final response,
                )) {
                  try {
                    final item = response!.first;
                    Get.toNamed(
                      '/favSearch',
                      arguments: {
                        'type': 1,
                        'mediaId': item.id,
                        'title': item.title,
                        'count': item.mediaCount,
                        'isOwner': true,
                      },
                    );
                  } catch (_) {}
                }
              },
              icon: const Icon(Icons.search_outlined),
              tooltip: '搜索',
            )
          : const SizedBox.shrink(),
    ),
    const SizedBox(width: 6),
  ];
}
