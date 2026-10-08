import 'package:PiliPlus/common/widgets/flutter/refresh_indicator.dart';
import 'package:PiliPlus/common/widgets/loading_widget/http_error.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/pili_glass.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models/common/later_view_type.dart';
import 'package:PiliPlus/models/common/video/source_type.dart';
import 'package:PiliPlus/models_new/later/list.dart';
import 'package:PiliPlus/pages/later/base_controller.dart';
import 'package:PiliPlus/pages/later/controller.dart';
import 'package:PiliPlus/pages/later/widgets/video_card_h_later.dart';
import 'package:PiliPlus/utils/extension/get_ext.dart';
import 'package:PiliPlus/utils/grid.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class LaterViewChildPage extends StatefulWidget {
  const LaterViewChildPage({
    super.key,
    required this.laterViewType,
    required this.baseController,
    required this.controllerScope,
  });

  final LaterViewType laterViewType;
  final LaterBaseController baseController;
  final String controllerScope;

  @override
  State<LaterViewChildPage> createState() => _LaterViewChildPageState();
}

class _LaterViewChildPageState extends State<LaterViewChildPage>
    with AutomaticKeepAliveClientMixin, GridMixin {
  late final LaterController _laterController;
  late final LaterBaseController _baseCtr;

  @override
  void initState() {
    super.initState();
    _baseCtr = widget.baseController;
    _laterController = Get.putOrFind(
      () => LaterController(
        widget.laterViewType,
        baseCtr: _baseCtr,
        scope: widget.controllerScope,
      ),
      tag: LaterController.tagFor(
        widget.controllerScope,
        widget.laterViewType,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final scrollPadding = MainChromeInsets.resolveScrollPadding(
          context,
          current: EdgeInsets.only(
            top: 7,
            bottom: MediaQuery.viewPaddingOf(context).bottom + 85,
          ),
          liquidMinimum: const EdgeInsets.only(top: 7, bottom: 16),
        );
        _laterController.updateGridMetrics(
          crossAxisExtent: constraints.maxWidth,
          leadingInset: scrollPadding.top,
          gridDelegate: gridDelegate,
        );
        return Stack(
          fit: StackFit.expand,
          children: [
            refreshIndicator(
              key: _laterController.refreshKey,
              onRefresh: _laterController.onRefresh,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                controller: _laterController.scrollController,
                slivers: [
                  SliverPadding(
                    padding: scrollPadding,
                    sliver: Obx(
                      () => _buildBody(_laterController.loadingState.value),
                    ),
                  ),
                ],
              ),
            ),
            Obx(
              () => _laterController.isRefreshing.value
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
  }

  Widget _buildBody(LoadingState<List<LaterItemModel>?> loadingState) {
    return switch (loadingState) {
      Loading() => gridSkeleton,
      Success(:final response) =>
        response != null && response.isNotEmpty
            ? SliverGrid.builder(
                gridDelegate: gridDelegate,
                findChildIndexCallback: (key) {
                  if (key is ValueKey<int>) {
                    final index = response.indexWhere(
                      (item) => item.aid == key.value,
                    );
                    return index < 0 ? null : index;
                  }
                  return null;
                },
                itemBuilder: (context, index) {
                  if (index == response.length - 1) {
                    _laterController.onLoadMore();
                  }
                  final videoItem = response[index];
                  return VideoCardHLater(
                    key: videoItem.aid == null
                        ? ValueKey<String>('later-${videoItem.bvid ?? index}')
                        : ValueKey<int>(videoItem.aid!),
                    index: index,
                    videoItem: videoItem,
                    ctr: _laterController,
                    onViewLater: (cid) {
                      PageUtils.toVideoPage(
                        bvid: videoItem.bvid,
                        cid: cid,
                        cover: videoItem.pic,
                        title: videoItem.title,
                        dimension: videoItem.dimension,
                        extraArguments: _baseCtr.isPlayAll.value
                            ? {
                                'oid': videoItem.aid,
                                'sourceType': SourceType.watchLater,
                                'count': _laterController
                                    .baseCtr
                                    .counts[LaterViewType.all.index],
                                'favTitle': '稍后再看',
                                'mediaId': _laterController.mid,
                                'desc': _laterController.asc.value,
                                'isContinuePlaying': index != 0,
                              }
                            : const {'viewLater': true},
                      );
                    },
                  );
                },
                itemCount: response.length,
              )
            : HttpError(onReload: _laterController.onReload),
      Error(:final errMsg) => HttpError(
        errMsg: errMsg,
        onReload: _laterController.onReload,
      ),
    };
  }

  @override
  bool get wantKeepAlive => true;
}
