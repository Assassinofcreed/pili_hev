import 'package:PiliPlus/common/assets.dart';
import 'package:PiliPlus/http/sponsor_block_label.dart';
import 'package:PiliPlus/models/common/sponsor_block/action_type.dart';
import 'package:PiliPlus/models/common/sponsor_block/segment_type.dart';
import 'package:PiliPlus/models/common/sponsor_block/skip_type.dart';
import 'package:PiliPlus/utils/id_utils.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter_svg/svg.dart';
import 'package:material_ui/material_ui.dart';

/// Small, non-interactive badge used on UGC cover images.
class SponsorBlockCoverBadge extends StatefulWidget {
  const SponsorBlockCoverBadge({
    super.key,
    this.bvid,
    this.aid,
    this.top = 6,
    this.left = 6,
  });

  final String? bvid;
  final int? aid;
  final double top;
  final double left;

  @override
  State<SponsorBlockCoverBadge> createState() => _SponsorBlockCoverBadgeState();
}

class _SponsorBlockCoverBadgeState extends State<SponsorBlockCoverBadge> {
  SegmentType? _label;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant SponsorBlockCoverBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bvid != widget.bvid || oldWidget.aid != widget.aid) {
      _label = null;
      _load();
    }
  }

  String? get _bvid {
    final bvid = SponsorBlockLabelService.normalizeBvid(widget.bvid);
    if (bvid != null) return bvid;
    final aid = widget.aid;
    return aid == null || aid <= 0 ? null : IdUtils.av2bv(aid);
  }

  bool get _enabled =>
      Pref.enableSponsorBlock &&
      Pref.showSponsorBlockLabelsOnCovers &&
      SponsorBlockLabelStyle.hasEnabledFullCategory;

  Future<void> _load() async {
    final requestId = ++_requestId;
    final bvid = _bvid;
    if (!_enabled || bvid == null) {
      if (mounted) setState(() => _label = null);
      return;
    }
    final label = await SponsorBlockLabelService.instance.getLabel(bvid);
    if (!mounted || requestId != _requestId || bvid != _bvid) return;
    if (!_enabled || !SponsorBlockLabelStyle.isCategoryEnabled(label)) {
      setState(() => _label = null);
    } else {
      setState(() => _label = label);
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = _label;
    if (label == null ||
        !_enabled ||
        !SponsorBlockLabelStyle.isCategoryEnabled(label)) {
      return const SizedBox.shrink();
    }
    final color = SponsorBlockLabelStyle.colorOf(label);
    return Positioned(
      top: widget.top,
      left: widget.left,
      child: IgnorePointer(
        child: Semantics(
          container: true,
          label: '空降助手：${label.title}，整个视频',
          child: Opacity(
            // Match the browser extension's `.sponsorThumbnailLabel`.
            opacity: 0.7,
            child: Container(
              width: 30,
              height: 30,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color,
                boxShadow: const [
                  BoxShadow(
                    blurRadius: 8,
                    spreadRadius: 2,
                    color: Color(0xFF333333),
                  ),
                ],
              ),
              child: SvgPicture.asset(
                Assets.sponsorBlockPlayerStartIcon,
                width: 20,
                height: 20,
                // The upstream SVG applies white through an embedded CSS class.
                // flutter_svg does not preserve that browser CSS rendering here,
                // so apply the same fill at paint time while keeping the source
                // artwork byte-for-byte identical to upstream.
                colorFilter: const ColorFilter.mode(
                  Colors.white,
                  BlendMode.srcIn,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The inline title marker used on the UGC introduction page.
class SponsorBlockTitleLabel extends StatelessWidget {
  const SponsorBlockTitleLabel({super.key, required this.category});

  final SegmentType category;

  @override
  Widget build(BuildContext context) {
    final color = SponsorBlockLabelStyle.colorOf(category);
    final foreground = SponsorBlockLabelStyle.foregroundOf(color);
    return Semantics(
      label: '空降助手：${category.title}，整个视频',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color,
          borderRadius: const BorderRadius.all(Radius.circular(25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              Assets.sponsorBlockIcon,
              width: 18,
              height: 18,
              filterQuality: FilterQuality.high,
            ),
            const SizedBox(width: 3),
            Text(
              category.title,
              textScaler: TextScaler.noScaling,
              strutStyle: const StrutStyle(
                leading: 0,
                height: 1,
                fontSize: 13,
              ),
              style: TextStyle(
                height: 1,
                fontSize: 13,
                color: foreground,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

abstract final class SponsorBlockLabelStyle {
  static Color colorOf(SegmentType? category) {
    if (category == null) return Colors.transparent;
    final colors = Pref.blockColor;
    return colors.length > category.index
        ? colors[category.index]
        : category.color;
  }

  static Color foregroundOf(Color color) =>
      ThemeData.estimateBrightnessForColor(color) == Brightness.dark
      ? Colors.white
      : Colors.black;

  static bool isCategoryEnabled(SegmentType? category) {
    if (category == null) return false;
    final settings = Pref.blockSettings;
    return settings.length > category.index &&
        settings[category.index].second != SkipType.disable;
  }

  static bool get hasEnabledFullCategory {
    final settings = Pref.blockSettings;
    for (final type in SegmentType.values) {
      if (type.toActionType.contains(ActionType.full) &&
          settings.length > type.index &&
          settings[type.index].second != SkipType.disable) {
        return true;
      }
    }
    return false;
  }
}
