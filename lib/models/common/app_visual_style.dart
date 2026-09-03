import 'package:PiliPlus/models/common/enum_with_label.dart';

enum AppVisualStyle implements EnumWithLabel {
  current('当前风格'),
  liquidGlass('液态玻璃'),
  ;

  @override
  final String label;

  const AppVisualStyle(this.label);

  int get storageValue => index;

  static AppVisualStyle fromStorage(
    Object? value, {
    required bool liquidEdition,
  }) {
    if (!liquidEdition) return AppVisualStyle.current;
    if (value case final int index
        when index >= 0 && index < AppVisualStyle.values.length) {
      return AppVisualStyle.values[index];
    }
    return AppVisualStyle.liquidGlass;
  }
}
