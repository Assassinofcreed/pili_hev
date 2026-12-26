import 'dart:async';

import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models/common/fav_type.dart';
import 'package:PiliPlus/pages/common/common_controller.dart';
import 'package:PiliPlus/pages/fav/article/controller.dart';
import 'package:PiliPlus/pages/fav/cheese/controller.dart';
import 'package:PiliPlus/pages/fav/note/controller.dart';
import 'package:PiliPlus/pages/fav/pgc/controller.dart';
import 'package:PiliPlus/pages/fav/topic/controller.dart';
import 'package:PiliPlus/pages/fav/video/controller.dart';
import 'package:PiliPlus/utils/extension/programmatic_refresh_ext.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

class FavMainTabController extends GetxController {
  FavTabType _currentTab = FavTabType.video;
  final Map<int, int> _pgcTabIndex = {1: 1, 2: 1};
  bool _noteIsPublish = false;
  Object? _controllerScope;

  void selectScope(Object scope) {
    _controllerScope = scope;
  }

  void selectTab(int index) {
    _currentTab = FavTabType.values[index];
  }

  void selectPgcTab(int type, int index) {
    _pgcTabIndex[type] = index + 1;
  }

  void selectNoteTab(int index) {
    _noteIsPublish = index == 1;
  }

  void refreshCurrent([int retries = 3]) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final action = _currentAction();
      if (action == null) {
        if (retries > 0) {
          unawaited(
            Future<void>.delayed(
              const Duration(milliseconds: 100),
              () => refreshCurrent(retries - 1),
            ),
          );
        }
        return;
      }
      unawaited(action.refresh());
    });
  }

  void toTopCurrent([int retries = 3]) {
    final action = _currentAction();
    if (action == null) {
      if (retries > 0) {
        unawaited(
          Future<void>.delayed(
            const Duration(milliseconds: 100),
            () => toTopCurrent(retries - 1),
          ),
        );
      }
      return;
    }
    action.toTop();
  }

  _FavMainTabAction? _currentAction() {
    try {
      return switch (_currentTab) {
        FavTabType.video => _action(Get.find<FavController>()),
        FavTabType.bangumi => _pgcAction(1),
        FavTabType.cinema => _pgcAction(2),
        FavTabType.article => _action(Get.find<FavArticleController>()),
        FavTabType.note => _action(
          Get.find<FavNoteController>(
            tag: FavNoteController.tagFor(
              _controllerScope!,
              _noteIsPublish,
            ),
          ),
        ),
        FavTabType.topic => _action(Get.find<FavTopicController>()),
        FavTabType.cheese => _action(Get.find<FavCheeseController>()),
      };
    } catch (_) {
      return null;
    }
  }

  _FavMainTabAction _pgcAction(int type) => _action(
    Get.find<FavPgcController>(
      tag: FavPgcController.tagFor(
        _controllerScope!,
        type,
        _pgcTabIndex[type] ?? 1,
      ),
    ),
  );

  _FavMainTabAction _action<R, T>(CommonController<R, T> controller) =>
      _FavMainTabAction(
        refresh: () =>
            controller.isLoading || controller.loadingState.value is Loading
            ? Future<void>.value()
            : controller.showProgrammaticRefresh(),
        toTop: controller.animateToTop,
      );
}

class _FavMainTabAction {
  const _FavMainTabAction({required this.refresh, required this.toTop});

  final Future<void> Function() refresh;
  final VoidCallback toTop;
}
