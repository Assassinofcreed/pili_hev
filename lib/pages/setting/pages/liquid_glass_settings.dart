import 'package:PiliPlus/common/widgets/liquid_glass/pili_glass.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/common/widgets/scroll_behavior.dart'
    show NoOverscrollIndicator;
import 'package:PiliPlus/models/common/liquid_glass_settings.dart';
import 'package:PiliPlus/utils/extension/get_ext.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class LiquidGlassSettingsPage extends StatefulWidget {
  const LiquidGlassSettingsPage({super.key});

  @override
  State<LiquidGlassSettingsPage> createState() =>
      _LiquidGlassSettingsPageState();
}

class _LiquidGlassSettingsPageState extends State<LiquidGlassSettingsPage> {
  late LiquidGlassSettings _settings;
  late LiquidGlassPreset _preset;

  @override
  void initState() {
    super.initState();
    _settings = Pref.liquidGlassSettings;
    _preset = Pref.liquidGlassPreset;
  }

  Map<String, Object> _storageValues() => {
    SettingBoxKey.liquidGlassPreset: _preset.storageValue,
    SettingBoxKey.liquidGlassRefractionHeight: _settings.refractionHeight,
    SettingBoxKey.liquidGlassRefractionAmount: _settings.refractionAmount,
    SettingBoxKey.liquidGlassBlurRadius: _settings.blurRadius,
    SettingBoxKey.liquidGlassTintOpacity: _settings.tintOpacity,
    SettingBoxKey.liquidGlassSaturation: _settings.saturation,
    SettingBoxKey.liquidGlassChromaticAberration: _settings.chromaticAberration,
    SettingBoxKey.liquidGlassDepthEffect: _settings.depthEffect,
  };

  Future<void> _persist() async {
    await GStorage.setting.putAll(_storageValues());
    Get.updateMyAppTheme();
  }

  void _updateLocal(LiquidGlassSettings value) {
    setState(() {
      _settings = value;
      _preset = value.matchingPreset;
    });
  }

  Future<void> _updateAndPersist(LiquidGlassSettings value) async {
    _updateLocal(value);
    await _persist();
  }

  Future<void> _selectPreset(LiquidGlassPreset preset) async {
    setState(() {
      _preset = preset;
      _settings = preset.settings ?? _settings;
    });
    await _persist();
  }

  @override
  Widget build(BuildContext context) {
    final useLiquidGlass = PiliGlass.enabled;
    final topClearance = useLiquidGlass
        ? PiliGlass.appBarClearance(context)
        : 0.0;
    final viewPadding = MediaQuery.viewPaddingOf(context);

    return SimpleScaffold(
      extendBodyBehindAppBar: useLiquidGlass,
      appBar: const PiliGlassAppBar(
        title: Text('液态玻璃设置'),
      ),
      body: MainChromeInsets(
        insets: MainChromeInsets.merge(
          MainChromeInsets.of(context),
          EdgeInsets.only(top: topClearance),
        ),
        child: ScrollConfiguration(
          behavior: const NoOverscrollIndicator(),
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              12,
              topClearance + 8,
              12,
              viewPadding.bottom + 28,
            ),
          children: [
            _buildPreview(context),
            const SizedBox(height: 16),
            _buildPresets(context),
            const SizedBox(height: 12),
            _SectionCard(
              title: '光学参数',
              children: [
                _SliderSetting(
                  title: '折射宽度',
                  description: '控制玻璃边缘参与折射的厚度',
                  valueText: '${_settings.refractionHeight.round()} dp',
                  value: _settings.refractionHeight,
                  min: LiquidGlassSettings.minRefractionHeight,
                  max: LiquidGlassSettings.maxRefractionHeight,
                  divisions: 28,
                  onChanged: (value) => _updateLocal(
                    _settings.copyWith(refractionHeight: value),
                  ),
                  onChangeEnd: (_) => _persist(),
                  onReset:
                      _settings.refractionHeight ==
                          LiquidGlassSettings.official.refractionHeight
                      ? null
                      : () => _updateAndPersist(
                          _settings.copyWith(
                            refractionHeight:
                                LiquidGlassSettings.official.refractionHeight,
                          ),
                        ),
                ),
                _SliderSetting(
                  title: '折射强度',
                  description: '控制背景在玻璃边缘的位移幅度',
                  valueText: _settings.refractionAmount.toStringAsFixed(0),
                  value: _settings.refractionAmount,
                  min: LiquidGlassSettings.minRefractionAmount,
                  max: LiquidGlassSettings.maxRefractionAmount,
                  divisions: 36,
                  onChanged: (value) => _updateLocal(
                    _settings.copyWith(refractionAmount: value),
                  ),
                  onChangeEnd: (_) => _persist(),
                  onReset:
                      _settings.refractionAmount ==
                          LiquidGlassSettings.official.refractionAmount
                      ? null
                      : () => _updateAndPersist(
                          _settings.copyWith(
                            refractionAmount:
                                LiquidGlassSettings.official.refractionAmount,
                          ),
                        ),
                ),
                _SliderSetting(
                  title: '模糊程度',
                  description: '主面板模糊半径；小型控件按比例缩放',
                  valueText: _settings.blurRadius.toStringAsFixed(1),
                  value: _settings.blurRadius,
                  min: LiquidGlassSettings.minBlurRadius,
                  max: LiquidGlassSettings.maxBlurRadius,
                  divisions: 32,
                  onChanged: (value) =>
                      _updateLocal(_settings.copyWith(blurRadius: value)),
                  onChangeEnd: (_) => _persist(),
                  onReset:
                      _settings.blurRadius ==
                          LiquidGlassSettings.official.blurRadius
                      ? null
                      : () => _updateAndPersist(
                          _settings.copyWith(
                            blurRadius: LiquidGlassSettings.official.blurRadius,
                          ),
                        ),
                ),
                _SliderSetting(
                  title: '玻璃着色',
                  description: '数值越高越不透明，0% 为完全清透',
                  valueText: '${(_settings.tintOpacity * 100).round()}%',
                  value: _settings.tintOpacity,
                  min: LiquidGlassSettings.minTintOpacity,
                  max: LiquidGlassSettings.maxTintOpacity,
                  divisions: 30,
                  onChanged: (value) =>
                      _updateLocal(_settings.copyWith(tintOpacity: value)),
                  onChangeEnd: (_) => _persist(),
                  onReset:
                      _settings.tintOpacity ==
                          LiquidGlassSettings.official.tintOpacity
                      ? null
                      : () => _updateAndPersist(
                          _settings.copyWith(
                            tintOpacity:
                                LiquidGlassSettings.official.tintOpacity,
                          ),
                        ),
                ),
                _SliderSetting(
                  title: '色彩鲜艳度',
                  description: '1.0 为原始色彩，Kyant vibrancy 为 1.5',
                  valueText: '${_settings.saturation.toStringAsFixed(2)}×',
                  value: _settings.saturation,
                  min: LiquidGlassSettings.minSaturation,
                  max: LiquidGlassSettings.maxSaturation,
                  divisions: 16,
                  onChanged: (value) =>
                      _updateLocal(_settings.copyWith(saturation: value)),
                  onChangeEnd: (_) => _persist(),
                  onReset:
                      _settings.saturation ==
                          LiquidGlassSettings.official.saturation
                      ? null
                      : () => _updateAndPersist(
                          _settings.copyWith(
                            saturation: LiquidGlassSettings.official.saturation,
                          ),
                        ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _SectionCard(
              title: '高级效果',
              children: [
                _SwitchSetting(
                  title: '边缘色散',
                  description: '为玻璃边缘与运动选中胶囊加入光谱色散',
                  value: _settings.chromaticAberration,
                  onChanged: (value) => _updateAndPersist(
                    _settings.copyWith(chromaticAberration: value),
                  ),
                  onReset:
                      _settings.chromaticAberration ==
                          LiquidGlassSettings.official.chromaticAberration
                      ? null
                      : () => _updateAndPersist(
                          _settings.copyWith(
                            chromaticAberration: LiquidGlassSettings
                                .official
                                .chromaticAberration,
                          ),
                        ),
                ),
                _SwitchSetting(
                  title: '立体折射',
                  description: '加入朝向中心的径向法线，凸透镜感更强',
                  value: _settings.depthEffect,
                  onChanged: (value) => _updateAndPersist(
                    _settings.copyWith(depthEffect: value),
                  ),
                  onReset:
                      _settings.depthEffect ==
                          LiquidGlassSettings.official.depthEffect
                      ? null
                      : () => _updateAndPersist(
                          _settings.copyWith(
                            depthEffect:
                                LiquidGlassSettings.official.depthEffect,
                          ),
                        ),
                ),
              ],
            ),
          ],
          ),
        ),
      ),
    );
  }

  Widget _buildPreview(BuildContext context) {
    final colors = ColorScheme.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: SizedBox(
        height: 148,
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    colors.primary,
                    colors.tertiary,
                    colors.secondaryContainer,
                  ],
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    right: -18,
                    top: -18,
                    child: Container(
                      width: 112,
                      height: 112,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.onPrimary.withValues(alpha: 0.22),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 36,
                    bottom: -26,
                    child: Container(
                      width: 120,
                      height: 84,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        color: colors.primaryContainer.withValues(alpha: 0.55),
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.all(14),
                    child: Text(
                      'LIQUID  GLASS\nPiliPlus  2.2',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 23,
                        letterSpacing: 2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Center(
              child: PiliGlassNavigationSurface(
                forceEnabled: true,
                materialSettings: _settings,
                radius: 32,
                child: const SizedBox(
                  width: 260,
                  height: 64,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      Icon(Icons.home_rounded),
                      Icon(Icons.blur_on_rounded),
                      Icon(Icons.person_rounded),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPresets(BuildContext context) {
    final theme = Theme.of(context);
    final description = switch (_preset) {
      LiquidGlassPreset.official => 'Kyant 官方底栏示例的完整材质参数',
      LiquidGlassPreset.clear => '降低模糊、着色和折射，适合文字密集页面',
      LiquidGlassPreset.strong => '最大折射并启用立体效果，适合高对比背景',
      LiquidGlassPreset.custom => '当前包含手动调整的参数',
    };
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('预设', style: theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: LiquidGlassPreset.values
                  .map(
                    (preset) => ChoiceChip(
                      label: Text(preset.label),
                      selected: _preset == preset,
                      onSelected: (_) => _selectPreset(preset),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 10),
            Text(
              description,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          ...children,
        ],
      ),
    );
  }
}

class _SliderSetting extends StatelessWidget {
  const _SliderSetting({
    required this.title,
    required this.description,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
    required this.onChangeEnd,
    required this.onReset,
  });

  final String title;
  final String description;
  final String valueText;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
      child: Column(
        children: [
          ListTile(
            title: Text(title),
            subtitle: Text(description),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  valueText,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
                TextButton(onPressed: onReset, child: const Text('Reset')),
              ],
            ),
          ),
          Slider(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            label: valueText,
            onChanged: onChanged,
            onChangeEnd: onChangeEnd,
          ),
        ],
      ),
    );
  }
}

class _SwitchSetting extends StatelessWidget {
  const _SwitchSetting({
    required this.title,
    required this.description,
    required this.value,
    required this.onChanged,
    required this.onReset,
  });

  final String title;
  final String description;
  final bool value;
  final ValueChanged<bool> onChanged;
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(title),
      subtitle: Text(description),
      onTap: () => onChanged(!value),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextButton(onPressed: onReset, child: const Text('Reset')),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
