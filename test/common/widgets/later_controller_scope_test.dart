import 'package:PiliPlus/models/common/later_view_type.dart';
import 'package:PiliPlus/pages/later/base_controller.dart';
import 'package:PiliPlus/pages/later/controller.dart';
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

    allController.enableMultiSelect.value = true;
    allController.rxCount.value = 2;

    expect(unfinishedController.enableMultiSelect.value, isTrue);
    expect(unfinishedController.checkedCount, 2);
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
