import 'dart:ui' as ui;

import 'package:PiliPlus/build_config.dart';
import 'package:PiliPlus/common/theme/pili_glass_theme.dart';
import 'package:PiliPlus/models/common/app_visual_style.dart';
import 'package:PiliPlus/utils/extension/get_ext.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:get/get.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:material_ui/material_ui.dart';

abstract final class PiliGlass {
  static const double navigationHeight = 68;
  static const double navigationGap = 10;
  static const double railGap = 8;
  static const double appBarVerticalMargin = 5;

  /// Keep grouped lenses on the package's in-shader blur path.
  ///
  /// The engine-blur path composes a Gaussian [ImageFilter] with the fragment
  /// shader. Some Android Vulkan drivers render that composed backdrop as an
  /// opaque black clip with displaced lens geometry. Solo lenses and the
  /// navigation bar use a different pipeline and are unaffected. Keeping this
  /// false preserves the single shared group pass while avoiding that driver
  /// path.
  static const bool groupEngineBlurEnabled = false;

  /// Test-only visual-style override. Production code leaves this null.
  static bool? debugEnabledOverride;

  static bool get enabled =>
      debugEnabledOverride ??
      (BuildConfig.liquidEdition && Pref.useLiquidGlass);

  static double navigationClearance(BuildContext context) =>
      navigationHeight +
      navigationGap +
      MediaQuery.viewPaddingOf(context).bottom;

  static double appBarClearance(
    BuildContext context, {
    double bottomHeight = 0,
    bool primary = true,
  }) =>
      (primary ? MediaQuery.viewPaddingOf(context).top : 0) +
      kToolbarHeight +
      bottomHeight +
      appBarVerticalMargin;

  static LiquidGlassStyle styleFor(
    BuildContext context, {
    double radius = 28,
  }) {
    final tokens = PiliGlassTheme.of(context);
    return LiquidGlassStyle(
      shape: LiquidGlassShape.continuousRoundedRectangle(
        cornerRadius: radius,
        borderWidth: tokens.borderWidth,
        lightColor: tokens.border,
        lightIntensity: 0.9,
        lightDirection: 80,
        borderType: const OpticalBorder(
          borderSaturation: 1.05,
          ambientIntensity: 0.9,
          borderSolidity: 0.12,
          lightSpread: 0.55,
        ),
      ),
      appearance: LiquidGlassAppearance(
        saturation: 1.04,
        blur: LiquidGlassBlur(
          sigmaX: tokens.blurSigma,
          sigmaY: tokens.blurSigma,
        ),
        color: tokens.strongTint,
      ),
      refraction: LiquidGlassRefraction(
        distortion: tokens.distortion,
        distortionWidth: tokens.distortionWidth,
        chromaticAberration: tokens.chromaticAberration,
      ),
    );
  }
}

class PiliGlassSurface extends StatelessWidget {
  const PiliGlassSurface({
    super.key,
    required this.child,
    this.currentChild,
    this.radius = 28,
  });

  final Widget child;
  final Widget? currentChild;
  final double radius;

  @override
  Widget build(BuildContext context) {
    if (!PiliGlass.enabled) return currentChild ?? child;
    return LiquidGlassLens(
      useImpellerBackdrop: true,
      style: PiliGlass.styleFor(context, radius: radius),
      child: child,
    );
  }
}

class PiliGlassGroup extends StatelessWidget {
  const PiliGlassGroup({
    super.key,
    required this.child,
    this.radius = 28,
  });

  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    if (!PiliGlass.enabled) return child;
    return LiquidGlassGroup(
      smoothness: null,
      useImpellerBackdrop: true,
      useEngineBlur: PiliGlass.groupEngineBlurEnabled,
      style: PiliGlass.styleFor(context, radius: radius),
      child: child,
    );
  }
}

class PiliGlassHeader extends StatelessWidget {
  const PiliGlassHeader({
    super.key,
    required this.child,
    this.currentChild,
    this.margin = const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    this.radius = 26,
  });

  final Widget child;
  final Widget? currentChild;
  final EdgeInsetsGeometry margin;
  final double radius;

  @override
  Widget build(BuildContext context) {
    if (!PiliGlass.enabled) return currentChild ?? child;
    return Padding(
      padding: margin,
      child: PiliGlassSurface(radius: radius, child: child),
    );
  }
}

class PiliGlassRail extends StatelessWidget {
  const PiliGlassRail({
    super.key,
    required this.child,
    this.margin = const EdgeInsets.all(PiliGlass.railGap),
    this.radius = 30,
  });

  final Widget child;
  final EdgeInsetsGeometry margin;
  final double radius;

  @override
  Widget build(BuildContext context) {
    if (!PiliGlass.enabled) return child;
    return Padding(
      padding: margin,
      child: PiliGlassSurface(radius: radius, child: child),
    );
  }
}

class PiliGlassNavigationItem {
  const PiliGlassNavigationItem({
    required this.label,
    required this.iconBuilder,
  });

  final String label;
  final Widget Function(bool selected) iconBuilder;
}

class PiliGlassBottomNavigation extends StatelessWidget {
  const PiliGlassBottomNavigation({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onChanged,
  });

  final List<PiliGlassNavigationItem> items;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = PiliGlassTheme.of(context);
    final colors = ColorScheme.of(context);
    final media = MediaQuery.of(context);
    final maxWidth = (media.size.width - media.viewPadding.horizontal - 24)
        .clamp(1.0, double.infinity);
    final minWidth = maxWidth < 220 ? maxWidth : 220.0;
    final width = (items.length * 74.0 + 16).clamp(minWidth, maxWidth);
    final reduceMotion = media.disableAnimations;
    final barStyle = PiliGlass.styleFor(
      context,
      radius: PiliGlass.navigationHeight / 2,
    );

    return LiquidGlassTabBar.withImpeller(
      items: items
          .map(
            (item) => LiquidGlassTabBarItem(
              label: item.label,
              iconBuilder: (context, glyph) => SizedBox.square(
                dimension: glyph.size,
                child: IconTheme(
                  data: IconThemeData(color: glyph.color, size: glyph.size),
                  child: Center(child: item.iconBuilder(glyph.selected)),
                ),
              ),
            ),
          )
          .toList(),
      selectedIndex: selectedIndex,
      onChanged: onChanged,
      width: width,
      height: PiliGlass.navigationHeight,
      margin: const EdgeInsets.only(bottom: PiliGlass.navigationGap),
      itemPadding: 5,
      style: barStyle,
      itemStyle: LiquidGlassTabItemStyle(
        selectedColor: colors.primary,
        unselectedColor: tokens.mutedForeground,
        iconSize: 22,
        underGlassIconSize: reduceMotion ? 22 : 23,
        labelFontSize: 10.5,
        underGlassLabelFontSize: reduceMotion ? 10.5 : 11,
        iconLabelGap: 2,
      ),
      pillStyle: LiquidGlassTabPillStyle(
        mode: reduceMotion
            ? LiquidGlassPillMode.none
            : LiquidGlassPillMode.impellerOnly,
        animated: !reduceMotion,
        animationDuration: tokens.motionDuration,
        growHeight: 6,
        distortion: tokens.distortion,
        distortionWidth: tokens.distortionWidth,
        travelStiffness: 300,
        travelDamping: 34,
        color: tokens.selectedTint,
        rest: LiquidGlassStyle(
          shape: const LiquidGlassShape.continuousRoundedRectangle(
            cornerRadius: 24,
            borderWidth: 0,
          ),
          appearance: LiquidGlassAppearance(color: tokens.selectedTint),
        ),
        glassStyle: LiquidGlassStyle(
          shape: LiquidGlassShape.continuousRoundedRectangle(
            cornerRadius: 28,
            borderWidth: 0.7,
            lightColor: tokens.border,
          ),
          appearance: LiquidGlassAppearance(
            blur: LiquidGlassBlur(
              sigmaX: tokens.blurSigma,
              sigmaY: tokens.blurSigma,
            ),
            color: tokens.selectedTint.withValues(alpha: 0.12),
          ),
          refraction: LiquidGlassRefraction(
            distortion: tokens.distortion,
            distortionWidth: tokens.distortionWidth,
            chromaticAberration: tokens.chromaticAberration,
          ),
        ),
      ),
    );
  }
}

class PiliGlassAppBar extends StatelessWidget implements PreferredSizeWidget {
  const PiliGlassAppBar({
    super.key,
    required this.title,
    this.leading,
    this.actions,
    this.current,
    this.primary = true,
    this.bottom,
    this.bottomHeight = 0,
  });

  final Widget title;
  final Widget? leading;
  final List<Widget>? actions;
  final PreferredSizeWidget? current;
  final bool primary;
  final Widget? bottom;
  final double bottomHeight;

  @override
  Size get preferredSize => Size.fromHeight(kToolbarHeight + bottomHeight);

  @override
  Widget build(BuildContext context) {
    if (!PiliGlass.enabled) {
      return current ??
          AppBar(
            primary: primary,
            title: title,
            leading: leading,
            actions: actions,
            bottom: bottom == null
                ? null
                : PreferredSize(
                    preferredSize: Size.fromHeight(bottomHeight),
                    child: bottom!,
                  ),
          );
    }
    final topInset = primary ? MediaQuery.viewPaddingOf(context).top : 0.0;
    final canPop = Navigator.maybeOf(context)?.canPop() ?? false;
    final effectiveLeading = leading ?? (canPop ? const BackButton() : null);
    final titleStyle =
        Theme.of(context).appBarTheme.titleTextStyle ??
        Theme.of(context).textTheme.titleMedium ??
        const TextStyle(fontSize: 16);
    final foreground = ColorScheme.of(context).onSurface;

    return SizedBox(
      height: topInset + preferredSize.height + PiliGlass.appBarVerticalMargin,
      child: Padding(
        padding: EdgeInsets.fromLTRB(8, topInset + 2, 8, 3),
        child: PiliGlassSurface(
          radius: 28,
          child: Material(
            type: MaterialType.transparency,
            child: IconTheme(
              data: IconThemeData(color: foreground),
              child: Column(
                children: [
                  SizedBox(
                    height: kToolbarHeight,
                    child: NavigationToolbar(
                      leading: effectiveLeading == null
                          ? null
                          : SizedBox(
                              width: kToolbarHeight,
                              child: Center(child: effectiveLeading),
                            ),
                      middle: Semantics(
                        header: true,
                        child: DefaultTextStyle(
                          style: titleStyle.copyWith(color: foreground),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          child: title,
                        ),
                      ),
                      trailing: actions == null || actions!.isEmpty
                          ? null
                          : Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: actions!,
                              ),
                            ),
                      centerMiddle: false,
                      middleSpacing: NavigationToolbar.kMiddleSpacing,
                    ),
                  ),
                  if (bottom case final bottom?)
                    SizedBox(height: bottomHeight, child: bottom),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MainChromeInsets extends InheritedWidget {
  const MainChromeInsets({
    super.key,
    required this.insets,
    required super.child,
  });

  final EdgeInsets insets;

  static EdgeInsets of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MainChromeInsets>()?.insets ??
      EdgeInsets.zero;

  @override
  bool updateShouldNotify(MainChromeInsets oldWidget) =>
      oldWidget.insets != insets;
}

abstract final class PiliGlassSupport {
  static Future<({bool supported, Object? error})>? _prepareFuture;
  static bool _warningOpen = false;
  static bool _unsupportedAccepted = false;

  static Future<({bool supported, Object? error})> _prepare() {
    return _prepareFuture ??= () async {
      Object? loadError;
      try {
        await LiquidGlassShaders.ensureLoaded(true);
      } catch (error) {
        loadError = error;
      }
      return (
        supported: ui.ImageFilter.isShaderFilterSupported && loadError == null,
        error: loadError,
      );
    }();
  }

  /// Warms the fragment programs before the first Liquid frame is built.
  /// The standard edition and Liquid's current-style branch never call into
  /// the package shader loader.
  static Future<void> preloadIfNeeded() async {
    if (!PiliGlass.enabled) return;
    await _prepare();
  }

  /// Checks support while the old style is still active. Returning false
  /// means the user chose to keep the current style.
  static Future<bool> confirmEnable(BuildContext context) async {
    if (!BuildConfig.liquidEdition) return false;
    final result = await _prepare();
    if (result.supported || _unsupportedAccepted) return true;
    if (!context.mounted) return false;
    return _showWarning(context, result.error);
  }

  static Future<void> ensureReadyAndWarn(BuildContext context) async {
    if (!PiliGlass.enabled || _warningOpen || _unsupportedAccepted) return;
    final result = await _prepare();
    if (result.supported || !context.mounted) return;
    final enabled = await _showWarning(context, result.error);
    if (!enabled) {
      await GStorage.setting.put(
        SettingBoxKey.appVisualStyle,
        AppVisualStyle.current.storageValue,
      );
      Get.updateMyAppTheme();
    }
  }

  static Future<bool> _showWarning(
    BuildContext context,
    Object? loadError,
  ) async {
    if (_warningOpen) return false;
    _warningOpen = true;
    bool? enabled;
    try {
      enabled = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: const Text('液态玻璃兼容性警告'),
          content: Text(
            loadError == null
                ? '当前渲染环境未报告 ShaderFilter 支持。继续启用可能出现黑色或不可见控件。'
                : '液态玻璃着色器加载失败。继续启用可能出现黑色或不可见控件。\n\n$loadError',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('切回当前风格'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('仍然启用'),
            ),
          ],
        ),
      );
    } finally {
      _warningOpen = false;
    }
    if (enabled == true) _unsupportedAccepted = true;
    return enabled == true;
  }
}
