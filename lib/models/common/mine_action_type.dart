import 'package:PiliPlus/models/common/enum_with_label.dart';
import 'package:flutter/material.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';

enum MineActionType implements EnumWithLabel {
  download(
    '离线缓存',
    MdiIcons.folderDownloadOutline,
    23,
    '/download',
    false,
  ),
  history('观看记录', Icons.history, 23, '/history', true),
  subscription(
    '我的订阅',
    Icons.subscriptions_outlined,
    20,
    '/subscription',
    true,
  ),
  toView('稍后再看', Icons.watch_later_outlined, 21, '/later', true),
  fav('我的收藏', Icons.favorite_border, 22, '/fav', true),
  ;

  static const defaultValues = [download, history, subscription, toView];

  @override
  final String label;
  final IconData icon;
  final double iconSize;
  final String route;
  final bool loginRequired;

  const MineActionType(
    this.label,
    this.icon,
    this.iconSize,
    this.route,
    this.loginRequired,
  );
}
