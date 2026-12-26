import 'package:PiliPlus/common/theme/pili_glass_theme.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/pili_glass.dart';
import 'package:PiliPlus/common/widgets/view_safe_area.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:material_ui/material_ui.dart';

class CustomToast extends StatelessWidget {
  const CustomToast(this.msg, {super.key});

  final String msg;

  static double toastOpacity = Pref.defaultToastOp;

  @override
  Widget build(BuildContext context) {
    if (PiliGlass.enabled) {
      final foreground = PiliGlassTheme.of(context).foreground;
      return Padding(
        padding: .only(
          bottom: MediaQuery.viewPaddingOf(context).bottom + 30,
        ),
        child: PiliGlassSurface(
          radius: 22,
          role: PiliGlassMaterialRole.panel,
          materialSettings: PiliGlass.overlaySettings,
          child: Padding(
            padding: const .symmetric(horizontal: 18, vertical: 10),
            child: Text(
              msg,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: foreground,
              ),
            ),
          ),
        ),
      );
    }
    final colorScheme = ColorScheme.of(context);
    return ViewSafeArea.bottom(
      minBottom: 30,
      child: Container(
        padding: const .symmetric(horizontal: 17, vertical: 10),
        decoration: BoxDecoration(
          color: colorScheme.primaryContainer.withValues(alpha: toastOpacity),
          borderRadius: const .all(.circular(20)),
        ),
        child: Text(
          msg,
          style: TextStyle(
            fontSize: 13,
            color: colorScheme.onPrimaryContainer,
          ),
        ),
      ),
    );
  }
}

class LoadingWidget extends StatelessWidget {
  const LoadingWidget(this.msg, {super.key});

  ///loading msg
  final String msg;

  @override
  Widget build(BuildContext context) {
    if (PiliGlass.enabled) {
      final foreground = PiliGlassTheme.of(context).foreground;
      return PiliGlassSurface(
        radius: 22,
        role: PiliGlassMaterialRole.panel,
        materialSettings: PiliGlass.overlaySettings,
        child: Padding(
          padding: const .symmetric(horizontal: 30, vertical: 20),
          child: Column(
            spacing: 20,
            mainAxisSize: .min,
            children: [
              CircularProgressIndicator(
                strokeWidth: 3,
                valueColor: AlwaysStoppedAnimation(foreground),
              ),
              Text(msg, style: TextStyle(color: foreground)),
            ],
          ),
        ),
      );
    }
    final theme = Theme.of(context);
    final onSurfaceVariant = theme.colorScheme.onSurfaceVariant;
    return Container(
      padding: const .symmetric(horizontal: 30, vertical: 20),
      decoration: BoxDecoration(
        color: theme.dialogTheme.backgroundColor,
        borderRadius: const .all(.circular(15)),
      ),
      child: Column(
        spacing: 20,
        mainAxisSize: .min,
        children: [
          //loading animation
          CircularProgressIndicator(
            strokeWidth: 3,
            valueColor: AlwaysStoppedAnimation(onSurfaceVariant),
          ),
          //msg
          Text(msg, style: TextStyle(color: onSurfaceVariant)),
        ],
      ),
    );
  }
}

class NotifyWarning extends StatelessWidget {
  const NotifyWarning(this.msg, {super.key});

  final String msg;

  @override
  Widget build(BuildContext context) {
    if (PiliGlass.enabled) {
      final foreground = PiliGlassTheme.of(context).foreground;
      return PiliGlassSurface(
        radius: 18,
        role: PiliGlassMaterialRole.panel,
        materialSettings: PiliGlass.overlaySettings,
        child: Padding(
          padding: const .symmetric(horizontal: 20, vertical: 12),
          child: Column(
            spacing: 5,
            mainAxisSize: .min,
            children: [
              Icon(
                Icons.warning_amber_rounded,
                size: 22,
                color: foreground,
              ),
              Text(msg, style: TextStyle(color: foreground)),
            ],
          ),
        ),
      );
    }
    final theme = Theme.of(context);
    final onSurfaceVariant = theme.colorScheme.onSurfaceVariant;
    return Container(
      decoration: BoxDecoration(
        borderRadius: const .all(.circular(8)),
        color: theme.dialogTheme.backgroundColor,
      ),
      padding: const .symmetric(horizontal: 20, vertical: 10),
      child: Column(
        spacing: 5,
        mainAxisSize: .min,
        children: [
          Icon(
            Icons.warning_amber_rounded,
            size: 22,
            color: onSurfaceVariant,
          ),
          Text(msg, style: TextStyle(color: onSurfaceVariant)),
        ],
      ),
    );
  }
}
