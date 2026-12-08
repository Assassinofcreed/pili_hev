import 'dart:async';
import 'dart:math' as math;

import 'package:PiliPlus/common/widgets/flutter/refresh_indicator.dart'
    as custom_refresh;
import 'package:PiliPlus/common/widgets/dialog/dialog.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/user.dart';
import 'package:PiliPlus/models/common/later_view_type.dart';
import 'package:PiliPlus/models/common/video/source_type.dart';
import 'package:PiliPlus/models_new/later/data.dart';
import 'package:PiliPlus/models_new/later/list.dart';
import 'package:PiliPlus/pages/common/common_list_controller.dart'
    show CommonListController;
import 'package:PiliPlus/pages/common/multi_select/base.dart';
import 'package:PiliPlus/pages/common/multi_select/multi_select_controller.dart';
import 'package:PiliPlus/pages/later/base_controller.dart';
import 'package:PiliPlus/pages/later/later_scroll_anchor.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/extension/scroll_controller_ext.dart';
import 'package:PiliPlus/utils/grid.dart' as grid;
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

enum LaterMutationKind {
  delete,
  move,
  copy,
  clearAll,
  clearInvalid,
  clearViewed,
}

class LaterMutationRefreshContext {
  const LaterMutationRefreshContext({
    required this.pageDepth,
    required this.scrollAnchor,
  });

  final int pageDepth;
  final LaterScrollAnchor scrollAnchor;
}

class LaterListQueryParameters {
  const LaterListQueryParameters({
    required this.page,
    required this.viewed,
    required this.asc,
    required this.accountKey,
    this.keyword,
  });

  final int page;
  final int viewed;
  final bool asc;
  final Object? accountKey;
  final String? keyword;

  Object get filterKey => (
    account: accountKey,
    viewed: viewed,
    asc: asc,
    keyword: keyword,
  );
}

const _laterSyncDiagnostics = bool.fromEnvironment(
  'PILIPLUS_LATER_SYNC_DIAGNOSTICS',
);

void _logLaterSync(String event, String details) {
  if (_laterSyncDiagnostics) debugPrint('[LaterSync] $event $details');
}

class _LaterQueryContext {
  const _LaterQueryContext({
    required this.revision,
    required this.sequence,
    required this.isRefresh,
    required this.parameters,
    required this.session,
  });

  final int revision;
  final int sequence;
  final bool isRefresh;
  final LaterListQueryParameters parameters;
  final _LaterRefreshSession? session;

  int get page => parameters.page;
  Object get filterKey => parameters.filterKey;
}

class _LaterRefreshSession {
  _LaterRefreshSession({
    required this.revision,
    required this.filterKey,
    required this.expectedRemovedIds,
    required this.expectEmpty,
    required this.pageDepth,
    required this.previousPage,
    required this.previousIsEnd,
    required this.previousMetadata,
  });

  final int revision;
  final Object? filterKey;
  final Set<int> expectedRemovedIds;
  final bool expectEmpty;
  final int pageDepth;
  final int previousPage;
  final bool previousIsEnd;
  final Object? previousMetadata;
  final List<LaterItemModel> candidate = [];

  bool cancelled = false;
  bool? requestSucceeded;
  String? error;
  bool roundHasPendingData = false;
  bool roundIsEnd = false;
  int roundPageCount = 0;
  int roundRawItemCount = 0;
  int? candidateCount;

  void beginRound() {
    candidate.clear();
    requestSucceeded = null;
    error = null;
    roundHasPendingData = false;
    roundIsEnd = false;
    roundPageCount = 0;
    roundRawItemCount = 0;
    candidateCount = null;
  }

  void recordRequest(LoadingState<LaterData>? response, [Object? thrown]) {
    requestSucceeded = response is Success<LaterData>;
    error = switch (response) {
      Error(:final errMsg) => errMsg,
      _ => thrown?.toString(),
    };
  }

  void addPage(LaterData data, int page) {
    final rawList = data.list ?? const <LaterItemModel>[];
    final count = data.count ?? 0;
    candidateCount ??= count;
    roundPageCount++;
    roundRawItemCount += rawList.length;
    candidate.addAll(rawList);

    final hitPendingId = rawList.any(
      (item) => item.aid != null && expectedRemovedIds.contains(item.aid),
    );
    final staleClearAll =
        expectEmpty && ((page == 1 && count != 0) || rawList.isNotEmpty);
    if (hitPendingId || staleClearAll) roundHasPendingData = true;
    roundIsEnd = rawList.isEmpty || roundRawItemCount >= count;
  }
}

mixin BaseLaterController
    on
        CommonListController<LaterData, LaterItemModel>,
        CommonMultiSelectMixin<LaterItemModel>,
        DeleteItemMixin<LaterData, LaterItemModel> {
  late final RxBool _localDeleteBusy = false.obs;
  final RxBool isRefreshing = false.obs;
  LaterGridMetrics? _gridMetrics;
  _LaterRefreshSession? _refreshSession;
  _LaterRefreshSession? _activeRefreshSession;
  Timer? _retryTimer;
  Completer<bool>? _retryDelayCompleter;
  final Map<int, int> _pendingRemovedIds = {};
  int? _pendingClearAllRevision;
  int _operationRevision = 0;
  int _querySequence = 0;
  int _committedRawItemCount = 0;
  Object? _pendingAccountKey;
  Completer<String?>? _mutationRefreshCompleter;
  bool _mutationRefreshAgain = false;
  LaterMutationRefreshContext? _queuedMutationRefreshContext;
  Map<BaseLaterController, LaterMutationRefreshContext>?
  _pendingRefreshContexts;
  List<LaterItemModel>? _mutationListSnapshot;

  RxBool get deleteBusy => _localDeleteBusy;

  List<BaseLaterController> get mutationRefreshTargets => [this];

  bool get clearSelectionBeforeReload => true;

  Object? get laterFilterKey => captureLaterQueryParameters(page).filterKey;

  Object? get laterAccountKey => null;

  LaterListQueryParameters captureLaterQueryParameters(int page) =>
      LaterListQueryParameters(
        page: page,
        viewed: 0,
        asc: false,
        accountKey: laterAccountKey,
      );

  LaterListQueryParameters get laterQueryParameters =>
      _laterQueryContext?.parameters ?? captureLaterQueryParameters(page);

  LaterMutationRefreshContext get _defaultRefreshContext =>
      captureMutationRefreshContext();

  Duration laterSyncRetryDelay(int retryIndex) =>
      Duration(milliseconds: [300, 800, 1600][retryIndex]);

  _LaterQueryContext? get _laterQueryContext {
    final context = currentQueryContext;
    return context is _LaterQueryContext ? context : null;
  }

  void cancelLaterRefreshForFilterChange() {
    _cancelActiveRefreshSession();
  }

  void _syncAccountScope() {
    final accountKey = laterAccountKey;
    if (_pendingAccountKey != null && _pendingAccountKey != accountKey) {
      _cancelActiveRefreshSession();
      _pendingRemovedIds.clear();
      _pendingClearAllRevision = null;
      _operationRevision++;
      _logLaterSync('account-change', 'revision=$_operationRevision');
    }
    _pendingAccountKey = accountKey;
  }

  void _cancelActiveRefreshSession() {
    _retryTimer?.cancel();
    _retryTimer = null;
    final delayCompleter = _retryDelayCompleter;
    if (delayCompleter != null && !delayCompleter.isCompleted) {
      delayCompleter.complete(false);
    }
    _retryDelayCompleter = null;
    final active = _activeRefreshSession;
    if (active != null) {
      active.cancelled = true;
      if (!isClosed && _operationRevision == active.revision) {
        page = active.previousPage;
        isEnd = active.previousIsEnd;
        restoreMutationRefreshMetadata(active.previousMetadata);
      }
    }
    _activeRefreshSession = null;
    if (identical(_refreshSession, active)) _refreshSession = null;
    isRefreshing.value = false;
  }

  @override
  Object? createQueryContext(bool isRefresh) {
    _syncAccountScope();
    final parameters = captureLaterQueryParameters(page);
    final context = _LaterQueryContext(
      revision: _operationRevision,
      sequence: ++_querySequence,
      isRefresh: isRefresh,
      parameters: parameters,
      session: _refreshSession,
    );
    _logLaterSync(
      'request',
      'sequence=${context.sequence} revision=${context.revision} page=${context.page} filter=${context.filterKey} pending=${_pendingRemovedIds.keys.join(',')}',
    );
    return context;
  }

  @override
  bool shouldDiscardQueryResponse(Object? context) {
    if (context is! _LaterQueryContext) return false;
    final stale =
        context.revision != _operationRevision ||
        context.filterKey != laterFilterKey ||
        (context.session != null && context.session!.cancelled);
    if (stale) {
      if (context.session != null) context.session!.cancelled = true;
      _logLaterSync(
        'discard',
        'requestRevision=${context.revision} currentRevision=$_operationRevision page=${context.page}',
      );
    }
    return stale;
  }

  @override
  void onQueryResponse(Object? context, LoadingState<LaterData> response) {
    if (context case _LaterQueryContext(
      :final session,
      :final sequence,
      :final page,
    )) {
      if (session != null && identical(session, _refreshSession)) {
        session.recordRequest(response);
        _logLaterSync(
          'response',
          'sequence=$sequence revision=${session.revision} page=$page success=${response is Success<LaterData>}',
        );
      }
    }
  }

  @override
  void onQueryFailure(Object? context, Object error) {
    if (context case _LaterQueryContext(
      :final session,
      :final sequence,
      :final page,
    )) {
      if (session != null && identical(session, _refreshSession)) {
        session.recordRequest(null, error);
        _logLaterSync(
          'error',
          'sequence=$sequence revision=${session.revision} page=$page error=$error',
        );
      }
    }
  }

  @override
  bool customHandleResponse(bool isRefresh, Success<LaterData> response) {
    final context = _laterQueryContext;
    final session = context?.session;
    final data = response.response;
    final rawList = data.list ?? const <LaterItemModel>[];

    if (session != null) {
      if (!identical(session, _refreshSession) || session.cancelled) {
        return true;
      }
      session.addPage(data, context!.page);
      isEnd = session.roundIsEnd;
      _logLaterSync(
        'stage',
        'revision=${session.revision} page=${context.page} raw=${rawList.length} pending=${session.expectedRemovedIds.join(',')} hit=${session.roundHasPendingData}',
      );
      return true;
    }

    final totalCount = data.count ?? 0;
    _committedRawItemCount = isRefresh
        ? rawList.length
        : _committedRawItemCount + rawList.length;
    final visibleList = rawList
        .where(
          (item) =>
              item.aid == null || !_pendingRemovedIds.containsKey(item.aid),
        )
        .toList(growable: true);
    updateLaterCount(totalCount);
    if (visibleList.isNotEmpty) handleListResponse(visibleList);

    final rawEnded = rawList.isEmpty || _committedRawItemCount >= totalCount;
    if (isRefresh) {
      isEnd = rawEnded;
      loadingState.value = Success<List<LaterItemModel>?>(
        data.list == null ? null : visibleList,
      );
    } else if (rawList.isEmpty) {
      isEnd = true;
      if (hasFooter) loadingState.refresh();
    } else if (loadingState.value case Success(:final response)) {
      response?.addAll(visibleList);
      isEnd = rawEnded;
      loadingState.refresh();
    }
    return true;
  }

  void updateLaterCount(int count) {}

  void _recordSuccessfulMutation(LaterMutationKind kind, Set<int> ids) {
    final removedIds = <int>{...ids};
    final current = loadingState.value.dataOrNull;
    if (kind == LaterMutationKind.clearViewed && current != null) {
      removedIds.addAll(
        current
            .where((item) => item.progress == -1 && (item.aid ?? 0) > 0)
            .map((item) => item.aid!),
      );
    }

    _operationRevision++;
    for (final id in removedIds) {
      _pendingRemovedIds[id] = _operationRevision;
    }
    if (kind == LaterMutationKind.clearAll) {
      _pendingClearAllRevision = _operationRevision;
    }
    _cancelActiveRefreshSession();
    _logLaterSync(
      'mutation',
      'kind=${kind.name} revision=$_operationRevision ids=${removedIds.join(',')}',
    );
  }

  void updateGridMetrics({
    required double crossAxisExtent,
    required double leadingInset,
    required grid.SliverGridDelegateWithMaxCrossAxisExtent gridDelegate,
  }) {
    if (crossAxisExtent <= 0) return;
    _gridMetrics = LaterGridMetrics.fromDelegate(
      crossAxisExtent: crossAxisExtent,
      leadingInset: leadingInset,
      delegate: gridDelegate,
    );
  }

  LaterMutationRefreshContext captureMutationRefreshContext() {
    final items = loadingState.value.dataOrNull ?? const <LaterItemModel>[];
    final scrollOffset = scrollController.hasClients
        ? scrollController.position.pixels
        : 0.0;
    final loadedPageDepth = math.max(
      math.max(1, page - 1),
      (items.length + 19) ~/ 20,
    );
    return LaterMutationRefreshContext(
      pageDepth: loadedPageDepth.toInt(),
      scrollAnchor: LaterScrollAnchor.capture(
        items: items,
        scrollOffset: scrollOffset,
        metrics: _gridMetrics,
      ),
    );
  }

  bool beginMutation() {
    if (deleteBusy.value || isRefreshing.value) return false;
    final items = loadingState.value.dataOrNull;
    _mutationListSnapshot = items == null ? null : List.of(items);
    deleteBusy.value = true;
    return true;
  }

  bool matchesMutationSelection(List<LaterItemModel> selected) {
    final current = loadingState.value.dataOrNull;
    final original = _mutationListSnapshot;
    if (current == null ||
        original == null ||
        current.length != original.length) {
      return false;
    }
    for (var i = 0; i < current.length; i++) {
      if (!identical(current[i], original[i])) return false;
    }
    final checked = allChecked.toSet();
    return checked.length == selected.length && checked.containsAll(selected);
  }

  void endMutation() {
    _mutationListSnapshot = null;
    deleteBusy.value = false;
  }

  @override
  bool handleError(String? errMsg) {
    // An operation refresh keeps the last locally updated data visible.
    return _refreshSession != null;
  }

  void applySuccessfulMutationLocally(
    LaterMutationKind kind,
    Set<int> ids,
  ) {
    _recordSuccessfulMutation(kind, ids);
    final items = loadingState.value.dataOrNull;
    if (items != null) {
      switch (kind) {
        case LaterMutationKind.delete || LaterMutationKind.move:
          items.removeWhere((item) => ids.contains(item.aid));
        case LaterMutationKind.clearAll:
          items.clear();
        case LaterMutationKind.clearViewed:
          items.removeWhere((item) => item.progress == -1);
        case LaterMutationKind.copy || LaterMutationKind.clearInvalid:
          break;
      }
      for (final item in items) {
        item.checked = false;
      }
      loadingState.refresh();
    } else if (kind == LaterMutationKind.clearAll) {
      loadingState.value = const Success<List<LaterItemModel>?>([]);
    }

    rxCount.value = 0;
    allSelected?.value = false;
    enableMultiSelect.value = false;
    if (kind == LaterMutationKind.clearAll) {
      page = 1;
      isEnd = true;
    }
    onSuccessfulLocalMutation(kind, ids);
  }

  void onSuccessfulLocalMutation(LaterMutationKind kind, Set<int> ids) {}

  Object? captureMutationRefreshMetadata() => null;

  void restoreMutationRefreshMetadata(Object? metadata) {}

  void afterMutationRefresh() {}

  Future<String?> completeSuccessfulMutation({
    required LaterMutationKind kind,
    Set<int> ids = const {},
  }) async {
    final targets = mutationRefreshTargets
        .where((controller) => !controller.isClosed)
        .toSet()
        .toList(growable: false);
    final contexts = <BaseLaterController, LaterMutationRefreshContext>{
      for (final target in targets)
        target: target.captureMutationRefreshContext(),
    };

    for (final target in targets) {
      target.applySuccessfulMutationLocally(kind, ids);
    }

    _pendingRefreshContexts = contexts;
    try {
      final errors = kind == LaterMutationKind.delete
          ? [await refreshAfterDelete(ids)]
          : await Future.wait(
              targets.map(
                (target) => target.refreshAfterMutation(contexts[target]!),
              ),
            );
      for (final target in targets) {
        if (!target.isClosed) target.afterMutationRefresh();
      }
      return errors.whereType<String>().firstOrNull;
    } finally {
      _pendingRefreshContexts = null;
    }
  }

  Future<String?> refreshAfterDelete(Set<int> ids) {
    final contexts = _pendingRefreshContexts;
    final targets = (contexts?.keys ?? mutationRefreshTargets)
        .where((controller) => !controller.isClosed)
        .toList(growable: false);
    return _refreshMutationTargets(
      targets,
      contexts ??
          {
            for (final target in targets)
              target: target.captureMutationRefreshContext(),
          },
    );
  }

  Future<String?> _refreshMutationTargets(
    List<BaseLaterController> targets,
    Map<BaseLaterController, LaterMutationRefreshContext> contexts,
  ) async {
    final errors = await Future.wait(
      targets.map(
        (target) => target.refreshAfterMutation(
          contexts[target]!,
          queueAfterCurrent: true,
        ),
      ),
    );
    return errors.whereType<String>().firstOrNull;
  }

  Future<String?> refreshAfterMutation(
    LaterMutationRefreshContext context, {
    bool queueAfterCurrent = false,
  }) {
    final running = _mutationRefreshCompleter;
    if (running != null) {
      if (queueAfterCurrent) {
        _mutationRefreshAgain = true;
        _queuedMutationRefreshContext = context;
      }
      return running.future;
    }

    final completer = Completer<String?>();
    _mutationRefreshCompleter = completer;
    unawaited(_runMutationRefreshQueue(completer, context));
    return completer.future;
  }

  Future<void> _runMutationRefreshQueue(
    Completer<String?> completer,
    LaterMutationRefreshContext context,
  ) async {
    var nextContext = context;
    String? error;
    try {
      do {
        _mutationRefreshAgain = false;
        error = await _refreshAfterMutationOnce(nextContext);
        if (_mutationRefreshAgain) {
          nextContext =
              _queuedMutationRefreshContext ?? captureMutationRefreshContext();
        }
      } while (_mutationRefreshAgain && !isClosed);
      if (!completer.isCompleted) completer.complete(error);
    } catch (error, stackTrace) {
      if (!completer.isCompleted) {
        completer.completeError(error, stackTrace);
      }
    } finally {
      if (identical(_mutationRefreshCompleter, completer)) {
        _mutationRefreshCompleter = null;
      }
      _queuedMutationRefreshContext = null;
      _mutationRefreshAgain = false;
    }
  }

  Future<String?> _refreshAfterMutationOnce(
    LaterMutationRefreshContext context,
  ) => _runConsistentRefresh(context);

  Future<String?> _runConsistentRefresh(
    LaterMutationRefreshContext context,
  ) async {
    if (isClosed) return null;
    _syncAccountScope();
    _cancelActiveRefreshSession();

    final previousPage = page;
    final previousIsEnd = isEnd;
    final previousMetadata = captureMutationRefreshMetadata();
    final session = _LaterRefreshSession(
      revision: _operationRevision,
      filterKey: laterFilterKey,
      expectedRemovedIds: _pendingRemovedIds.keys.toSet(),
      expectEmpty: _pendingClearAllRevision != null,
      pageDepth: math.max(1, context.pageDepth),
      previousPage: previousPage,
      previousIsEnd: previousIsEnd,
      previousMetadata: previousMetadata,
    );
    _activeRefreshSession = session;
    _refreshSession = session;
    isRefreshing.value = true;
    _logLaterSync(
      'begin',
      'revision=${session.revision} depth=${session.pageDepth} pending=${session.expectedRemovedIds.join(',')} empty=${session.expectEmpty}',
    );

    String? failure;
    try {
      for (var round = 0; round < 4; round++) {
        if (!_isCurrentRefreshSession(session)) return null;
        session.beginRound();
        page = 1;
        isEnd = false;

        for (
          var requestedPage = 1;
          requestedPage <= session.pageDepth;
          requestedPage++
        ) {
          if (!_isCurrentRefreshSession(session)) return null;
          session
            ..requestSucceeded = null
            ..error = null;
          await queryData(requestedPage == 1);
          if (!_isCurrentRefreshSession(session)) return null;
          if (session.requestSucceeded != true) {
            failure = session.error ?? '列表刷新失败';
            break;
          }
          if (session.roundHasPendingData || session.roundIsEnd) break;
        }

        if (failure != null) break;
        if (!_isCurrentRefreshSession(session)) return null;
        if (!session.roundHasPendingData) {
          _commitRefreshSession(session);
          _logLaterSync(
            'commit',
            'revision=${session.revision} pages=${session.roundPageCount} count=${session.candidateCount} items=${session.candidate.length}',
          );
          await _restoreMutationScroll(context.scrollAnchor);
          return null;
        }

        _logLaterSync(
          'retry',
          'revision=${session.revision} round=${round + 1} pending=${session.expectedRemovedIds.join(',')}',
        );
        if (round == 3) {
          failure = '列表同步尚未完成';
          break;
        }
        if (!await _waitBeforeRetry(session, laterSyncRetryDelay(round))) {
          return null;
        }
      }
    } catch (error) {
      failure = error.toString();
    } finally {
      if (identical(_activeRefreshSession, session)) {
        _activeRefreshSession = null;
        if (identical(_refreshSession, session)) _refreshSession = null;
        isRefreshing.value = false;
      }
      if (!session.cancelled &&
          _operationRevision == session.revision &&
          failure != null) {
        page = previousPage;
        isEnd = previousIsEnd;
        restoreMutationRefreshMetadata(previousMetadata);
        _logLaterSync(
          'keep-local',
          'revision=${session.revision} error=$failure',
        );
        await _restoreMutationScroll(context.scrollAnchor);
      }
    }
    return failure;
  }

  bool _isCurrentRefreshSession(_LaterRefreshSession session) =>
      !isClosed &&
      !session.cancelled &&
      identical(_activeRefreshSession, session) &&
      identical(_refreshSession, session) &&
      _operationRevision == session.revision &&
      laterFilterKey == session.filterKey;

  Future<bool> _waitBeforeRetry(
    _LaterRefreshSession session,
    Duration delay,
  ) async {
    if (!_isCurrentRefreshSession(session)) return false;
    final completer = Completer<bool>();
    _retryDelayCompleter = completer;
    final timer = Timer(delay, () {
      if (!completer.isCompleted) completer.complete(true);
    });
    _retryTimer = timer;
    final shouldContinue = await completer.future;
    if (identical(_retryTimer, timer)) _retryTimer = null;
    if (identical(_retryDelayCompleter, completer)) {
      _retryDelayCompleter = null;
    }
    return shouldContinue && _isCurrentRefreshSession(session);
  }

  void _commitRefreshSession(_LaterRefreshSession session) {
    if (!_isCurrentRefreshSession(session)) return;
    final items = List<LaterItemModel>.of(session.candidate);
    for (final item in items) {
      item.checked = false;
    }
    updateLaterCount(session.candidateCount ?? 0);
    loadingState.value = Success<List<LaterItemModel>?>(items);
    _committedRawItemCount = session.roundRawItemCount;
    isEnd = session.roundIsEnd;
    page = session.roundPageCount + 1;
    for (final id in session.expectedRemovedIds) {
      final removedRevision = _pendingRemovedIds[id];
      if (removedRevision != null && removedRevision <= session.revision) {
        _pendingRemovedIds.remove(id);
      }
    }
    final clearRevision = _pendingClearAllRevision;
    if (clearRevision != null && clearRevision <= session.revision) {
      _pendingClearAllRevision = null;
    }
  }

  Future<void> _restoreMutationScroll(LaterScrollAnchor anchor) async {
    if (isClosed || !scrollController.hasClients) return;
    await WidgetsBinding.instance.endOfFrame;
    if (isClosed || !scrollController.hasClients) return;
    final position = scrollController.position;
    if (!position.hasContentDimensions) return;
    final items = loadingState.value.dataOrNull ?? const <LaterItemModel>[];
    final offset = anchor.resolveOffset(
      items: items,
      metrics: _gridMetrics,
      maxScrollExtent: position.maxScrollExtent,
    );
    if ((position.pixels - offset).abs() > 0.5) {
      scrollController.jumpTo(offset);
    }
  }

  @override
  void onClose() {
    _cancelActiveRefreshSession();
    super.onClose();
  }

  Future<bool> confirmDeletion({
    required BuildContext? context,
    required String message,
  }) => showConfirmDialog(
    context: context ?? Get.context!,
    title: const Text('提示'),
    content: Text(message),
  );

  Future<LoadingState<void>> deleteByAids(String aids) =>
      UserHttp.toViewDel(aids: aids);

  void showDeleteLoading() => SmartDialog.showLoading(msg: '请求中');

  void dismissDeleteLoading() => SmartDialog.dismiss();

  void showDeleteToast(String message) => SmartDialog.showToast(message);

  @override
  void onSelect(LaterItemModel item) {
    if (deleteBusy.value || isRefreshing.value) return;
    super.onSelect(item);
  }

  @override
  void handleSelect({bool checked = false, bool disableSelect = true}) {
    if (deleteBusy.value || isRefreshing.value) return;
    super.handleSelect(checked: checked, disableSelect: disableSelect);
  }

  @override
  Future<void> onRefresh() {
    if (deleteBusy.value) return Future<void>.value();
    if (clearSelectionBeforeReload) handleSelect(checked: false);
    return _runConsistentRefresh(_defaultRefreshContext).then((error) {
      if (error != null && !isClosed) {
        showDeleteToast('列表同步尚未完成：$error');
      }
    });
  }

  @override
  Future<void> onReload() {
    if (deleteBusy.value) return Future<void>.value();
    if (clearSelectionBeforeReload) {
      handleSelect(checked: false);
    }
    if (loadingState.value.dataOrNull == null &&
        _pendingRemovedIds.isEmpty &&
        _pendingClearAllRevision == null) {
      return super.onReload();
    }
    return _runConsistentRefresh(_defaultRefreshContext).then((error) {
      if (error != null && !isClosed) {
        showDeleteToast('列表同步尚未完成：$error');
      }
    });
  }

  @override
  Future<void> onLoadMore() {
    if (deleteBusy.value || isRefreshing.value || isClosed) {
      return Future<void>.value();
    }
    return super.onLoadMore();
  }

  List<int>? _validatedIds(Iterable<LaterItemModel> items) {
    final ids = <int>{};
    for (final item in items) {
      final aid = item.aid;
      if (aid == null || aid <= 0) {
        showDeleteToast('所选视频 ID 无效，请重新选择');
        return null;
      }
      ids.add(aid);
    }
    return ids.toList(growable: false);
  }

  bool _matchesSnapshot(
    List<LaterItemModel> listSnapshot,
    Set<LaterItemModel>? selectedSnapshot,
  ) {
    final currentList = loadingState.value.dataOrNull;
    if (currentList == null || currentList.length != listSnapshot.length) {
      return false;
    }
    for (var i = 0; i < currentList.length; i++) {
      if (!identical(currentList[i], listSnapshot[i])) return false;
    }
    if (selectedSnapshot != null) {
      final currentSelection = allChecked.toSet();
      if (currentSelection.length != selectedSnapshot.length ||
          !currentSelection.containsAll(selectedSnapshot)) {
        return false;
      }
    }
    return true;
  }

  void _startDeletion({
    required BuildContext? context,
    required List<int> ids,
    required List<LaterItemModel> listSnapshot,
    Set<LaterItemModel>? selectedSnapshot,
    required String message,
  }) {
    if (ids.isEmpty || !beginMutation()) return;
    unawaited(
      _confirmAndDelete(
        context: context,
        ids: ids,
        listSnapshot: listSnapshot,
        selectedSnapshot: selectedSnapshot,
        message: message,
      ),
    );
  }

  Future<void> _confirmAndDelete({
    required BuildContext? context,
    required List<int> ids,
    required List<LaterItemModel> listSnapshot,
    Set<LaterItemModel>? selectedSnapshot,
    required String message,
  }) async {
    var loadingShown = false;
    var operationSucceeded = false;
    final idSet = ids.toSet();
    try {
      final confirmed = await confirmDeletion(
        context: context,
        message: message,
      );
      if (!confirmed) return;
      if (!_matchesSnapshot(listSnapshot, selectedSnapshot)) {
        showDeleteToast('列表或选择已变化，请重新选择');
        return;
      }

      showDeleteLoading();
      loadingShown = true;
      final result = await deleteByAids(ids.join(','));
      if (!result.isSuccess) {
        await result.toast();
        return;
      }

      operationSucceeded = true;
      dismissDeleteLoading();
      loadingShown = false;
      showDeleteToast('已移除 ${ids.length} 个视频');
      final refreshError = await completeSuccessfulMutation(
        kind: LaterMutationKind.delete,
        ids: idSet,
      );
      if (refreshError != null) {
        showDeleteToast(
          refreshError == '列表同步尚未完成'
              ? '移除成功，列表同步尚未完成'
              : '移除成功，但列表刷新失败：$refreshError',
        );
      }
    } catch (error) {
      showDeleteToast(
        operationSucceeded ? '移除成功，但列表刷新失败：$error' : '移除失败：$error',
      );
    } finally {
      try {
        if (loadingShown) dismissDeleteLoading();
      } finally {
        endMutation();
      }
    }
  }

  @override
  void onRemove() {
    if (deleteBusy.value) return;
    final selected = allChecked.toList(growable: false);
    if (selected.isEmpty) return;
    final ids = _validatedIds(selected);
    final list = loadingState.value.dataOrNull;
    if (ids == null || ids.isEmpty || list == null) return;

    _startDeletion(
      context: null,
      ids: ids,
      listSnapshot: List<LaterItemModel>.of(list),
      selectedSnapshot: selected.toSet(),
      message: '确认删除所选 ${ids.length} 条稍后再看吗？',
    );
  }

  // single
  void toViewDel(
    BuildContext context,
    int index,
    int? aid,
  ) {
    if (deleteBusy.value) return;
    if (aid == null || aid <= 0) {
      showDeleteToast('视频 ID 无效');
      return;
    }
    final list = loadingState.value.dataOrNull;
    if (list == null ||
        index < 0 ||
        index >= list.length ||
        list[index].aid != aid) {
      showDeleteToast('列表已变化，请重新选择');
      return;
    }
    _startDeletion(
      context: context,
      ids: [aid],
      listSnapshot: List<LaterItemModel>.of(list),
      message: '即将移除该视频，确定是否移除',
    );
  }
}

class LaterController extends MultiSelectController<LaterData, LaterItemModel>
    with BaseLaterController {
  LaterController(
    this.laterViewType, {
    required this.baseCtr,
    required this.scope,
  });

  final LaterViewType laterViewType;
  final LaterBaseController baseCtr;
  final String scope;

  static String tagFor(String scope, LaterViewType type) =>
      '$scope:${type.type}';

  @override
  final GlobalKey<custom_refresh.RefreshIndicatorState> refreshKey =
      GlobalKey();

  @override
  Future<void> showRefresh() {
    if (deleteBusy.value) return Future<void>.value();
    return refreshKey.currentState?.show() ?? onRefresh();
  }

  late final mid = Accounts.main.mid;

  final RxBool asc = false.obs;

  @override
  Object? get laterAccountKey {
    try {
      return Accounts.main.mid;
    } on Object {
      return null;
    }
  }

  @override
  LaterListQueryParameters captureLaterQueryParameters(int page) =>
      LaterListQueryParameters(
        page: page,
        viewed: laterViewType.type,
        asc: asc.value,
        accountKey: laterAccountKey,
      );

  @override
  RxBool get enableMultiSelect => baseCtr.enableMultiSelect;

  @override
  RxInt get rxCount => baseCtr.checkedCount;

  @override
  RxBool get deleteBusy => baseCtr.deleteBusy;

  @override
  bool get clearSelectionBeforeReload =>
      baseCtr.currentIndex == laterViewType.index;

  @override
  Future<LoadingState<LaterData>> customGetData() {
    final request = laterQueryParameters;
    return UserHttp.seeYouLater(
      page: request.page,
      viewed: request.viewed,
      asc: request.asc,
      keyword: request.keyword ?? '',
    );
  }

  @override
  void onInit() {
    super.onInit();
    queryData();
  }

  @override
  List<LaterItemModel>? getDataList(response) {
    baseCtr.counts[laterViewType.index] = response.count ?? 0;
    return response.list;
  }

  @override
  void updateLaterCount(int count) {
    baseCtr.counts[laterViewType.index] = count;
  }

  @override
  void checkIsEnd(int length) {
    if (length >= baseCtr.counts[laterViewType.index]) {
      isEnd = true;
    }
  }

  // 一键清空
  void toViewClear(BuildContext context, [int? cleanType]) {
    if (!beginMutation()) return;
    String content = switch (cleanType) {
      1 => '确定清空已失效视频吗？',
      2 => '确定清空已看完视频吗？',
      _ => '确定清空稍后再看列表吗？',
    };
    unawaited(_confirmAndClear(context, cleanType, content));
  }

  Future<void> _confirmAndClear(
    BuildContext context,
    int? cleanType,
    String content,
  ) async {
    var loadingShown = false;
    var operationSucceeded = false;
    try {
      final confirmed = await showConfirmDialog(
        context: context,
        title: const Text('确认'),
        content: Text(content),
      );
      if (!confirmed) return;

      showDeleteLoading();
      loadingShown = true;
      final result = await UserHttp.toViewClear(cleanType);
      if (!result.isSuccess) {
        await result.toast();
        return;
      }
      operationSucceeded = true;
      dismissDeleteLoading();
      loadingShown = false;
      showDeleteToast('已清空');
      final kind = switch (cleanType) {
        1 => LaterMutationKind.clearInvalid,
        2 => LaterMutationKind.clearViewed,
        _ => LaterMutationKind.clearAll,
      };
      final refreshError = await completeSuccessfulMutation(kind: kind);
      if (refreshError != null) {
        showDeleteToast(
          refreshError == '列表同步尚未完成'
              ? '已清空，列表同步尚未完成'
              : '已清空，但列表刷新失败：$refreshError',
        );
      }
    } catch (error) {
      showDeleteToast(
        operationSucceeded ? '已清空，但列表刷新失败：$error' : '清空失败：$error',
      );
    } finally {
      try {
        if (loadingShown) dismissDeleteLoading();
      } finally {
        endMutation();
      }
    }
  }

  // 稍后再看播放全部
  void toViewPlayAll() {
    if (loadingState.value case Success(:final response)) {
      if (response == null || response.isEmpty) return;

      for (LaterItemModel item in response) {
        if (item.cid == null || item.pgcLabel?.isNotEmpty == true) {
          continue;
        } else {
          PageUtils.toVideoPage(
            bvid: item.bvid,
            cid: item.cid!,
            cover: item.pic,
            title: item.title,
            dimension: item.dimension,
            extraArguments: {
              'sourceType': SourceType.watchLater,
              'count': baseCtr.counts[LaterViewType.all.index],
              'favTitle': '稍后再看',
              'mediaId': mid,
              'desc': asc.value,
            },
          );
          break;
        }
      }
    }
  }

  List<LaterController> _loadedControllersInScope() {
    final controllers = <LaterController>[];
    for (final type in LaterViewType.values) {
      if (type == laterViewType) {
        if (!isClosed) controllers.add(this);
        continue;
      }
      final tag = tagFor(scope, type);
      if (Get.isRegistered<LaterController>(tag: tag)) {
        final controller = Get.find<LaterController>(tag: tag);
        if (!controller.isClosed) controllers.add(controller);
      }
    }
    return controllers;
  }

  @override
  List<BaseLaterController> get mutationRefreshTargets =>
      _loadedControllersInScope();

  @override
  Object? captureMutationRefreshMetadata() =>
      baseCtr.counts[laterViewType.index];

  @override
  void restoreMutationRefreshMetadata(Object? metadata) {
    if (metadata is int) baseCtr.counts[laterViewType.index] = metadata;
  }

  @override
  void onSuccessfulLocalMutation(LaterMutationKind kind, Set<int> ids) {
    if (kind == LaterMutationKind.clearAll) {
      for (final type in LaterViewType.values) {
        baseCtr.counts[type.index] = 0;
      }
    }
  }

  @override
  Future<void> onReload() {
    if (deleteBusy.value) return Future<void>.value();
    scrollController.jumpToTop();
    return super.onReload();
  }
}
