import 'package:PiliPlus/common/widgets/liquid_glass/pili_glass.dart';
import 'package:PiliPlus/pages/common/multi_select/base.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class MultiSelectAppBarWidget extends StatelessWidget
    implements PreferredSizeWidget {
  final MultiSelectBase ctr;
  final bool? visible;
  final PreferredSizeWidget child;
  final List<Widget>? actions;

  const MultiSelectAppBarWidget({
    super.key,
    required this.ctr,
    this.visible,
    this.actions,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (visible ?? ctr.enableMultiSelect.value) {
      final style = TextButton.styleFrom(visualDensity: VisualDensity.compact);
      final colorScheme = ColorScheme.of(context);
      final leading = IconButton(
        tooltip: '取消',
        onPressed: ctr.handleSelect,
        icon: const Icon(Icons.close_outlined),
      );
      final title = Obx(() => Text('已选: ${ctr.checkedCount}'));
      final actionList = [
        TextButton(
          style: style,
          onPressed: () => ctr.handleSelect(checked: true),
          child: const Text('全选'),
        ),
        ...?actions,
        TextButton(
          style: style,
          onPressed: () {
            if (ctr.checkedCount == 0) return;
            ctr.onRemove();
          },
          child: Text(
            '移除',
            style: TextStyle(color: colorScheme.error),
          ),
        ),
        const SizedBox(width: 6),
      ];
      if (PiliGlass.enabled) {
        final bottom = switch (child) {
          PiliGlassAppBar(:final bottom) => bottom,
          AppBar(:final bottom) => bottom,
          _ => null,
        };
        final bottomHeight = switch (child) {
          PiliGlassAppBar(:final bottomHeight) => bottomHeight,
          AppBar(:final bottom) => bottom?.preferredSize.height ?? 0.0,
          _ => 0.0,
        };
        return PiliGlassAppBar(
          leading: leading,
          title: title,
          actions: actionList,
          bottom: bottom,
          bottomHeight: bottomHeight,
        );
      }
      return AppBar(
        bottom: child is AppBar ? (child as AppBar).bottom : null,
        leading: leading,
        title: title,
        actions: actionList,
      );
    }
    return child;
  }

  @override
  Size get preferredSize => child.preferredSize;
}
