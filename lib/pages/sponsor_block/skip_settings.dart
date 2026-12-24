import 'package:PiliPlus/http/sponsor_block.dart';
import 'package:PiliPlus/http/sponsor_block_label.dart';
import 'package:PiliPlus/pages/sponsor_block/skip_options.dart';
import 'package:PiliPlus/utils/accounts/account_manager/account_mgr.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:material_ui/material_ui.dart';

Future<bool> editUploader(
  BuildContext context,
  SkipOptions options, [
  String? id,
]) async {
  var uid = id ?? '';
  var seconds = options.intro(id) > 0
      ? (options.intro(id) / 1000).toString()
      : '';
  var exempt = options.exempt(id);
  String? error;
  final rules = options.uploaders;
  return await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, refresh) => AlertDialog(
            title: const Text('UP 主跳过规则'),
            scrollable: true,
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  initialValue: uid,
                  enabled: id == null,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'UP 主 UID'),
                  onChanged: (v) => uid = v.trim(),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('加入白名单'),
                  subtitle: const Text('不自动处理此 UP 主的片段'),
                  value: exempt,
                  onChanged: (v) => refresh(() => exempt = v),
                ),
                if (!exempt)
                  TextFormField(
                    initialValue: seconds,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: '固定跳过片头（秒）'),
                    onChanged: (v) => seconds = v,
                  ),
                if (error != null)
                  Text(
                    error!,
                    style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                  ),
              ],
            ),
            actions: [
              if (rules.containsKey(id))
                TextButton(
                  onPressed: () {
                    rules.remove(id);
                    options.data['uploaders'] = rules;
                    Navigator.pop(ctx, true);
                  },
                  child: const Text('删除'),
                ),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () {
                  final n = double.tryParse(seconds) ?? 0;
                  if (!RegExp(r'^[1-9]\d*$').hasMatch(uid) ||
                      !exempt && !(n > 0 && n <= 86400)) {
                    refresh(() => error = '请输入有效的 UID 和片头秒数');
                    return;
                  }
                  rules[uid] = exempt ? -1 : n;
                  options.data['uploaders'] = rules;
                  Navigator.pop(ctx, true);
                },
                child: const Text('保存'),
              ),
            ],
          ),
        ),
      ) ??
      false;
}

class SkipSettings extends StatefulWidget {
  const SkipSettings({super.key});
  @override
  State<SkipSettings> createState() => _SkipSettingsState();
}

class _SkipSettingsState extends State<SkipSettings> {
  final opt = SkipOptions.read();
  bool _importing = false;

  String _normalizeServer(String url) =>
      url.trim().replaceFirst(RegExp(r'/+$'), '');

  void save() {
    opt.save();
    if (mounted) setState(() {});
  }

  Future<void> _importRecommendedNodes() async {
    if (_importing) return;
    setState(() => _importing = true);
    try {
      final nodes = await SponsorBlock.fetchRecommendedNodes();
      if (!mounted) return;
      if (nodes.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('未获取到推荐节点')),
        );
        return;
      }
      final primary = _normalizeServer(Pref.blockServer);
      final existing = opt.mirrors.map(_normalizeServer).toSet();
      final next = [...opt.mirrors];
      var added = 0;
      for (final node in nodes) {
        final url = _normalizeServer(node.url);
        if (url.isEmpty || url == primary || !existing.add(url)) continue;
        next.add(url);
        added++;
      }
      if (added > 0) {
        opt.data['mirrors'] = next;
        await opt.save();
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(added > 0 ? '已导入 $added 个推荐节点' : '没有新的推荐节点可导入'),
        ),
      );
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _promoteToPrimary(String url) async {
    final target = _normalizeServer(url);
    if (target.isEmpty) return;
    final oldPrimary = _normalizeServer(Pref.blockServer);
    await GStorage.setting.put(SettingBoxKey.blockServer, target);
    AccountManager.blockServer = target;
    final next = opt.mirrors
        .map(_normalizeServer)
        .where((m) => m.isNotEmpty && m != target)
        .toSet();
    if (oldPrimary.isNotEmpty && oldPrimary != target) {
      next.add(oldPrimary);
    }
    opt.data['mirrors'] = next.toList();
    await opt.save();
    SponsorBlockLabelService.instance.clear();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('已将 $target 设为主站')),
    );
  }

  Widget toggle(String key, String label) => SwitchListTile(
    title: Text(label),
    value: opt.enabled(key),
    onChanged: (v) {
      opt.data[key] = v;
      save();
    },
  );
  Widget number(
    String key,
    String label,
    double fallback,
    double min,
    double max,
    int divisions,
  ) {
    final v = opt.number(key, fallback).clamp(min, max);
    return ListTile(
      title: Text(
        '$label  ${v.toStringAsFixed(2).replaceFirst(RegExp(r"\.?0+$"), "")}',
      ),
      subtitle: Slider(
        value: v,
        min: min,
        max: max,
        divisions: divisions,
        onChanged: (n) {
          setState(() => opt.data[key] = n);
        },
        onChangeEnd: (_) => save(),
      ),
    );
  }

  Future<void> editText(bool mirror) async {
    var value = mirror ? '' : opt.pattern;
    String? error;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => AlertDialog(
          title: Text(mirror ? '添加备用节点' : '相对跳转正则'),
          content: TextFormField(
            initialValue: value,
            onChanged: (v) => value = v.trim(),
            maxLines: 3,
            decoration: InputDecoration(
              hintText: mirror ? 'https://…' : '留空恢复默认',
              helperText: mirror ? '只用于读取片段与标签' : '第一捕获组为次数，每次 5 秒，末尾为「秒」时按秒计算',
              helperMaxLines: 3,
              errorText: error,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () {
                if (mirror) {
                  final uri = Uri.tryParse(value);
                  if (uri == null ||
                      !['https', 'http'].contains(uri.scheme) ||
                      uri.host.isEmpty ||
                      uri.userInfo.isNotEmpty ||
                      uri.hasQuery ||
                      uri.hasFragment) {
                    refresh(() => error = '地址无效');
                    return;
                  }
                  opt.data['mirrors'] = {
                    ...opt.mirrors,
                    value.replaceFirst(RegExp(r'/+$'), ''),
                  }.toList();
                } else {
                  if (value.isEmpty) value = SkipOptions.defaultPattern;
                  try {
                    if (value.length > 200 || !value.contains('(')) {
                      throw const FormatException();
                    }
                    RegExp(value);
                  } on FormatException {
                    refresh(() => error = '请输入带数字捕获组的有效表达式');
                    return;
                  }
                  opt.data['pattern'] = value;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
    if (accepted == true) save();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('跳过与提醒')),
    body: ListView(
      children: [
        toggle('speed', '以倍速播放代替跳过'),
        if (opt.enabled('speed')) number('rate', '播放倍速', 2, 1.25, 4, 11),
        toggle('seek', '拖入片段后自动处理'),
        toggle('effective', '显示扣除跳过片段后的时长'),
        const Divider(),
        toggle('advance', '提前提醒'),
        if (opt.enabled('advance')) number('lead', '提前秒数', 3, 1, 10, 9),
        toggle('sound', '跳过时播放系统提示音'),
        toggle('compact', '精简提醒（隐藏投票按钮）'),
        number('seconds', '提醒秒数', 4, 2, 15, 13),
        number('opacity', '提醒不透明度', 0.9, 0.3, 1, 14),
        const Divider(),
        ListTile(
          title: const Text('UP 主规则'),
          trailing: const Icon(Icons.add),
          onTap: () async {
            if (await editUploader(context, opt)) save();
          },
        ),
        for (final item in opt.uploaders.entries)
          ListTile(
            title: Text('UID ${item.key}'),
            subtitle: Text(item.value == -1 ? '白名单' : '跳过片头 ${item.value} 秒'),
            onTap: () async {
              if (await editUploader(context, opt, item.key)) save();
            },
          ),
        const Divider(),
        toggle('dm', '弹幕空降'),
        if (opt.enabled('dm')) ...[
          toggle('tap', '点按时间弹幕直接跳转'),
          toggle('auto', '自动跳转到弹幕指定位置'),
          ListTile(
            title: const Text('相对跳转正则'),
            subtitle: Text(opt.pattern),
            onTap: () => editText(false),
          ),
        ],
        const Divider(),
        ListTile(
          title: const Text('备用节点'),
          subtitle: Text('主站：${Pref.blockServer}\n主节点读取失败时按顺序尝试，点击地址测试连接'),
          trailing: IconButton(
            tooltip: '手动添加节点',
            icon: const Icon(Icons.add),
            onPressed: () => editText(true),
          ),
        ),
        ListTile(
          leading: _importing
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.cloud_download_outlined),
          title: const Text('导入推荐节点'),
          subtitle: const Text('从 /api/mirror/nodes 获取在线节点并自动去重'),
          enabled: !_importing,
          onTap: _importRecommendedNodes,
        ),
        for (final url in opt.mirrors)
          ListTile(
            title: Text(url),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: '设为主站',
                  icon: const Icon(Icons.vertical_align_top),
                  onPressed: () => _promoteToPrimary(url),
                ),
                IconButton(
                  tooltip: '删除',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () {
                    opt.data['mirrors'] = opt.mirrors..remove(url);
                    save();
                  },
                ),
              ],
            ),
            onTap: () async {
              final ok = await SponsorBlock.testNode(url);
              if (context.mounted) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(ok ? '连接成功' : '连接失败')));
              }
            },
          ),
        SizedBox(height: MediaQuery.paddingOf(context).bottom + 24),
      ],
    ),
  );
}
