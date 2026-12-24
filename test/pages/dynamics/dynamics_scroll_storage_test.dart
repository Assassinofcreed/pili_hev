import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models/common/account_type.dart';
import 'package:PiliPlus/models/common/dynamic/dynamics_type.dart';
import 'package:PiliPlus/models/dynamics/result.dart';
import 'package:PiliPlus/pages/dynamics/controller.dart';
import 'package:PiliPlus/pages/dynamics_tab/controller.dart';
import 'package:PiliPlus/services/account_service.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/accounts/account.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() {
    GStorage.setting = _DefaultBox();
    GStorage.video = _DefaultBox();
    GStorage.localCache = _DefaultBox();
  });

  setUp(() {
    Get
      ..testMode = true
      ..put<AccountService>(_TestAccountService())
      ..put<DynamicsController>(_TestDynamicsController());
  });

  tearDown(() {
    Accounts.accountMode[AccountType.main.index] = AnonymousAccount();
    Get.reset();
  });

  testWidgets('recreated list restores only the matching feed scope', (
    tester,
  ) async {
    final video = _TestTabController(DynamicsTabType.video);
    final pgc = _TestTabController(DynamicsTabType.pgc);
    final replacement = _TestTabController(DynamicsTabType.video);
    for (final controller in [video, pgc, replacement]) {
      addTearDown(controller.onClose);
    }
    final bucket = PageStorageBucket();

    Future<void> mount(DynamicsTabController controller) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(_storedList(controller, bucket));
      await tester.pumpAndSettle();
    }

    await mount(video);
    video.scrollController.jumpTo(900);
    await tester.pumpAndSettle();
    await mount(pgc);
    expect(pgc.scrollController.offset, 0);
    pgc.scrollController.jumpTo(400);
    await tester.pumpAndSettle();
    await mount(video);
    expect(video.scrollController.offset, 900);
    await mount(pgc);
    expect(pgc.scrollController.offset, 400);
    await mount(replacement);
    expect(replacement.scrollController.offset, 0);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('reload and return to an old UP start at the top', (
    tester,
  ) async {
    final controller = _TestTabController(DynamicsTabType.up);
    addTearDown(controller.onClose);
    final dynamics = Get.find<DynamicsController>();
    final bucket = PageStorageBucket();
    dynamics.hostMid = 101;
    await tester.pumpWidget(_storedList(controller, bucket));
    await tester.pumpAndSettle();
    controller.scrollController.jumpTo(900);
    await tester.pumpAndSettle();
    dynamics.hostMid = 202;
    await controller.onReload();
    await tester.pumpAndSettle();
    expect(controller.scrollController.offset, 0);
    controller.scrollController.jumpTo(400);
    await tester.pumpAndSettle();
    dynamics.hostMid = 101;
    await controller.onReload();
    await tester.pumpAndSettle();
    expect(controller.scrollController.offset, 0);
    expect(controller.requests, 2);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('account changes cannot restore another account offset', (
    tester,
  ) async {
    final controller = _TestTabController(DynamicsTabType.video);
    addTearDown(controller.onClose);
    final bucket = PageStorageBucket();

    Future<void> mountAccount(int mid) async {
      await tester.pumpWidget(const SizedBox.shrink());
      Accounts.accountMode[AccountType.main.index] = LoginAccount.fromJson({
        'cookies': {'DedeUserID': '$mid'},
      });
      await tester.pumpWidget(_storedList(controller, bucket));
      await tester.pumpAndSettle();
    }

    await mountAccount(1);
    controller.scrollController.jumpTo(900);
    await tester.pumpAndSettle();
    await mountAccount(2);
    expect(controller.scrollController.offset, 0);
    controller.onChangeAccount(true);
    await tester.pumpAndSettle();
    expect(controller.scrollController.offset, 0);
    expect(controller.requests, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('refresh pagination and explicit top preserve their behavior', (
    tester,
  ) async {
    final controller = _TestTabController(DynamicsTabType.video);
    addTearDown(controller.onClose);
    final bucket = PageStorageBucket();
    await tester.pumpWidget(_storedList(controller, bucket));
    await tester.pumpAndSettle();
    controller.scrollController.jumpTo(900);
    await tester.pumpAndSettle();
    final position = controller.scrollController.position;
    final key = controller.scrollStorageKey;
    await controller.onRefresh();
    await controller.onLoadMore();
    await tester.pumpAndSettle();
    expect(controller.requests, 2);
    expect(controller.scrollController.position, same(position));
    expect(controller.scrollController.offset, 900);
    expect(controller.scrollStorageKey, key);
    controller.animateToTop();
    await tester.pumpAndSettle();
    expect(controller.scrollController.offset, 0);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(_storedList(controller, bucket));
    await tester.pumpAndSettle();
    expect(controller.scrollController.offset, 0);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

Widget _storedList(
  DynamicsTabController controller,
  PageStorageBucket bucket,
) => MaterialApp(
  home: PageStorage(
    bucket: bucket,
    child: Obx(
      () => CustomScrollView(
        key: controller.scrollStorageKey,
        controller: controller.scrollController,
        slivers: [
          SliverList.builder(
            itemCount: 80,
            itemBuilder: (_, index) => SizedBox(
              height: 100 + (index % 3) * 40,
              child: Text('dynamic $index'),
            ),
          ),
        ],
      ),
    ),
  ),
);

class _DefaultBox implements Box<dynamic> {
  final _values = <dynamic, dynamic>{};

  @override
  dynamic get(dynamic key, {dynamic defaultValue}) =>
      _values[key] ?? defaultValue;

  @override
  Future<void> put(dynamic key, dynamic value) async => _values[key] = value;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestAccountService extends AccountService {
  @override
  // The fake deliberately bypasses persisted login initialization.
  // ignore: must_call_super
  void onInit() {}
}

class _TestDynamicsController extends DynamicsController {
  @override
  // The fake provides feed context without starting network queries or tickers.
  // ignore: must_call_super
  void onInit() {}

  @override
  void onClose() => scrollController.dispose();
}

class _TestTabController extends DynamicsTabController {
  _TestTabController(DynamicsTabType type) : super(dynamicsType: type);

  int requests = 0;

  @override
  Future<LoadingState<DynamicsDataModel>> customGetData() async {
    requests++;
    return Success(
      DynamicsDataModel.fromJson({
        'has_more': true,
        'items': [
          {'id_str': '$requests', 'visible': false},
        ],
      }),
    );
  }
}
