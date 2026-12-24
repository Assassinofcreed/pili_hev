import 'package:PiliPlus/common/widgets/liquid_glass/pili_glass.dart';
import 'package:PiliPlus/pages/fav/pgc/child_view.dart';
import 'package:PiliPlus/pages/fav/pgc/controller.dart';
import 'package:PiliPlus/pages/fav/main_tab_controller.dart';
import 'package:PiliPlus/utils/extension/scroll_controller_ext.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class FavPgcPage extends StatefulWidget {
  const FavPgcPage({
    super.key,
    required this.type,
    required this.controllerScope,
  });

  final int type;
  final Object controllerScope;

  @override
  State<FavPgcPage> createState() => _FavPgcPageState();
}

class _FavPgcPageState extends State<FavPgcPage>
    with AutomaticKeepAliveClientMixin, SingleTickerProviderStateMixin {
  late final TabController _tabController;

  void _syncMainTab() {
    if (Get.isRegistered<FavMainTabController>()) {
      Get.find<FavMainTabController>().selectPgcTab(
        widget.type,
        _tabController.index,
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: 1,
    )..addListener(_syncMainTab);
    _syncMainTab();
  }

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _tabController
      ..removeListener(_syncMainTab)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final parentInsets = MainChromeInsets.of(context);
    final topInset = PiliGlass.enabled ? parentInsets.top : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: topInset),
          child: Row(
            children: [
              Expanded(
                child: TabBar(
                overlayColor: const WidgetStatePropertyAll(Colors.transparent),
                splashFactory: NoSplash.splashFactory,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                controller: _tabController,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                dividerHeight: 0,
                indicatorWeight: 0,
                indicatorPadding: const EdgeInsets.symmetric(
                  horizontal: 3,
                  vertical: 8,
                ),
                indicator: BoxDecoration(
                  color: theme.colorScheme.secondaryContainer,
                  borderRadius: const BorderRadius.all(Radius.circular(20)),
                ),
                indicatorSize: TabBarIndicatorSize.tab,
                labelStyle:
                    TabBarTheme.of(
                      context,
                    ).labelStyle?.copyWith(fontSize: 14) ??
                    const TextStyle(fontSize: 14),
                labelColor: theme.colorScheme.onSecondaryContainer,
                unselectedLabelColor: theme.colorScheme.outline,
                tabs: const [
                  Tab(text: '想看'),
                  Tab(text: '在看'),
                  Tab(text: '看过'),
                ],
                onTap: (index) {
                  try {
                    if (!_tabController.indexIsChanging) {
                      Get.find<FavPgcController>(
                        tag: FavPgcController.tagFor(
                          widget.controllerScope,
                          widget.type,
                          index + 1,
                        ),
                      ).scrollController.animToTop();
                    } else {
                      try {
                        Get.find<FavPgcController>(
                          tag: FavPgcController.tagFor(
                            widget.controllerScope,
                            widget.type,
                            _tabController.previousIndex + 1,
                          ),
                        ).onDisable();
                      } catch (_) {}
                    }
                  } catch (_) {}
                },
              ),
            ),
            // TextButton(
            //   style: TextButton.styleFrom(
            //     foregroundColor: theme.colorScheme.onSurfaceVariant,
            //     visualDensity:
            //         const VisualDensity(horizontal: -2, vertical: -2),
            //     tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            //   ),
            //   onPressed: () {},
            //   child: const Text('管理'),
            // ),
            // const SizedBox(width: 12),
          ],
          ),
        ),
        Expanded(
          child: MainChromeInsets(
            insets: parentInsets.copyWith(top: 0),
            child: TabBarView(
              controller: _tabController,
              physics: const NeverScrollableScrollPhysics(),
              children: List.generate(
                3,
                (index) => FavPgcChildPage(
                  type: widget.type,
                  followStatus: index + 1,
                  controllerScope: widget.controllerScope,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
