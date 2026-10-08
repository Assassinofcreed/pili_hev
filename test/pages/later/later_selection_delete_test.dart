import 'dart:async';

import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models/common/later_view_type.dart';
import 'package:PiliPlus/models_new/later/data.dart';
import 'package:PiliPlus/models_new/later/list.dart';
import 'package:PiliPlus/pages/later/base_controller.dart';
import 'package:PiliPlus/pages/later/controller.dart';
import 'package:PiliPlus/pages/later_search/controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart' show BuildContext;
import 'package:get/get.dart';

class _TestLaterController extends LaterController {
  _TestLaterController({
    LaterBaseController? baseController,
    LaterViewType type = LaterViewType.all,
  }) : super(
         type,
         baseCtr: baseController ?? LaterBaseController(),
         scope: 'test',
       );

  final requests = <String>[];
  final requestedPages = <int>[];
  final messages = <String>[];
  final pendingResponses = <Future<LoadingState<LaterData>>>[];
  Future<LoadingState<void>> Function(String aids)? deleteResponse;
  Future<bool> Function(String message)? confirmation;
  List<BaseLaterController>? coordinatedTargets;
  int queryCount = 0;
  int refreshAfterDeleteCount = 0;
  bool refreshOnDelete = false;
  Duration retryDelay = Duration.zero;
  final refreshAfterDeleteCompleted = Completer<void>();

  @override
  Duration laterSyncRetryDelay(int retryIndex) => retryDelay;

  void startDeletion({
    Future<bool> Function(String message)? confirm,
    Future<LoadingState<void>> Function(String aids)? response,
  }) {
    confirmation = confirm;
    deleteResponse = response;
    onRemove();
  }

  @override
  Future<LoadingState<LaterData>> customGetData() async {
    queryCount++;
    requestedPages.add(page);
    return pendingResponses.isNotEmpty
        ? await pendingResponses.removeAt(0)
        : Success(LaterData(count: 50, list: [LaterItemModel(aid: 999)]));
  }

  @override
  Future<bool> confirmDeletion({
    required BuildContext? context,
    required String message,
  }) {
    messages.add(message);
    return confirmation?.call(message) ?? Future.value(true);
  }

  @override
  Future<LoadingState<void>> deleteByAids(String aids) {
    requests.add(aids);
    return deleteResponse?.call(aids) ?? Future.value(const Success(null));
  }

  @override
  void showDeleteLoading() {}

  @override
  void dismissDeleteLoading() {}

  @override
  void showDeleteToast(String message) => messages.add(message);

  @override
  List<BaseLaterController> get mutationRefreshTargets =>
      coordinatedTargets ?? super.mutationRefreshTargets;

  @override
  Future<String?> refreshAfterDelete(Set<int> ids) async {
    refreshAfterDeleteCount++;
    try {
      if (refreshOnDelete) return await super.refreshAfterDelete(ids);
      return null;
    } finally {
      if (!refreshAfterDeleteCompleted.isCompleted) {
        refreshAfterDeleteCompleted.complete();
      }
    }
  }
}

class _TestLaterSearchController extends LaterSearchController {
  final pendingResponses = <Future<LoadingState<LaterData>>>[];
  int queryCount = 0;

  @override
  Future<LoadingState<LaterData>> customGetData() async {
    queryCount++;
    return pendingResponses.isEmpty
        ? Success(LaterData(count: 3, list: [LaterItemModel(aid: 4)]))
        : await pendingResponses.removeAt(0);
  }
}

void _setItems(_TestLaterController controller, List<LaterItemModel> items) {
  controller.loadingState.value = Success<List<LaterItemModel>?>(items);
}

Future<void> _flushAsync() => pumpEventQueue();

void main() {
  test(
    'selection count follows checked rows and safely clears non-success states',
    () {
      final controller = _TestLaterController();
      addTearDown(controller.onClose);
      final first = LaterItemModel(aid: 1);
      final second = LaterItemModel(aid: 2);
      _setItems(controller, [first, second]);
      controller.rxCount.value = 8;
      controller.enableMultiSelect.value = true;

      controller.onSelect(first);

      expect(controller.checkedCount, 1);
      expect(controller.rxCount.value, 1);
      controller.handleSelect(checked: true);
      expect(controller.checkedCount, 2);
      expect(controller.rxCount.value, 2);

      controller.loadingState.value =
          LoadingState<List<LaterItemModel>?>.loading();
      expect(controller.allChecked, isEmpty);
      expect(controller.checkedCount, 0);
      controller.rxCount.value = 8;
      controller.handleSelect();
      expect(controller.rxCount.value, 0);
      expect(controller.enableMultiSelect.value, isFalse);

      controller.loadingState.value = const Error('offline');
      expect(controller.allChecked, isEmpty);
      expect(controller.checkedCount, 0);
      controller.handleSelect(checked: true);
      expect(controller.rxCount.value, 0);
    },
  );

  test(
    'refresh clears selection before request while pagination preserves it',
    () async {
      final controller = _TestLaterController();
      addTearDown(controller.onClose);
      final selected = LaterItemModel(aid: 1);
      final existing = LaterItemModel(aid: 2);
      _setItems(controller, [selected, existing]);
      controller.enableMultiSelect.value = true;
      controller.onSelect(selected);

      final refreshResponse = Completer<LoadingState<LaterData>>();
      controller.pendingResponses.add(refreshResponse.future);
      final refresh = controller.onRefresh();
      expect(selected.checked, isFalse);
      expect(controller.checkedCount, 0);
      expect(controller.enableMultiSelect.value, isFalse);
      refreshResponse.complete(const Error('offline'));
      await refresh;
      expect(
        controller.loadingState.value,
        isA<Success<List<LaterItemModel>?>>(),
      );
      expect(controller.loadingState.value.data, [selected, existing]);

      _setItems(controller, [selected, existing]);
      controller.enableMultiSelect.value = true;
      controller.onSelect(selected);
      final appended = LaterItemModel(aid: 3);
      controller.pendingResponses.add(
        Future.value(Success(LaterData(count: 50, list: [appended]))),
      );
      await controller.onLoadMore();
      expect(controller.loadingState.value.data, [
        selected,
        existing,
        appended,
      ]);
      expect(selected.checked, isTrue);
      expect(controller.checkedCount, 1);
    },
  );

  test(
    'reload during an in-flight query refreshes page one afterward',
    () async {
      final controller = _TestLaterController();
      addTearDown(controller.onClose);
      final stale = LaterItemModel(aid: 1);
      final latest = LaterItemModel(aid: 2);
      final firstResponse = Completer<LoadingState<LaterData>>();
      final latestResponse = Completer<LoadingState<LaterData>>();
      controller
        ..page = 4
        ..pendingResponses.add(firstResponse.future)
        ..pendingResponses.add(latestResponse.future);

      final inFlight = controller.queryData();
      expect(controller.requestedPages, [4]);

      final reload = controller.onReload();
      var reloadCompleted = false;
      unawaited(reload.then((_) => reloadCompleted = true));
      expect(controller.requestedPages, [4]);
      expect(reloadCompleted, isFalse);

      firstResponse.complete(Success(LaterData(count: 1, list: [stale])));
      await inFlight;

      expect(controller.requestedPages, [4, 1]);
      expect(reloadCompleted, isFalse);
      expect(controller.loadingState.value, isA<Loading>());

      latestResponse.complete(Success(LaterData(count: 1, list: [latest])));
      await reload;

      expect(reloadCompleted, isTrue);
      expect(controller.loadingState.value.data, [latest]);
    },
  );

  test(
    'successful deletion waits for its queued list refresh',
    () async {
      final controller = _TestLaterController()..refreshOnDelete = true;
      addTearDown(controller.onClose);
      final deleted = LaterItemModel(aid: 1);
      final remaining = LaterItemModel(aid: 2);
      final firstResponse = Completer<LoadingState<LaterData>>();
      final latestResponse = Completer<LoadingState<LaterData>>();
      _setItems(controller, [deleted, remaining]);
      controller
        ..enableMultiSelect.value = true
        ..onSelect(deleted)
        ..pendingResponses.add(firstResponse.future)
        ..pendingResponses.add(latestResponse.future);

      final inFlight = controller.queryData();
      controller.startDeletion();
      await _flushAsync();

      expect(controller.requests, ['1']);
      expect(controller.refreshAfterDeleteCount, 1);
      expect(controller.refreshAfterDeleteCompleted.isCompleted, isFalse);

      firstResponse.complete(
        Success(LaterData(count: 2, list: [deleted, remaining])),
      );
      await inFlight;
      await _flushAsync();

      expect(controller.requestedPages, [1, 1]);
      expect(controller.refreshAfterDeleteCompleted.isCompleted, isFalse);
      expect(controller.loadingState.value.data, [remaining]);
      expect(controller.isRefreshing.value, isTrue);

      latestResponse.complete(
        Success(LaterData(count: 1, list: [remaining])),
      );
      await controller.refreshAfterDeleteCompleted.future;

      expect(controller.loadingState.value.data, [remaining]);
    },
  );

  test(
    'background category reload does not clear the active category selection',
    () async {
      final baseController = LaterBaseController();
      final active = _TestLaterController(baseController: baseController);
      final background = _TestLaterController(
        baseController: baseController,
        type: LaterViewType.unfinished,
      );
      addTearDown(active.onClose);
      addTearDown(background.onClose);
      final selected = LaterItemModel(aid: 1);
      _setItems(active, [selected]);
      _setItems(background, [LaterItemModel(aid: 2)]);
      active.enableMultiSelect.value = true;
      active.onSelect(selected);
      final response = Completer<LoadingState<LaterData>>();
      background.pendingResponses.add(response.future);

      final reload = background.onReload();
      expect(active.checkedCount, 1);
      expect(selected.checked, isTrue);
      response.complete(const Error('offline'));
      await reload;
      expect(active.checkedCount, 1);
      expect(active.enableMultiSelect.value, isTrue);
    },
  );

  test(
    'stale counter with no checked rows opens no dialog and sends no request',
    () {
      final controller = _TestLaterController();
      addTearDown(controller.onClose);
      _setItems(controller, [LaterItemModel(aid: 1)]);
      controller.rxCount.value = 7;
      controller.enableMultiSelect.value = true;

      controller.onRemove();

      expect(controller.messages, isEmpty);
      expect(controller.requests, isEmpty);
      expect(controller.deleteBusy.value, isFalse);
    },
  );

  test(
    'bulk deletion snapshots unique IDs and locks selection and refresh',
    () async {
      final controller = _TestLaterController();
      addTearDown(controller.onClose);
      final first = LaterItemModel(aid: 42);
      final duplicate = LaterItemModel(aid: 42);
      final third = LaterItemModel(aid: 43);
      _setItems(controller, [first, duplicate, third]);
      controller
        ..enableMultiSelect.value = true
        ..onSelect(first)
        ..onSelect(duplicate);
      final confirmation = Completer<bool>();
      final deletion = Completer<LoadingState<void>>();
      controller.startDeletion(
        confirm: (_) => confirmation.future,
        response: (_) => deletion.future,
      );

      expect(controller.deleteBusy.value, isTrue);
      expect(controller.messages.single, '确认删除所选 1 条稍后再看吗？');
      controller
        ..onRemove()
        ..onSelect(third)
        ..handleSelect(checked: false);
      await controller.onRefresh();
      expect(controller.queryCount, 0);
      expect(controller.checkedCount, 2);

      confirmation.complete(true);
      await _flushAsync();
      expect(controller.requests, ['42']);
      expect(controller.deleteBusy.value, isTrue);
      deletion.complete(const Success(null));
      await _flushAsync();

      expect(controller.loadingState.value.data, [third]);
      expect(controller.checkedCount, 0);
      expect(controller.enableMultiSelect.value, isFalse);
      expect(controller.deleteBusy.value, isFalse);
      expect(controller.refreshAfterDeleteCount, 1);
    },
  );

  test(
    'canceling confirmation unlocks the page and keeps selected rows',
    () async {
      final controller = _TestLaterController();
      addTearDown(controller.onClose);
      final selected = LaterItemModel(aid: 10);
      _setItems(controller, [selected]);
      controller
        ..enableMultiSelect.value = true
        ..onSelect(selected)
        ..startDeletion(confirm: (_) => Future.value(false));

      expect(controller.deleteBusy.value, isTrue);
      await _flushAsync();

      expect(controller.deleteBusy.value, isFalse);
      expect(controller.requests, isEmpty);
      expect(selected.checked, isTrue);
      expect(controller.checkedCount, 1);
    },
  );

  test('deleting every selected ID clears the loaded list', () async {
    final controller = _TestLaterController();
    addTearDown(controller.onClose);
    final first = LaterItemModel(aid: 11);
    final second = LaterItemModel(aid: 12);
    _setItems(controller, [first, second]);
    controller
      ..enableMultiSelect.value = true
      ..handleSelect(checked: true)
      ..startDeletion();
    await _flushAsync();

    expect(controller.requests, ['11,12']);
    expect(controller.loadingState.value.data, isEmpty);
    expect(controller.checkedCount, 0);
    expect(controller.enableMultiSelect.value, isFalse);
    expect(controller.deleteBusy.value, isFalse);
  });

  test('changed selection cancels the confirmed snapshot', () async {
    final controller = _TestLaterController();
    addTearDown(controller.onClose);
    final selected = LaterItemModel(aid: 7);
    _setItems(controller, [selected]);
    controller.enableMultiSelect.value = true;
    controller.onSelect(selected);
    final confirmation = Completer<bool>();
    controller.startDeletion(confirm: (_) => confirmation.future);
    selected.checked = false;
    confirmation.complete(true);
    await _flushAsync();

    expect(controller.requests, isEmpty);
    expect(controller.loadingState.value.data, [selected]);
    expect(controller.deleteBusy.value, isFalse);
    expect(controller.messages, contains('列表或选择已变化，请重新选择'));
  });

  test(
    'invalid selected aid and request failure preserve the selection',
    () async {
      final controller = _TestLaterController();
      addTearDown(controller.onClose);
      final invalid = LaterItemModel();
      _setItems(controller, [invalid]);
      controller
        ..enableMultiSelect.value = true
        ..onSelect(invalid)
        ..onRemove();
      expect(controller.requests, isEmpty);
      expect(controller.messages, contains('所选视频 ID 无效，请重新选择'));

      final valid = LaterItemModel(aid: 8);
      _setItems(controller, [valid]);
      controller
        ..enableMultiSelect.value = true
        ..onSelect(valid)
        ..startDeletion(response: (_) => Future.error(StateError('offline')));
      await _flushAsync();

      expect(controller.requests, ['8']);
      expect(controller.loadingState.value.data, [valid]);
      expect(valid.checked, isTrue);
      expect(controller.checkedCount, 1);
      expect(controller.deleteBusy.value, isFalse);
      expect(controller.refreshAfterDeleteCount, 0);
      expect(
        controller.messages.any((value) => value.contains('offline')),
        isTrue,
      );
    },
  );

  test('search page selection state stays separate from a Later page', () {
    final page = _TestLaterController();
    final search = LaterSearchController();
    addTearDown(page.onClose);
    addTearDown(search.onClose);
    final pageItem = LaterItemModel(aid: 20);
    final searchItem = LaterItemModel(aid: 21);
    _setItems(page, [pageItem]);
    search.loadingState.value = Success<List<LaterItemModel>?>([searchItem]);
    page.enableMultiSelect.value = true;
    page.onSelect(pageItem);
    search.enableMultiSelect.value = true;
    search.onSelect(searchItem);

    expect(page.checkedCount, 1);
    expect(search.checkedCount, 1);
    expect(page.deleteBusy.value, isFalse);
    expect(search.deleteBusy.value, isFalse);
  });

  test(
    'delete refreshes each loaded category once and waits for both',
    () async {
      final baseController = LaterBaseController();
      final all = _TestLaterController(baseController: baseController);
      final unfinished = _TestLaterController(
        baseController: baseController,
        type: LaterViewType.unfinished,
      );
      addTearDown(all.onClose);
      addTearDown(unfinished.onClose);
      all
        ..coordinatedTargets = [all, unfinished]
        ..refreshOnDelete = true;
      final removed = LaterItemModel(aid: 1);
      _setItems(all, [removed, LaterItemModel(aid: 2)]);
      _setItems(unfinished, [LaterItemModel(aid: 1)]);

      final error = await all.completeSuccessfulMutation(
        kind: LaterMutationKind.delete,
        ids: {1},
      );

      expect(error, isNull);
      expect(all.queryCount, 1);
      expect(unfinished.queryCount, 1);
      expect(all.requestedPages, [1]);
      expect(unfinished.requestedPages, [1]);
      expect(all.loadingState.value.data?.single.aid, 999);
      expect(unfinished.loadingState.value.data?.single.aid, 999);
      expect(all.isRefreshing.value, isFalse);
      expect(unfinished.isRefreshing.value, isFalse);
    },
  );

  test(
    'clear all empties loaded lists and gets category counts from server',
    () async {
      final baseController = LaterBaseController();
      final all = _TestLaterController(baseController: baseController);
      final unfinished = _TestLaterController(
        baseController: baseController,
        type: LaterViewType.unfinished,
      );
      addTearDown(all.onClose);
      addTearDown(unfinished.onClose);
      all.coordinatedTargets = [all, unfinished];
      baseController.counts[LaterViewType.all.index] = 12;
      baseController.counts[LaterViewType.unfinished.index] = 5;
      _setItems(all, [LaterItemModel(aid: 1)]);
      _setItems(unfinished, [LaterItemModel(aid: 2)]);
      all.pendingResponses.add(
        Future.value(Success(LaterData(count: 0, list: const []))),
      );
      unfinished.pendingResponses.add(
        Future.value(Success(LaterData(count: 0, list: const []))),
      );

      final error = await all.completeSuccessfulMutation(
        kind: LaterMutationKind.clearAll,
      );

      expect(error, isNull);
      expect(all.loadingState.value.data, isEmpty);
      expect(unfinished.loadingState.value.data, isEmpty);
      expect(baseController.counts.toList(), [0, 0]);
      expect(all.queryCount, 1);
      expect(unfinished.queryCount, 1);
    },
  );

  test('clear all retries until the server count and list are empty', () async {
    final controller = _TestLaterController();
    addTearDown(controller.onClose);
    _setItems(controller, [LaterItemModel(aid: 1)]);
    controller.baseCtr.counts[LaterViewType.all.index] = 1;
    controller.pendingResponses.addAll([
      Future.value(
        Success(LaterData(count: 1, list: [LaterItemModel(aid: 1)])),
      ),
      Future.value(Success(LaterData(count: 0, list: const []))),
    ]);

    final error = await controller.completeSuccessfulMutation(
      kind: LaterMutationKind.clearAll,
    );

    expect(error, isNull);
    expect(controller.queryCount, 2);
    expect(controller.requestedPages, [1, 1]);
    expect(controller.loadingState.value.data, isEmpty);
    expect(controller.baseCtr.counts[LaterViewType.all.index], 0);
  });

  test('duplicate refresh waits coalesce into one request', () async {
    final controller = _TestLaterController();
    addTearDown(controller.onClose);
    final response = Completer<LoadingState<LaterData>>();
    controller.pendingResponses.add(response.future);
    final context = controller.captureMutationRefreshContext();

    final first = controller.refreshAfterMutation(context);
    await _flushAsync();
    final duplicate = controller.refreshAfterMutation(context);
    expect(identical(first, duplicate), isTrue);
    expect(controller.queryCount, 1);

    response.complete(
      Success(LaterData(count: 1, list: [LaterItemModel(aid: 1)])),
    );
    expect(await first, isNull);
    expect(controller.queryCount, 1);
  });

  test('a new successful operation queues a second refresh pass', () async {
    final controller = _TestLaterController();
    addTearDown(controller.onClose);
    final firstResponse = Completer<LoadingState<LaterData>>();
    final secondResponse = Completer<LoadingState<LaterData>>();
    controller
      ..pendingResponses.add(firstResponse.future)
      ..pendingResponses.add(secondResponse.future);
    final context = controller.captureMutationRefreshContext();

    final first = controller.refreshAfterMutation(context);
    await _flushAsync();
    final second = controller.refreshAfterMutation(
      context,
      queueAfterCurrent: true,
    );
    firstResponse.complete(
      Success(LaterData(count: 1, list: [LaterItemModel(aid: 1)])),
    );
    await _flushAsync();
    expect(controller.requestedPages, [1, 1]);
    expect(controller.queryCount, 2);
    secondResponse.complete(
      Success(LaterData(count: 1, list: [LaterItemModel(aid: 2)])),
    );

    expect(await first, isNull);
    expect(await second, isNull);
    expect(controller.loadingState.value.data?.single.aid, 2);
  });

  test(
    'a newer delete revision rejects an old response and merges pending IDs',
    () async {
      final controller = _TestLaterController()..refreshOnDelete = true;
      addTearDown(controller.onClose);
      final firstRemoved = LaterItemModel(aid: 1);
      final secondRemoved = LaterItemModel(aid: 2);
      final remaining = LaterItemModel(aid: 3);
      _setItems(controller, [firstRemoved, secondRemoved, remaining]);
      final oldResponse = Completer<LoadingState<LaterData>>();
      final currentResponse = Completer<LoadingState<LaterData>>();
      controller
        ..pendingResponses.add(oldResponse.future)
        ..pendingResponses.add(currentResponse.future);

      final firstMutation = controller.completeSuccessfulMutation(
        kind: LaterMutationKind.delete,
        ids: {1},
      );
      await _flushAsync();
      expect(controller.queryCount, 1);

      final secondMutation = controller.completeSuccessfulMutation(
        kind: LaterMutationKind.delete,
        ids: {2},
      );
      oldResponse.complete(
        Success(
          LaterData(
            count: 3,
            list: [firstRemoved, secondRemoved, remaining],
          ),
        ),
      );
      await _flushAsync();
      expect(controller.queryCount, 2);
      expect(controller.loadingState.value.data, [remaining]);

      currentResponse.complete(
        Success(LaterData(count: 1, list: [remaining])),
      );
      expect(await firstMutation, isNull);
      expect(await secondMutation, isNull);
      expect(controller.loadingState.value.data, [remaining]);
      expect(controller.baseCtr.counts[LaterViewType.all.index], 1);
    },
  );

  test('mutation refresh rebuilds the previously loaded page depth', () async {
    final controller = _TestLaterController();
    addTearDown(controller.onClose);
    _setItems(controller, [
      for (var aid = 1; aid <= 45; aid++) LaterItemModel(aid: aid),
    ]);
    controller.pendingResponses.addAll([
      Future.value(
        Success(
          LaterData(
            count: 45,
            list: [
              for (var aid = 101; aid <= 120; aid++) LaterItemModel(aid: aid),
            ],
          ),
        ),
      ),
      Future.value(
        Success(
          LaterData(
            count: 45,
            list: [
              for (var aid = 121; aid <= 140; aid++) LaterItemModel(aid: aid),
            ],
          ),
        ),
      ),
      Future.value(
        Success(
          LaterData(
            count: 45,
            list: [
              for (var aid = 141; aid <= 145; aid++) LaterItemModel(aid: aid),
            ],
          ),
        ),
      ),
    ]);

    final error = await controller.refreshAfterMutation(
      controller.captureMutationRefreshContext(),
    );

    expect(error, isNull);
    expect(controller.requestedPages, [1, 2, 3]);
    expect(controller.loadingState.value.data, hasLength(45));
    expect(controller.loadingState.value.data!.first.aid, 101);
    expect(controller.loadingState.value.data!.last.aid, 145);
    expect(controller.isEnd, isTrue);
  });

  test(
    'delete retries stale server data and never restores the removed row',
    () async {
      final controller = _TestLaterController()..refreshOnDelete = true;
      addTearDown(controller.onClose);
      final removed = LaterItemModel(aid: 1);
      final remaining = LaterItemModel(aid: 2);
      _setItems(controller, [removed, remaining]);
      controller
        ..enableMultiSelect.value = true
        ..onSelect(removed)
        ..pendingResponses.addAll([
          Future.value(
            Success(LaterData(count: 2, list: [removed, remaining])),
          ),
          Future.value(Success(LaterData(count: 1, list: [remaining]))),
        ])
        ..startDeletion();
      await controller.refreshAfterDeleteCompleted.future;
      await _flushAsync();

      expect(controller.requests, ['1']);
      expect(controller.queryCount, 2);
      expect(controller.requestedPages, [1, 1]);
      expect(controller.loadingState.value.data, [remaining]);
      expect(controller.baseCtr.counts[LaterViewType.all.index], 1);
      expect(controller.isRefreshing.value, isFalse);
    },
  );

  test(
    'four stale reads keep local deletion and a later refresh can sync',
    () async {
      final controller = _TestLaterController()..refreshOnDelete = true;
      addTearDown(controller.onClose);
      final removed = LaterItemModel(aid: 1);
      final remaining = LaterItemModel(aid: 2);
      _setItems(controller, [removed, remaining]);
      controller.baseCtr.counts[LaterViewType.all.index] = 2;
      controller.pendingResponses.addAll([
        for (var i = 0; i < 4; i++)
          Future.value(
            Success(LaterData(count: 2, list: [removed, remaining])),
          ),
      ]);

      final error = await controller.completeSuccessfulMutation(
        kind: LaterMutationKind.delete,
        ids: {1},
      );

      expect(error, '列表同步尚未完成');
      expect(controller.queryCount, 4);
      expect(controller.loadingState.value.data, [remaining]);
      expect(controller.baseCtr.counts[LaterViewType.all.index], 2);
      expect(controller.isRefreshing.value, isFalse);

      controller
        ..page = 2
        ..isEnd = false
        ..pendingResponses.add(
          Future.value(Success(LaterData(count: 50, list: [removed]))),
        );
      await controller.onLoadMore();
      expect(controller.loadingState.value.data, [remaining]);
      expect(controller.page, 3);
      expect(controller.isEnd, isFalse);

      controller.pendingResponses.add(
        Future.value(Success(LaterData(count: 1, list: [remaining]))),
      );
      await controller.onRefresh();
      expect(controller.loadingState.value.data, [remaining]);
      expect(controller.baseCtr.counts[LaterViewType.all.index], 1);
    },
  );

  test('network failure preserves the locally removed item state', () async {
    final controller = _TestLaterController()..refreshOnDelete = true;
    addTearDown(controller.onClose);
    final removed = LaterItemModel(aid: 1);
    final remaining = LaterItemModel(aid: 2);
    _setItems(controller, [removed, remaining]);
    controller.pendingResponses.add(Future.error(StateError('network down')));

    final error = await controller.completeSuccessfulMutation(
      kind: LaterMutationKind.delete,
      ids: {1},
    );

    expect(error, contains('network down'));
    expect(controller.queryCount, 1);
    expect(controller.loadingState.value.data, [remaining]);
    expect(controller.isRefreshing.value, isFalse);
  });

  test('changing filters cancels a scheduled consistency retry', () async {
    final controller = _TestLaterController()
      ..refreshOnDelete = true
      ..retryDelay = const Duration(seconds: 30);
    addTearDown(controller.onClose);
    final removed = LaterItemModel(aid: 1);
    final remaining = LaterItemModel(aid: 2);
    _setItems(controller, [removed, remaining]);
    controller.pendingResponses.add(
      Future.value(Success(LaterData(count: 2, list: [removed, remaining]))),
    );

    final refresh = controller.completeSuccessfulMutation(
      kind: LaterMutationKind.delete,
      ids: {1},
    );
    await _flushAsync();
    expect(controller.queryCount, 1);
    expect(controller.isRefreshing.value, isTrue);

    controller.cancelLaterRefreshForFilterChange();
    expect(await refresh, isNull);
    expect(controller.queryCount, 1);
    expect(controller.loadingState.value.data, [remaining]);
    expect(controller.isRefreshing.value, isFalse);
  });

  test(
    'copy and clear viewed keep the correct local items on refresh error',
    () async {
      final controller = _TestLaterController();
      addTearDown(controller.onClose);
      final finished = LaterItemModel(aid: 1, progress: -1);
      final unfinished = LaterItemModel(aid: 2, progress: 1);
      _setItems(controller, [finished, unfinished]);
      controller.pendingResponses.add(Future.value(const Error('offline')));

      final copyError = await controller.completeSuccessfulMutation(
        kind: LaterMutationKind.copy,
        ids: {1},
      );
      expect(copyError, contains('offline'));
      expect(controller.loadingState.value.data, [finished, unfinished]);

      controller.pendingResponses.add(Future.value(const Error('offline')));
      final clearError = await controller.completeSuccessfulMutation(
        kind: LaterMutationKind.clearViewed,
      );
      expect(clearError, contains('offline'));
      expect(controller.loadingState.value.data, [unfinished]);
    },
  );

  test(
    'refresh business error preserves local deletion and can be retried',
    () async {
      final controller = _TestLaterController()..refreshOnDelete = true;
      addTearDown(controller.onClose);
      final removed = LaterItemModel(aid: 1);
      final remaining = LaterItemModel(aid: 2);
      _setItems(controller, [removed, remaining]);
      controller.pendingResponses.add(Future.value(const Error('offline')));

      final error = await controller.completeSuccessfulMutation(
        kind: LaterMutationKind.delete,
        ids: {1},
      );

      expect(error, contains('offline'));
      expect(
        controller.loadingState.value,
        isA<Success<List<LaterItemModel>?>>(),
      );
      expect(controller.loadingState.value.data, [remaining]);
      expect(controller.isRefreshing.value, isFalse);

      controller.pendingResponses.add(
        Future.value(Success(LaterData(count: 1, list: [remaining]))),
      );
      final retryError = await controller.refreshAfterMutation(
        controller.captureMutationRefreshContext(),
      );
      expect(retryError, isNull);
      expect(controller.loadingState.value.data, [remaining]);
      expect(controller.baseCtr.counts[LaterViewType.all.index], 1);
    },
  );

  test('Later search mutation locks and refreshes its parent page', () async {
    final baseController = LaterBaseController();
    final parent = _TestLaterController(baseController: baseController);
    final search = _TestLaterSearchController()
      ..controllerScope = 'search-parent'
      ..committedKeyword = 'term'
      ..count = 10;
    final parentTag = LaterController.tagFor(
      'search-parent',
      LaterViewType.all,
    );
    Get.put<LaterController>(parent, tag: parentTag);
    addTearDown(() {
      if (Get.isRegistered<LaterController>(tag: parentTag)) {
        Get.delete<LaterController>(tag: parentTag);
      }
    });
    addTearDown(search.onClose);
    await _flushAsync();
    parent
      ..queryCount = 0
      ..requestedPages.clear();
    final moved = LaterItemModel(aid: 1);
    _setItems(parent, [moved, LaterItemModel(aid: 2)]);
    search.loadingState.value = Success<List<LaterItemModel>?>([
      LaterItemModel(aid: 1),
      LaterItemModel(aid: 3),
    ]);
    search.pendingResponses.add(
      Future.value(
        Success(LaterData(count: 3, list: [LaterItemModel(aid: 3)])),
      ),
    );

    expect(search.beginMutation(), isTrue);
    expect(baseController.deleteBusy.value, isTrue);
    final error = await search.completeSuccessfulMutation(
      kind: LaterMutationKind.move,
      ids: {1},
    );
    expect(baseController.deleteBusy.value, isTrue);
    search.endMutation();

    expect(error, isNull);
    expect(baseController.deleteBusy.value, isFalse);
    expect(search.queryCount, 1);
    expect(parent.queryCount, 1);
    expect(search.loadingState.value.data?.single.aid, 3);
    expect(parent.loadingState.value.data?.single.aid, 999);
    expect(search.resultCount, 3);
    expect(search.count, 50);
  });
}
