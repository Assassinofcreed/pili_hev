import 'package:PiliPlus/common/widgets/flutter/pop_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'outer page does not handle a back gesture blocked by nested selection',
    (tester) async {
      final nestedCanPop = ValueNotifier(false);
      addTearDown(nestedCanPop.dispose);
      final outerKey = GlobalKey<_OuterPopState>();
      var nestedCallbacks = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: _OuterPop(
            key: outerKey,
            child: ValueListenableBuilder(
              valueListenable: nestedCanPop,
              builder: (context, canPop, child) => popScope(
                canPop: canPop,
                onPopInvokedWithResult: (didPop, result) {
                  nestedCallbacks++;
                },
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      );

      await tester.binding.handlePopRoute();
      await tester.pump();

      expect(nestedCallbacks, 1);
      expect(outerKey.currentState!.handledBackCount, 0);

      nestedCanPop.value = true;
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pump();

      expect(outerKey.currentState!.handledBackCount, 1);
    },
  );
}

class _OuterPop extends StatefulWidget {
  const _OuterPop({super.key, required this.child});

  final Widget child;

  @override
  State<_OuterPop> createState() => _OuterPopState();
}

class _OuterPopState extends PopScopeState<_OuterPop> {
  int handledBackCount = 0;

  @override
  bool get initCanPop => false;

  @override
  void onPopInvokedWithResult(bool didPop, Object? result) {
    if (!didPop && hasBlockingNestedPopEntry) return;
    handledBackCount++;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
