import 'package:PiliPlus/common/widgets/icon/custom_icons.dart';
import 'package:PiliPlus/models/common/enum_with_label.dart';
import 'package:PiliPlus/pages/dynamics/view.dart';
import 'package:PiliPlus/pages/fav/view.dart';
import 'package:PiliPlus/pages/history/view.dart';
import 'package:PiliPlus/pages/home/view.dart';
import 'package:PiliPlus/pages/later/view.dart';
import 'package:PiliPlus/pages/mine/view.dart';
import 'package:material_ui/material_ui.dart';

enum NavigationBarType implements EnumWithLabel {
  home(
    '首页',
    Icon(Icons.home_outlined),
    Icon(Icons.home),
    HomePage(),
  ),
  dynamics(
    '动态',
    Icon(CustomIcons.motion_photos_on_outlined),
    Icon(CustomIcons.motion_photos_on),
    DynamicsPage(),
  ),
  mine(
    '我的',
    Icon(Icons.person_outline),
    Icon(Icons.person),
    MinePage(),
  ),
  fav(
    '收藏',
    Icon(Icons.favorite_border, size: 24),
    Icon(Icons.favorite, size: 24),
    FavPage(isMainTab: true),
  ),
  toView(
    '稍后再看',
    Icon(Icons.watch_later_outlined, size: 24),
    Icon(Icons.watch_later, size: 24),
    LaterPage(isMainTab: true),
  ),
  history(
    '历史记录',
    Icon(Icons.history_outlined, size: 24),
    Icon(Icons.history, size: 24),
    HistoryPage(isMainTab: true),
  ),
  ;

  static const defaultValues = [home, dynamics, mine];

  @override
  final String label;
  final Icon icon;
  final Icon selectIcon;
  final Widget page;

  const NavigationBarType(this.label, this.icon, this.selectIcon, this.page);
}
