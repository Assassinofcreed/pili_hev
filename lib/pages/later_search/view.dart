import 'dart:async';

import 'package:PiliPlus/models/common/video/source_type.dart';
import 'package:PiliPlus/models_new/later/data.dart';
import 'package:PiliPlus/models_new/later/list.dart';
import 'package:PiliPlus/pages/common/search/common_search_page.dart';
import 'package:PiliPlus/pages/later/controller.dart' show LaterMutationKind;
import 'package:PiliPlus/pages/later/widgets/video_card_h_later.dart';
import 'package:PiliPlus/pages/later_search/controller.dart';
import 'package:PiliPlus/utils/grid.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/request_utils.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/utils/utils.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class LaterSearchPage extends StatefulWidget {
  const LaterSearchPage({super.key});

  @override
  State<LaterSearchPage> createState() => _LaterSearchPageState();
}

class _LaterSearchPageState
    extends CommonSearchPageState<LaterSearchPage, LaterData, LaterItemModel>
    with GridMixin {
  late final enablePlayAll = Pref.enablePlayAll;
  late final String _controllerTag = Utils.generateRandomString(8);

  @override
  late final LaterSearchController controller = Get.put(
    LaterSearchController(),
    tag: _controllerTag,
  );

  @override
  void dispose() {
    Get.delete<LaterSearchController>(tag: _controllerTag);
    super.dispose();
  }

  @override
  Widget wrapScrollableBody(Widget body) => LayoutBuilder(
    builder: (context, constraints) {
      final viewPadding = MediaQuery.viewPaddingOf(context);
      controller.updateGridMetrics(
        crossAxisExtent:
            constraints.maxWidth - viewPadding.left - viewPadding.right,
        leadingInset: 0,
        gridDelegate: gridDelegate,
      );
      return Stack(
        fit: StackFit.expand,
        children: [
          body,
          Obx(
            () => controller.isRefreshing.value
                ? const Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      child: LinearProgressIndicator(minHeight: 2),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      );
    },
  );

  @override
  List<Widget>? get multiSelectActions {
    final btnStyle = TextButton.styleFrom(visualDensity: .compact);
    final textStyle = TextStyle(
      color: ColorScheme.of(context).onSurfaceVariant,
    );
    return [
      TextButton(
        style: btnStyle,
        onPressed: () {
          if (controller.deleteBusy.value) return;
          unawaited(
            RequestUtils.onCopyOrMove<LaterItemModel>(
              context: context,
              isCopy: true,
              ctr: controller,
              mediaId: null,
              mid: controller.mid,
              onOperationStart: controller.beginMutation,
              onSnapshotValid: (items) =>
                  controller.matchesMutationSelection(items) &&
                  items.every((item) => (item.aid ?? 0) > 0),
              onSuccess: (items) => controller.completeSuccessfulMutation(
                kind: LaterMutationKind.copy,
                ids: items.map((item) => item.aid!).toSet(),
              ),
              onOperationEnd: controller.endMutation,
            ),
          );
        },
        child: Text('复制', style: textStyle),
      ),
      TextButton(
        style: btnStyle,
        onPressed: () {
          if (controller.deleteBusy.value) return;
          unawaited(
            RequestUtils.onCopyOrMove<LaterItemModel>(
              context: context,
              isCopy: false,
              ctr: controller,
              mediaId: null,
              mid: controller.mid,
              onOperationStart: controller.beginMutation,
              onSnapshotValid: (items) =>
                  controller.matchesMutationSelection(items) &&
                  items.every((item) => (item.aid ?? 0) > 0),
              onSuccess: (items) => controller.completeSuccessfulMutation(
                kind: LaterMutationKind.move,
                ids: items.map((item) => item.aid!).toSet(),
              ),
              onOperationEnd: controller.endMutation,
            ),
          );
        },
        child: Text('移动', style: textStyle),
      ),
    ];
  }

  @override
  Widget buildList(List<LaterItemModel> list) {
    return SliverGrid.builder(
      gridDelegate: gridDelegate,
      findChildIndexCallback: (key) {
        if (key is ValueKey<int>) {
          final index = list.indexWhere((item) => item.aid == key.value);
          return index < 0 ? null : index;
        }
        return null;
      },
      itemBuilder: (context, index) {
        if (index == list.length - 1) {
          controller.onLoadMore();
        }
        final item = list[index];
        return VideoCardHLater(
          key: item.aid == null
              ? ValueKey<String>('later-${item.bvid ?? index}')
              : ValueKey<int>(item.aid!),
          index: index,
          videoItem: item,
          ctr: controller,
          onViewLater: (cid) {
            PageUtils.toVideoPage(
              bvid: item.bvid,
              cid: cid,
              cover: item.pic,
              title: item.title,
              dimension: item.dimension,
              extraArguments: enablePlayAll
                  ? {
                      'oid': item.aid,
                      'sourceType': SourceType.watchLater,
                      'count': controller.resultCount,
                      'favTitle': '稍后再看',
                      'mediaId': controller.mid,
                      'desc': controller.asc,
                      'isContinuePlaying': index != 0,
                    }
                  : const {'viewLater': true},
            );
          },
        );
      },
      itemCount: list.length,
    );
  }
}
