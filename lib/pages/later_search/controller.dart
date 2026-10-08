import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/user.dart';
import 'package:PiliPlus/models/common/later_view_type.dart';
import 'package:PiliPlus/models_new/later/data.dart';
import 'package:PiliPlus/models_new/later/list.dart';
import 'package:PiliPlus/pages/common/multi_select/base.dart';
import 'package:PiliPlus/pages/common/search/common_search_controller.dart';
import 'package:PiliPlus/pages/later/base_controller.dart';
import 'package:PiliPlus/pages/later/controller.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:get/get.dart';

class LaterSearchController
    extends CommonSearchController<LaterData, LaterItemModel>
    with
        CommonMultiSelectMixin<LaterItemModel>,
        DeleteItemMixin,
        BaseLaterController {
  dynamic mid;
  dynamic count;
  String? controllerScope;
  int viewed = 0;
  bool asc = false;
  String committedKeyword = '';
  int resultCount = 0;

  LaterBaseController? _lockedParentBase;

  @override
  void onInit() {
    final args = Get.arguments;
    mid = args['mid'];
    count = args['count'];
    controllerScope = args['controllerScope'] as String?;
    viewed = args['viewed'] as int? ?? 0;
    asc = args['asc'] as bool? ?? false;
    super.onInit();
  }

  List<LaterController> _loadedParentControllers() {
    final scope = controllerScope;
    if (scope == null || scope.isEmpty) return const [];
    final controllers = <LaterController>[];
    for (final type in LaterViewType.values) {
      final tag = LaterController.tagFor(scope, type);
      if (!Get.isRegistered<LaterController>(tag: tag)) continue;
      final controller = Get.find<LaterController>(tag: tag);
      if (!controller.isClosed) controllers.add(controller);
    }
    return controllers;
  }

  @override
  List<BaseLaterController> get mutationRefreshTargets => [
    this,
    ..._loadedParentControllers(),
  ];

  @override
  Object? get laterAccountKey {
    try {
      return Accounts.main.mid;
    } on Object {
      return mid;
    }
  }

  @override
  LaterListQueryParameters captureLaterQueryParameters(int page) =>
      LaterListQueryParameters(
        page: page,
        viewed: viewed,
        asc: asc,
        accountKey: laterAccountKey,
        keyword: committedKeyword,
      );

  @override
  bool beginMutation() {
    if (deleteBusy.value) return false;
    final parentBase = _loadedParentControllers().firstOrNull?.baseCtr;
    if (parentBase?.deleteBusy.value == true) return false;
    if (!super.beginMutation()) return false;
    if (parentBase != null) {
      parentBase.deleteBusy.value = true;
      _lockedParentBase = parentBase;
    }
    return true;
  }

  @override
  void endMutation() {
    super.endMutation();
    _lockedParentBase?.deleteBusy.value = false;
    _lockedParentBase = null;
  }

  @override
  void clearSearch() {
    if (deleteBusy.value) return;
    cancelLaterRefreshForFilterChange();
    committedKeyword = '';
    resultCount = 0;
    super.clearSearch();
  }

  @override
  Future<void> onRefresh() {
    if (deleteBusy.value) return Future<void>.value();
    final keyword = editController.text;
    if (keyword.isEmpty) return Future<void>.value();
    if (keyword != committedKeyword) cancelLaterRefreshForFilterChange();
    committedKeyword = keyword;
    return super.onRefresh();
  }

  @override
  Future<void> onReload() {
    if (deleteBusy.value || isClosed || committedKeyword.isEmpty) {
      return Future<void>.value();
    }
    handleSelect(checked: false);
    return super.onReload();
  }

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
  List<LaterItemModel>? getDataList(LaterData response) {
    resultCount = response.count ?? 0;
    return response.list;
  }

  @override
  void updateLaterCount(int count) {
    resultCount = count;
  }

  @override
  Object? captureMutationRefreshMetadata() => (
    parentCount: count,
    searchResultCount: resultCount,
  );

  @override
  void restoreMutationRefreshMetadata(Object? metadata) {
    if (metadata case (
      parentCount: final parentCount,
      searchResultCount: final int searchResultCount,
    )) {
      count = parentCount;
      resultCount = searchResultCount;
    }
  }

  @override
  void afterMutationRefresh() {
    final parent = _loadedParentControllers().firstOrNull;
    if (parent != null) {
      count = parent.baseCtr.counts[LaterViewType.all.index];
    }
  }
}
