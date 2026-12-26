import 'package:PiliPlus/common/skeleton/skeleton.dart';
import 'package:material_ui/material_ui.dart';

class WhisperItemSkeleton extends StatelessWidget {
  const WhisperItemSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Skeleton(
      child: Builder(
        builder: (context) {
          final color = Skeleton.colorOf(context);
          return ListTile(
            leading: Container(
              width: 45,
              height: 45,
              decoration: BoxDecoration(shape: BoxShape.circle, color: color),
            ),
            title: UnconstrainedBox(
              alignment: .centerLeft,
              child: Container(width: 100, height: 11, color: color),
            ),
            subtitle: Container(width: 125, height: 11, color: color),
            trailing: Container(width: 50, height: 11, color: color),
          );
        },
      ),
    );
  }
}
