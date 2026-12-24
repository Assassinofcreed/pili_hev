import 'package:PiliPlus/models/common/later_view_type.dart';
import 'package:PiliPlus/models_new/later/list.dart';
import 'package:PiliPlus/pages/later/base_controller.dart';
import 'package:PiliPlus/pages/later/controller.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('controllers in one page share the page-owned selection state', () {
    final baseController = LaterBaseController();
    final allController = LaterController(
      LaterViewType.all,
      baseCtr: baseController,
      scope: 'page-a',
    );
    final unfinishedController = LaterController(
      LaterViewType.unfinished,
      baseCtr: baseController,
      scope: 'page-a',
    );
    addTearDown(allController.onClose);
    addTearDown(unfinishedController.onClose);

    final items = [LaterItemModel(aid: 1), LaterItemModel(aid: 2)];
    allController.loadingState.value = Success(items);
    unfinishedController.loadingState.value = Success([
      LaterItemModel(aid: 3),
    ]);
    allController.enableMultiSelect.value = true;
    allController.handleSelect(checked: true);

    expect(unfinishedController.enableMultiSelect.value, isTrue);
    expect(unfinishedController.rxCount.value, 2);
    expect(allController.checkedCount, 2);
    expect(unfinishedController.checkedCount, 0);
  });

  test(
    'separate pages cannot overwrite each other selection state or tags',
    () {
      final firstBaseController = LaterBaseController();
      final secondBaseController = LaterBaseController();
      final firstController = LaterController(
        LaterViewType.all,
        baseCtr: firstBaseController,
        scope: 'page-a',
      );
      final secondController = LaterController(
        LaterViewType.all,
        baseCtr: secondBaseController,
        scope: 'page-b',
      );
      addTearDown(firstController.onClose);
      addTearDown(secondController.onClose);

      firstController.enableMultiSelect.value = true;
      firstController.rxCount.value = 1;

      expect(secondController.enableMultiSelect.value, isFalse);
      expect(secondController.checkedCount, 0);
      expect(
        LaterController.tagFor('page-a', LaterViewType.all),
        isNot(LaterController.tagFor('page-b', LaterViewType.all)),
      );
    },
  );
}
