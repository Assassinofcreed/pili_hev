import 'package:PiliPlus/common/widgets/liquid_glass/pili_glass.dart';
import 'package:PiliPlus/common/widgets/seamless_video_transition.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  tearDown(() => PiliGlass.debugEnabledOverride = null);

  for (final mode in ['main body', 'safe area', 'combined', 'current style']) {
    for (final useTabs in [false, true]) {
      testWidgets(
        '$mode keeps feed state through rotation with ${useTabs ? 'tabs' : 'pages'}',
        (tester) async {
          PiliGlass.debugEnabledOverride = mode != 'current style';
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(400, 800);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final orientation = ValueNotifier(false);
          final navigatorKey = GlobalKey<NavigatorState>();
          final lifecycle = _Lifecycle();
          addTearDown(orientation.dispose);

          await tester.pumpWidget(
            MaterialApp(
              navigatorKey: navigatorKey,
              home: ValueListenableBuilder(
                valueListenable: orientation,
                builder: (context, landscape, _) {
                  final insets = landscape
                      ? const EdgeInsets.only(left: 96)
                      : const EdgeInsets.only(bottom: 104);
                  final pages = [_Feed(lifecycle: lifecycle)];
                  final pager = useTabs
                      ? DefaultTabController(
                          length: 1,
                          child: TabBarView(
                            scrollDirection: landscape
                                ? Axis.vertical
                                : Axis.horizontal,
                            children: pages,
                          ),
                        )
                      : PageView(children: pages);
                  final child = mode == 'safe area'
                      ? MainChromeInsets(
                          insets: insets,
                          child: MainChromeSafeArea(child: pager),
                        )
                      : PiliGlassMainBody(
                          insets: insets,
                          showBottomEdge: !landscape,
                          child: mode == 'combined' || mode == 'current style'
                              ? MainChromeSafeArea(child: pager)
                              : pager,
                        );
                  return child;
                },
              ),
            ),
          );
          await tester.pumpAndSettle();
          final originalState = tester.state<_FeedState>(find.byType(_Feed));
          originalState.scrollController.jumpTo(1250);
          await tester.pumpAndSettle();
          final position = originalState.scrollController.position;
          final anchor = find.byKey(const ValueKey('card-7'));
          final initialY = tester.getTopLeft(anchor).dy;

          navigatorKey.currentState!.push<void>(
            mode == 'combined'
                ? SeamlessVideoPageRoute<void>(
                    pageBuilder: () => const Scaffold(body: Text('video')),
                    settings: const RouteSettings(name: '/videoV'),
                    transitionTag: 'orientation-test',
                  )
                : MaterialPageRoute(
                    builder: (_) => const Scaffold(body: Text('video')),
                  ),
          );
          await tester.pumpAndSettle();
          for (var cycle = 0; cycle < 3; cycle++) {
            tester.view.physicalSize = const Size(800, 400);
            orientation.value = true;
            await tester.pumpAndSettle();
            tester.view.physicalSize = const Size(400, 800);
            orientation.value = false;
            await tester.pumpAndSettle();
          }
          navigatorKey.currentState!.pop();
          await tester.pumpAndSettle();

          final returnedState = tester.state<_FeedState>(find.byType(_Feed));
          expect(returnedState, same(originalState));
          expect(returnedState.scrollController.position, same(position));
          expect(returnedState.scrollController.offset, closeTo(1250, 1));
          expect(tester.getTopLeft(anchor).dy, closeTo(initialY, 1));
          expect(lifecycle.created, 1);
          expect(lifecycle.disposed, 0);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
    }
  }
}

class _Lifecycle {
  int created = 0;
  int disposed = 0;
}

class _Feed extends StatefulWidget {
  const _Feed({required this.lifecycle});
  final _Lifecycle lifecycle;

  @override
  State<_Feed> createState() => _FeedState();
}

class _FeedState extends State<_Feed> with AutomaticKeepAliveClientMixin {
  final scrollController = ScrollController();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    widget.lifecycle.created++;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return CustomScrollView(
      controller: scrollController,
      slivers: [
        SliverList.builder(
          itemCount: 80,
          itemBuilder: (_, index) => SizedBox(
            key: ValueKey('card-$index'),
            child: LayoutBuilder(
              builder: (_, constraints) => SizedBox(
                height: 130 + (index % 4) * 30 + constraints.maxWidth / 8,
                child: Text('dynamic $index'),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    widget.lifecycle.disposed++;
    scrollController.dispose();
    super.dispose();
  }
}
