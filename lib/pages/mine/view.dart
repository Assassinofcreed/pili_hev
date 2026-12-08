import 'dart:async';

import 'package:PiliPlus/common/assets.dart';
import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/flutter/list_tile.dart';
import 'package:PiliPlus/common/widgets/flutter/refresh_indicator.dart';
import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/pili_glass.dart';
import 'package:PiliPlus/common/widgets/player_bar.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models/common/mine_card_type.dart';
import 'package:PiliPlus/models/common/mine_tab_type.dart';
import 'package:PiliPlus/models/common/nav_bar_config.dart';
import 'package:PiliPlus/pages/common/common_page.dart';
import 'package:PiliPlus/pages/home/view.dart';
import 'package:PiliPlus/pages/login/controller.dart';
import 'package:PiliPlus/pages/main/controller.dart';
import 'package:PiliPlus/pages/mine/controller.dart';
import 'package:PiliPlus/pages/mine/widgets/fav_item.dart';
import 'package:PiliPlus/pages/mine/widgets/history_item.dart';
import 'package:PiliPlus/pages/mine/widgets/later_item.dart';
import 'package:PiliPlus/pages/mine/widgets/sub_item.dart';
import 'package:PiliPlus/utils/bili_utils.dart';
import 'package:PiliPlus/utils/extension/get_ext.dart';
import 'package:PiliPlus/utils/extension/num_ext.dart';
import 'package:PiliPlus/utils/extension/theme_ext.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:flutter_svg/svg.dart';
import 'package:get/get.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:material_ui/material_ui.dart' hide ListTile;

class MinePage extends StatefulWidget {
  const MinePage({super.key, this.showBackBtn = false});

  final bool showBackBtn;

  @override
  State<MinePage> createState() => _MediaPageState();
}

class _MediaPageState extends CommonPageState<MinePage>
    with AutomaticKeepAliveClientMixin {
  final MineController controller = Get.putOrFind(MineController.new);
  late final MainController _mainController = Get.find<MainController>();
  late final List<MineCardType> _mineCards = _loadMineCards();

  static List<MineCardType> _loadMineCards() {
    final List? cache = GStorage.setting.get(SettingBoxKey.mineCardSort);
    if (cache == null) {
      return MineCardType.defaultValues;
    }
    final cards = cache
        .whereType<int>()
        .where((i) => i >= 0 && i < MineCardType.values.length)
        .map((i) => MineCardType.values[i])
        .toList();
    return cards;
  }

  late ThemeData theme;

  @override
  bool get wantKeepAlive => true;

  bool get checkPage =>
      _mainController.navigationBars[0] != NavigationBarType.mine &&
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
  void didChangeDependencies() {
    super.didChangeDependencies();
    theme = Theme.of(context);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final secondary = theme.colorScheme.secondary;
    final useLiquidGlass = PiliGlass.enabled;
    final liquidSidebar =
        useLiquidGlass && !widget.showBackBtn && !_mainController.useBottomNav;
    final statusBarInset = PiliGlass.mainStatusBarInset(context);
    final liquidHeaderClearance = liquidSidebar
        ? PiliGlassSidebarPageHeader.contentClearance
        : statusBarInset + 62;
    Widget list = Material(
      type: .transparency,
      child: refreshIndicator(
        onRefresh: controller.onRefresh,
        child: onBuild(
          ListView(
            key: const PageStorageKey('mine-list'),
            padding: MainChromeInsets.resolveScrollPadding(
              context,
              current: const EdgeInsets.only(bottom: 100),
              liquidMinimum: EdgeInsets.only(
                top: liquidHeaderClearance,
                bottom: 16,
              ),
            ),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              _buildUserInfo(theme, secondary),
              _buildActions(secondary),
              ..._buildMineCards(),
            ],
          ),
        ),
      ),
    );

    if (useLiquidGlass) {
      final parentInsets = MainChromeInsets.of(context);
      list = MainChromeInsets(
        insets: MainChromeInsets.merge(
          parentInsets,
          EdgeInsets.only(top: liquidHeaderClearance),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            list,
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: liquidSidebar
                  ? PiliGlassSidebarPageHeader(
                      title: const Text('我的'),
                      actions: _buildHeaderActionButtons,
                    )
                  : PiliGlassHeader(
                      primary: statusBarInset > 0,
                      margin: const EdgeInsets.fromLTRB(10, 5, 10, 3),
                      child: SizedBox(
                        height: 50,
                        child: _buildHeaderActions,
                      ),
                    ),
            ),
          ],
        ),
      );
    } else {
      list = Column(
        children: [
          Padding(
            padding: const .symmetric(vertical: 10),
            child: _buildHeaderActions,
          ),
          Expanded(child: list),
        ],
      );
    }

    return MainChromeSafeArea(
      child: list,
    );
  }

  Widget _buildActions(Color primary) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisExtent: 80,
      ),
      itemCount: controller.actions.length,
      itemBuilder: (context, index) {
        final action = controller.actions[index];
        return InkWell(
          onTap: () => controller.onTapAction(action),
          borderRadius: Style.mdRadius,
          child: Column(
            spacing: 6,
            mainAxisAlignment: .center,
            children: [
              Icon(action.icon, size: action.iconSize, color: primary),
              Text(action.label, style: const TextStyle(fontSize: 13)),
            ],
          ),
        );
      },
    );
  }

  Iterable<Widget> _buildMineCards() sync* {
    final previews = controller.mineTabs;
    final customPreviews = GStorage.setting.containsKey(SettingBoxKey.mineTabs);
    if (customPreviews) {
      for (final tab in previews) {
        yield Obx(switch (tab) {
          .favorite => _buildFav,
          .history => _buildHistory,
          .later => _buildLater,
          .sub => _buildSub,
        });
      }
    }

    for (final card in _mineCards) {
      switch (card) {
        case .history
            when !customPreviews || !previews.contains(MineTabType.history):
          yield _buildNavCard(
            theme: theme,
            title: '观看记录',
            icon: Icons.history,
            route: '/history',
          );
        case .toView
            when !customPreviews || !previews.contains(MineTabType.later):
          yield _buildNavCard(
            theme: theme,
            title: '稍后再看',
            icon: Icons.watch_later_outlined,
            route: '/later',
          );
        case .fav
            when !customPreviews && previews.contains(MineTabType.favorite):
          yield Obx(_buildFav);
        default:
          break;
      }
    }
  }

  Widget _buildNavCard({
    required ThemeData theme,
    required String title,
    required IconData icon,
    required String route,
  }) {
    return Column(
      children: [
        Divider(height: 20, color: theme.dividerColor.withValues(alpha: 0.1)),
        ListTile(
          onTap: () => Get.toNamed(route),
          dense: true,
          leading: Icon(icon),
          title: Text(title),
          trailing: const Icon(Icons.arrow_forward_ios, size: 18),
        ),
      ],
    );
  }

  Widget get _buildHeaderActions {
    return PlayerBar(
      left: widget.showBackBtn
          ? const Padding(
              padding: EdgeInsets.only(left: 8),
              child: BackButton(),
            )
          : const SizedBox.shrink(),
      right: Row(
        spacing: 5,
        mainAxisSize: .min,
        children: _buildHeaderActionButtons,
      ),
    );
  }

  List<Widget> get _buildHeaderActionButtons {
    const iconSize = 22.0;
    const padding = EdgeInsets.all(8);
    const style = ButtonStyle(tapTargetSize: .shrinkWrap);
    return [
      if (!_mainController.hasHome) ...[
        IconButton(
          iconSize: iconSize,
          padding: padding,
          style: style,
          tooltip: '搜索',
          onPressed: () => Get.toNamed('/search'),
          icon: const Icon(Icons.search),
        ),
        msgBadge(_mainController),
      ],
      if (GStorage.reply != null)
        IconButton(
          iconSize: iconSize,
          padding: padding,
          style: style,
          tooltip: '评论记录',
          onPressed: () => Get.toNamed('/myReply'),
          icon: const Icon(Icons.message_outlined),
        ),
      Obx(
        () {
          final anonymity = MineController.anonymity.value;
          return IconButton(
            iconSize: iconSize,
            padding: padding,
            style: style,
            tooltip: "${anonymity ? '退出' : '进入'}无痕模式",
            onPressed: MineController.onChangeAnonymity,
            icon: anonymity
                ? const Icon(MdiIcons.incognito)
                : const Icon(MdiIcons.incognitoOff),
          );
        },
      ),
      IconButton(
        iconSize: iconSize,
        padding: padding,
        style: style,
        tooltip: '切换账号',
        onPressed: () => LoginPageController.switchAccountDialog(context),
        icon: const Icon(Icons.switch_account_outlined),
      ),
      Obx(
        () => IconButton(
          iconSize: iconSize,
          padding: padding,
          style: style,
          tooltip: '切换至${controller.nextThemeType.label}主题',
          onPressed: controller.onChangeTheme,
          icon: controller.themeType.value.icon,
        ),
      ),
      IconButton(
        iconSize: iconSize,
        padding: padding,
        style: style,
        tooltip: '设置',
        onPressed: () => Get.toNamed('/setting', preventDuplicates: false),
        icon: const Icon(Icons.settings_outlined),
      ),
      const SizedBox(width: 16),
    ];
  }

  Widget _buildUserInfo(ThemeData theme, Color secondary) {
    final style = TextStyle(
      fontSize: theme.textTheme.titleMedium!.fontSize,
      fontWeight: FontWeight.bold,
    );
    final labelStyle = theme.textTheme.labelMedium!.copyWith(
      color: theme.colorScheme.outline,
    );
    final coinLabelStyle = TextStyle(
      fontSize: theme.textTheme.labelMedium!.fontSize,
      color: theme.colorScheme.outline,
    );
    final coinValStyle = TextStyle(
      fontSize: theme.textTheme.labelMedium!.fontSize,
      fontWeight: FontWeight.bold,
      color: secondary,
    );
    return Obx(() {
      final userInfo = controller.userInfo.value;
      final levelInfo = userInfo.levelInfo;
      final hasLevel = levelInfo != null;
      final isVip = userInfo.vipStatus != null && userInfo.vipStatus! > 0;
      final userStat = controller.userStat.value;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            behavior: .opaque,
            onTap: controller.onLogin,
            onLongPress: () {
              Feedback.forLongPress(context);
              controller.onLogin(true);
            },
            onSecondaryTap: PlatformUtils.isMobile
                ? null
                : () => controller.onLogin(true),
            child: Row(
              mainAxisSize: .min,
              children: [
                const SizedBox(width: 20),
                userInfo.face != null
                    ? Stack(
                        clipBehavior: .none,
                        children: [
                          NetworkImgLayer(
                            src: userInfo.face,
                            type: .avatar,
                            width: 55,
                            height: 55,
                          ),
                          if (isVip)
                            Positioned(
                              right: -1,
                              bottom: -2,
                              child: SvgPicture.asset(
                                Assets.vipIcon,
                                height: 19,
                                semanticsLabel: "大会员",
                              ),
                            ),
                        ],
                      )
                    : ClipOval(
                        child: Image.asset(
                          width: 55,
                          height: 55,
                          cacheHeight: 55.cacheSize(context),
                          Assets.avatarPlaceHolder,
                          semanticLabel: "默认头像",
                        ),
                      ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    mainAxisSize: .min,
                    mainAxisAlignment: .center,
                    crossAxisAlignment: .start,
                    children: [
                      Row(
                        spacing: 6,
                        children: [
                          Flexible(
                            child: Text(
                              userInfo.uname ?? '点击登录',
                              style: theme.textTheme.titleMedium!.copyWith(
                                height: 1,
                                color: isVip && userInfo.vipType == 2
                                    ? theme.colorScheme.vipColor
                                    : null,
                              ),
                              maxLines: 1,
                              overflow: .ellipsis,
                            ),
                          ),
                          BiliUtils.levelPicture(
                            levelInfo?.currentLevel ?? 0,
                            isSeniorMember: userInfo.isSeniorMember == 1,
                            height: 10,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '硬币 ',
                              style: coinLabelStyle,
                            ),
                            TextSpan(
                              text: userInfo.money?.toString() ?? '-',
                              style: coinValStyle,
                            ),
                            TextSpan(
                              text: "      经验 ",
                              style: coinLabelStyle,
                            ),
                            TextSpan(
                              text: levelInfo?.currentExp?.toString() ?? '-',
                              style: coinValStyle,
                            ),
                            TextSpan(
                              text: "/${levelInfo?.nextExp ?? '-'}",
                              style: coinLabelStyle,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 225),
                        child: LinearProgressIndicator(
                          minHeight: 2.25,
                          value: hasLevel
                              ? levelInfo.currentExp! / levelInfo.nextExp!
                              : 0,
                          backgroundColor: theme.colorScheme.outline.withValues(
                            alpha: 0.4,
                          ),
                          valueColor: AlwaysStoppedAnimation<Color>(secondary),
                          stopIndicatorColor: Colors.transparent,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 20),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: .spaceEvenly,
            children: [
              _btn(
                count: userStat.dynamicCount,
                countStyle: style,
                name: '动态',
                labelStyle: labelStyle,
                onTap: () => controller.push('memberDynamics'),
              ),
              _btn(
                count: userStat.following,
                countStyle: style,
                name: '关注',
                labelStyle: labelStyle,
                onTap: () => controller.push('follow'),
              ),
              _btn(
                count: userStat.follower,
                countStyle: style,
                name: '粉丝',
                labelStyle: labelStyle,
                onTap: () => controller.push('fan'),
              ),
            ],
          ),
        ],
      );
    });
  }

  Widget _btn({
    required int? count,
    required TextStyle countStyle,
    required String name,
    required TextStyle? labelStyle,
    required VoidCallback onTap,
  }) {
    return Flexible(
      child: InkWell(
        onTap: onTap,
        borderRadius: Style.mdRadius,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 80),
          child: AspectRatio(
            aspectRatio: 1,
            child: Column(
              spacing: 4,
              mainAxisSize: .min,
              mainAxisAlignment: .center,
              children: [
                Text(
                  count?.toString() ?? '-',
                  style: countStyle,
                ),
                Text(
                  name,
                  style: labelStyle,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _autoRefresh(MineRefreshMixin tabCtr) => Timer(
    const Duration(milliseconds: 150),
    () => tabCtr.onRefresh(isManual: false),
  );

  Widget _buildFav() {
    return _buildTab(
      .favorite,
      controller.favCtr!,
      itemBuilder: (element) => FavFolderItem(
        item: element,
        onPop: () => _autoRefresh(controller.favCtr!),
      ),
      onPushDetail: () => Get.toNamed(
        '/fav',
      )?.whenComplete(() => _autoRefresh(controller.favCtr!)),
    );
  }

  Widget _buildHistory() {
    return _buildTab(
      .history,
      controller.historyCtr!,
      itemBuilder: (element) => MineHistoryItem(
        item: element,
        onPop: () => _autoRefresh(controller.historyCtr!),
      ),
      onPushDetail: () => Get.toNamed(
        '/history',
      )?.whenComplete(() => _autoRefresh(controller.historyCtr!)),
    );
  }

  Widget _buildLater() {
    return _buildTab(
      .later,
      controller.laterCtr!,
      itemBuilder: (element) => MineLaterItem(
        item: element,
        onPop: () => _autoRefresh(controller.laterCtr!),
      ),
      onPushDetail: () => Get.toNamed(
        '/later',
      )?.whenComplete(() => _autoRefresh(controller.laterCtr!)),
    );
  }

  Widget _buildSub() {
    return _buildTab(
      .sub,
      controller.subCtr!,
      itemBuilder: (element) => MineSubItem(
        item: element,
        onPop: () => _autoRefresh(controller.subCtr!),
      ),
      onPushDetail: () => Get.toNamed(
        '/subscription',
      )?.whenComplete(() => _autoRefresh(controller.subCtr!)),
    );
  }

  Widget _buildTab<R, T>(
    MineTabType tab,
    MineRefreshMixin<R, T> tabCtr, {
    required Widget Function(T element) itemBuilder,
    required VoidCallback onPushDetail,
  }) {
    final Widget child;
    switch (tabCtr.loadingState.value) {
      case Loading():
        return const SizedBox.shrink();
      case Success(:final response):
        if (response == null || response.isEmpty) {
          return const SizedBox.shrink();
        }
        child = SizedBox(
          height: 180,
          child: ListView.separated(
            itemCount: response.length,
            controller: tabCtr.scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const .only(left: 20, top: 10, right: 20),
            itemBuilder: (context, index) {
              if (index == response.length - 1) {
                tabCtr.onLoadMore();
              }
              return SizedBox(width: 180, child: itemBuilder(response[index]));
            },
            scrollDirection: .horizontal,
            separatorBuilder: (_, _) => const SizedBox(width: 14),
          ),
        );
      case Error(:final errMsg):
        if (errMsg == null) return const SizedBox.shrink();
        child = SizedBox(
          height: 160,
          child: Center(child: Text(errMsg, textAlign: .center)),
        );
    }
    final secondary = theme.colorScheme.secondary;
    return Column(
      children: [
        Divider(
          height: 20,
          color: theme.colorScheme.outline.withValues(alpha: 0.1),
        ),
        ListTile(
          dense: true,
          onTap: onPushDetail,
          title: Padding(
            padding: const EdgeInsets.only(left: 10),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${tab.label}  ',
                    style: const TextStyle(fontSize: 16, fontWeight: .bold),
                  ),
                  if (tabCtr.count != null)
                    TextSpan(
                      text: '${tabCtr.count}  ',
                      style: TextStyle(color: secondary),
                    ),
                  WidgetSpan(
                    child: Icon(
                      Icons.arrow_forward_ios,
                      size: 18,
                      color: secondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          trailing: IconButton(
            tooltip: '刷新',
            onPressed: tabCtr.onRefresh,
            icon: const Icon(Icons.refresh, size: 20),
          ),
        ),
        child,
      ],
    );
  }
}
