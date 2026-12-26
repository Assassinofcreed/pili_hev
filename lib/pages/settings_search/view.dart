import 'package:PiliPlus/common/widgets/flutter/list_tile.dart';
import 'package:PiliPlus/common/widgets/loading_widget/http_error.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/common/widgets/view_insets_safe_area.dart';
import 'package:PiliPlus/common/widgets/view_sliver_safe_area.dart';
import 'package:PiliPlus/models/common/setting_type.dart';
import 'package:PiliPlus/pages/search/controller.dart' show DebounceStreamState;
import 'package:PiliPlus/utils/grid.dart';
import 'package:PiliPlus/utils/waterfall.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart' hide ListTile;

const _searchableSettingTypes = <SettingType>[
  SettingType.extraSetting,
  SettingType.privacySetting,
  SettingType.recommendSetting,
  SettingType.videoSetting,
  SettingType.playSetting,
  SettingType.styleSetting,
  SettingType.dmSetting,
  SettingType.dynSetting,
  SettingType.replySetting,
];

@immutable
class SettingsSearchResult {
  const SettingsSearchResult({
    required this.settingType,
    required this.itemIndex,
    required this.title,
    this.subtitle,
  });

  final SettingType settingType;
  final int itemIndex;
  final String title;
  final String? subtitle;
}

List<SettingsSearchResult> buildSettingsSearchIndex() => [
  for (final settingType in _searchableSettingTypes)
    for (final (itemIndex, item) in settingType.settings.indexed)
      SettingsSearchResult(
        settingType: settingType,
        itemIndex: itemIndex,
        title: item.effectiveTitle,
        subtitle: item.effectiveSubtitle,
      ),
];

List<SettingsSearchResult> filterSettingsSearchResults(
  Iterable<SettingsSearchResult> settings,
  String value,
) {
  if (value.isEmpty) return const [];

  final query = value.toLowerCase();
  return settings
      .where(
        (item) =>
            item.title.toLowerCase().contains(query) ||
            item.subtitle?.toLowerCase().contains(query) == true,
      )
      .toList();
}

class SettingsSearchResultTile extends StatelessWidget {
  const SettingsSearchResultTile({
    super.key,
    required this.result,
    required this.onTap,
  });

  final SettingsSearchResult result;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      onTap: onTap,
      title: Text(result.title, style: theme.textTheme.titleMedium),
      subtitle: result.subtitle == null
          ? null
          : Text(
              result.subtitle!,
              style: theme.textTheme.labelMedium!.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
    );
  }
}

class SettingsSearchPage extends StatefulWidget {
  const SettingsSearchPage({super.key});

  @override
  State<SettingsSearchPage> createState() => _SettingsSearchPageState();
}

class _SettingsSearchPageState
    extends DebounceStreamState<SettingsSearchPage, String> {
  final _textEditingController = TextEditingController();
  final RxList<SettingsSearchResult> _list = <SettingsSearchResult>[].obs;
  late final List<SettingsSearchResult> _settings = buildSettingsSearchIndex();

  @override
  void onValueChanged(String value) {
    _list.value = filterSettingsSearchResults(_settings, value);
  }

  @override
  void dispose() {
    _textEditingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SimpleScaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            onPressed: () {
              if (_textEditingController.text.isNotEmpty) {
                _textEditingController.clear();
                _list.clear();
              } else {
                Get.back();
              }
            },
            icon: const Icon(Icons.clear),
          ),
          const SizedBox(width: 10),
        ],
        title: TextField(
          autofocus: true,
          controller: _textEditingController,
          textAlignVertical: TextAlignVertical.center,
          onChanged: ctr!.add,
          decoration: const InputDecoration(
            isDense: true,
            hintText: '搜索',
            visualDensity: .standard,
            border: InputBorder.none,
          ),
        ),
      ),
      body: ViewInsetsSafeArea(
        child: CustomScrollView(
          slivers: [
            ViewSliverSafeArea.all(
              sliver: Obx(
                () => _list.isEmpty
                    ? const HttpError()
                    : SliverMasonryGrid(
                        gridDelegate: gridDelegate,
                        delegate: SliverChildBuilderDelegate(
                          (_, index) {
                            final result = _list[index];
                            return SettingsSearchResultTile(
                              result: result,
                              onTap: () => Get.back(result: result),
                            );
                          },
                          childCount: _list.length,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  late final gridDelegate = SliverSimpleGridDelegateWithMaxCrossAxisExtent_(
    maxCrossAxisExtent: Grid.smallCardWidth * 2,
  );
}
