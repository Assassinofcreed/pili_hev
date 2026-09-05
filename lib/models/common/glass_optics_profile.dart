import 'package:PiliPlus/models/common/enum_with_label.dart';

enum GlassOpticsProfile implements EnumWithLabel {
  current('现有光学'),
  kyant('Kyant 完整材质（实验）'),
  ;

  @override
  final String label;

  const GlassOpticsProfile(this.label);

  int get storageValue => index;

  static GlassOpticsProfile fromStorage(Object? value) {
    if (value case final int index
        when index >= 0 && index < GlassOpticsProfile.values.length) {
      return GlassOpticsProfile.values[index];
    }
    return GlassOpticsProfile.current;
  }
}
