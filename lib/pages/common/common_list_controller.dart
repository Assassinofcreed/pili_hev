import 'dart:async';

import 'package:PiliPlus/common/widgets/route_transition_coordinator.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/pages/common/common_controller.dart';
import 'package:get/get.dart';

abstract class CommonListController<R, T> extends CommonController<R, T> {
  int page = 1;
  bool isEnd = false;
  bool get endIfNullOrEmpty => true;
  bool get hasFooter => false;
  Completer<void>? _queuedRefresh;
  Object? _currentQueryContext;

  @override
  Rx<LoadingState<List<T>?>> loadingState =
      LoadingState<List<T>?>.loading().obs;

  void handleListResponse(List<T> dataList) {}

  Object? createQueryContext(bool isRefresh) => null;

  Object? get currentQueryContext => _currentQueryContext;

  bool shouldDiscardQueryResponse(Object? context) => false;

  void onQueryResponse(Object? context, LoadingState<R> response) {}

  void onQueryFailure(Object? context, Object error) {}

  List<T>? getDataList(R response) {
    return response as List<T>?;
  }

  void checkIsEnd(int length) {}

  @override
  Future<void> queryData([bool isRefresh = true]) async {
    if (isClosed) return;
    if (isLoading || (!isRefresh && isEnd)) {
      if (isLoading && isRefresh) {
        return (_queuedRefresh ??= Completer<void>()).future;
      }
      return;
    }
    isLoading = true;
    final queryContext = createQueryContext(isRefresh);
    final previousQueryContext = _currentQueryContext;
    _currentQueryContext = queryContext;
    try {
      final LoadingState<R> res = await customGetData();
      if (isClosed ||
          _queuedRefresh != null ||
          shouldDiscardQueryResponse(queryContext)) {
        return;
      }
      if (isRefresh &&
          loadingState.value is Loading &&
          RouteTransitionCoordinator.instance.isTransitioning) {
        await RouteTransitionCoordinator.instance.waitForTransitionEnd();
        if (isClosed ||
            _queuedRefresh != null ||
            shouldDiscardQueryResponse(queryContext)) {
          return;
        }
      }
      onQueryResponse(queryContext, res);
      if (res case Success(:final response)) {
        if (!customHandleResponse(isRefresh, res)) {
          final dataList = getDataList(response);
          if (dataList == null || dataList.isEmpty) {
            if (endIfNullOrEmpty) isEnd = true;
            if (isRefresh) {
              loadingState.value = Success(dataList);
            } else if (hasFooter) {
              loadingState.refresh();
            }
            return;
          }
          handleListResponse(dataList);
          if (isRefresh) {
            checkIsEnd(dataList.length);
            loadingState.value = Success(dataList);
          } else if (loadingState.value case Success(:final response)) {
            response!.addAll(dataList);
            checkIsEnd(response.length);
            loadingState.refresh();
          }
        }
        page++;
      } else {
        if (isRefresh && !handleError(res is Error ? res.errMsg : null)) {
          loadingState.value = res as Error;
        }
      }
    } catch (error) {
      onQueryFailure(queryContext, error);
      rethrow;
    } finally {
      _currentQueryContext = previousQueryContext;
      isLoading = false;
      final queuedRefresh = _queuedRefresh;
      if (queuedRefresh != null) {
        _queuedRefresh = null;
        if (isClosed) {
          if (!queuedRefresh.isCompleted) queuedRefresh.complete();
        } else {
          page = 1;
          isEnd = false;
          unawaited(_runQueuedRefresh(queuedRefresh));
        }
      }
    }
  }

  Future<void> _runQueuedRefresh(Completer<void> queuedRefresh) async {
    try {
      await queryData();
      if (!queuedRefresh.isCompleted) queuedRefresh.complete();
    } catch (error, stackTrace) {
      if (!queuedRefresh.isCompleted) {
        queuedRefresh.completeError(error, stackTrace);
      }
    }
  }

  @override
  Future<void> onRefresh() {
    page = 1;
    isEnd = false;
    return super.onRefresh();
  }

  @override
  Future<void> onReload() {
    if (isClosed) return Future<void>.value();
    loadingState.value = LoadingState<List<T>?>.loading();
    return super.onReload();
  }
}
