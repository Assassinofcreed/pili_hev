import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models_new/fav/fav_detail/media.dart';
import 'package:PiliPlus/models_new/history/data.dart';
import 'package:PiliPlus/models_new/history/history.dart';
import 'package:PiliPlus/models_new/history/list.dart';
import 'package:PiliPlus/pages/common/multi_select/base.dart';
import 'package:PiliPlus/pages/common/search/common_search_controller.dart';
import 'package:PiliPlus/pages/fav_search/controller.dart';
import 'package:flutter_test/flutter_test.dart';

class _HistorySearchProbe
    extends CommonSearchController<HistoryData, HistoryItemModel>
    with CommonMultiSelectMixin<HistoryItemModel>, DeleteItemMixin {
  @override
  Future<LoadingState<HistoryData>> customGetData() async =>
      const Error('unused');

  @override
  List<HistoryItemModel>? getDataList(HistoryData response) => response.list;

  @override
  void onRemove() {}
}

void main() {
  test(
    'history search count mirrors checked rows and tolerates loading errors',
    () {
      final controller = _HistorySearchProbe();
      addTearDown(controller.onClose);
      final first = HistoryItemModel(history: History(), kid: 1);
      final second = HistoryItemModel(history: History(), kid: 2);
      controller.loadingState.value = Success<List<HistoryItemModel>?>([
        first,
        second,
      ]);
      controller.rxCount.value = 9;
      controller.enableMultiSelect.value = true;

      controller.onSelect(first);
      expect(controller.checkedCount, 1);
      expect(controller.rxCount.value, 1);

      controller.loadingState.value = const Error('offline');
      expect(controller.allChecked, isEmpty);
      expect(controller.checkedCount, 0);
      controller.handleSelect();
      expect(controller.rxCount.value, 0);
      expect(controller.enableMultiSelect.value, isFalse);
    },
  );

  test('favorite search count mirrors checked rows and safely selects all', () {
    final controller = FavSearchController();
    addTearDown(controller.onClose);
    final first = FavDetailItemModel(id: 1);
    final second = FavDetailItemModel(id: 2);
    controller.loadingState.value = Success<List<FavDetailItemModel>?>([
      first,
      second,
    ]);
    controller.rxCount.value = 4;
    controller.enableMultiSelect.value = true;

    controller.handleSelect(checked: true);

    expect(controller.checkedCount, 2);
    expect(controller.rxCount.value, 2);
    expect(controller.allChecked.toSet(), {first, second});
  });
}
