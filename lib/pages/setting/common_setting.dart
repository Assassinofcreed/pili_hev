import 'dart:async';

import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/pili_glass.dart';
import 'package:PiliPlus/models/common/setting_type.dart';
import 'package:PiliPlus/pages/setting/models/model.dart';
import 'package:material_ui/material_ui.dart';

int? resolveSettingsFocusIndex(
  List<SettingsModel> settings,
  int? requestedIndex,
  String? requestedTitle,
) {
  if (requestedIndex == null || requestedTitle == null) return null;

  if (requestedIndex >= 0 &&
      requestedIndex < settings.length &&
      settings[requestedIndex].effectiveTitle == requestedTitle) {
    return requestedIndex;
  }

  final fallbackIndex = settings.indexWhere(
    (item) => item.effectiveTitle == requestedTitle,
  );
  return fallbackIndex == -1 ? null : fallbackIndex;
}

Widget buildSettingsCategoryList({
  required SettingType settingType,
  required EdgeInsetsGeometry padding,
  required int itemCount,
  required IndexedWidgetBuilder itemBuilder,
  int? focusedIndex,
  int focusRequestId = 0,
}) {
  if (focusedIndex == null) {
    return ListView.builder(
      key: ValueKey(settingType),
      padding: padding,
      itemCount: itemCount,
      itemBuilder: itemBuilder,
    );
  }

  return SingleChildScrollView(
    key: ValueKey((settingType, focusRequestId)),
    padding: padding,
    child: Builder(
      builder: (context) => Column(
        children: [
          for (var index = 0; index < itemCount; index++)
            itemBuilder(context, index),
        ],
      ),
    ),
  );
}

class CommonSetting extends StatefulWidget {
  const CommonSetting({
    super.key,
    required this.settingType,
    this.showAppBar = true,
    this.focusIndex,
    this.focusTitle,
    this.focusRequestId = 0,
  }) : assert(
         (focusIndex == null) == (focusTitle == null),
         'focusIndex and focusTitle must be provided together',
       );

  final bool showAppBar;
  final SettingType settingType;
  final int? focusIndex;
  final String? focusTitle;
  final int focusRequestId;

  @override
  State<CommonSetting> createState() => _CommonSettingState();
}

class _CommonSettingState extends State<CommonSetting> {
  late List<SettingsModel> settings;
  GlobalKey _focusKey = GlobalKey();
  late EdgeInsets padding;
  Timer? _highlightTimer;
  int? _resolvedFocusIndex;
  bool _highlighted = false;

  void _initSettings() {
    settings = widget.settingType.settings;
  }

  int? _resolveFocusIndex() {
    return resolveSettingsFocusIndex(
      settings,
      widget.focusIndex,
      widget.focusTitle,
    );
  }

  void _prepareFocus() {
    _highlightTimer?.cancel();
    _focusKey = GlobalKey();
    _resolvedFocusIndex = _resolveFocusIndex();
    _highlighted = _resolvedFocusIndex != null;
    if (_resolvedFocusIndex == null) return;

    final settingType = widget.settingType;
    final requestId = widget.focusRequestId;
    final focusIndex = _resolvedFocusIndex;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted ||
          widget.settingType != settingType ||
          widget.focusRequestId != requestId ||
          _resolvedFocusIndex != focusIndex) {
        return;
      }
      final focusContext = _focusKey.currentContext;
      if (focusContext == null) return;

      final disableAnimations = MediaQuery.disableAnimationsOf(focusContext);
      await Scrollable.ensureVisible(
        focusContext,
        alignment: 0.5,
        duration: disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
      if (!mounted ||
          widget.settingType != settingType ||
          widget.focusRequestId != requestId ||
          _resolvedFocusIndex != focusIndex) {
        return;
      }
      _highlightTimer = Timer(const Duration(milliseconds: 1500), () {
        if (mounted &&
            widget.settingType == settingType &&
            widget.focusRequestId == requestId &&
            _resolvedFocusIndex == focusIndex) {
          setState(() => _highlighted = false);
        }
      });
    });
  }

  @override
  void initState() {
    super.initState();
    _initSettings();
    _prepareFocus();
  }

  @override
  void didUpdateWidget(CommonSetting oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.settingType != oldWidget.settingType) {
      _initSettings();
    }
    if (widget.settingType != oldWidget.settingType ||
        widget.focusIndex != oldWidget.focusIndex ||
        widget.focusTitle != oldWidget.focusTitle ||
        widget.focusRequestId != oldWidget.focusRequestId) {
      _prepareFocus();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    padding = MediaQuery.viewPaddingOf(context);
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    super.dispose();
  }

  Widget _buildSettingItem(BuildContext context, int index) {
    final item = settings[index].widget;
    if (index != _resolvedFocusIndex) return item;

    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return KeyedSubtree(
      key: _focusKey,
      child: AnimatedContainer(
        duration: disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        color: _highlighted
            ? Theme.of(
                context,
              ).colorScheme.primaryContainer.withValues(alpha: 0.45)
            : Colors.transparent,
        child: item,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showAppBar = widget.showAppBar;
    final overlayAppBar = showAppBar && PiliGlass.enabled;
    final topClearance = overlayAppBar
        ? PiliGlass.appBarClearance(context)
        : MainChromeInsets.of(context).top;
    final listPadding = EdgeInsets.only(
      top: topClearance,
      left: showAppBar ? padding.left : 0,
      right: showAppBar ? padding.right : 0,
      bottom: padding.bottom + 100,
    );
    final list = buildSettingsCategoryList(
      settingType: widget.settingType,
      padding: listPadding,
      itemCount: settings.length,
      focusedIndex: _resolvedFocusIndex,
      focusRequestId: widget.focusRequestId,
      itemBuilder: _buildSettingItem,
    );
    return SimpleScaffold(
      extendBodyBehindAppBar: overlayAppBar,
      appBar: showAppBar
          ? PiliGlassAppBar(title: Text(widget.settingType.title))
          : null,
      body: list,
    );
  }
}
