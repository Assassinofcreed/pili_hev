import 'package:PiliPlus/pages/fav/note/controller.dart';
import 'package:PiliPlus/pages/fav/pgc/controller.dart';
import 'package:PiliPlus/pages/history/base_controller.dart';
import 'package:PiliPlus/pages/history/controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('history selection state is shared only inside one page scope', () {
    final firstPage = HistoryBaseController();
    final secondPage = HistoryBaseController();

    firstPage.enableMultiSelect.value = true;
    firstPage.checkedCount.value = 3;

    expect(firstPage.enableMultiSelect.value, isTrue);
    expect(firstPage.checkedCount.value, 3);
    expect(secondPage.enableMultiSelect.value, isFalse);
    expect(secondPage.checkedCount.value, 0);
    expect(
      HistoryController.tagFor('page-a', null),
      isNot(HistoryController.tagFor('page-b', null)),
    );
  });

  test('favorite multi-select controllers are tagged by page scope', () {
    expect(
      FavPgcController.tagFor('page-a', 1, 2),
      isNot(FavPgcController.tagFor('page-b', 1, 2)),
    );
    expect(
      FavNoteController.tagFor('page-a', false),
      isNot(FavNoteController.tagFor('page-b', false)),
    );
  });
}
