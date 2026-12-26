import 'package:PiliPlus/common/assets.dart';
import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/seamless_video_transition.dart';
import 'package:PiliPlus/models/common/image_type.dart';
import 'package:PiliPlus/utils/extension/num_ext.dart';
import 'package:PiliPlus/utils/image_utils.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:cached_network_image_ce/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

class NetworkImgLayer extends StatelessWidget {
  const NetworkImgLayer({
    super.key,
    required this.src,
    required double this.width,
    required double this.height,
    this.type = .def,
    this.fadeInDuration = const Duration(milliseconds: 120),
    this.quality = 10,
    this.borderRadius = Style.mdRadius,
    this.placeHolder,
    this.fit = .cover,
    this.alignment = .center,
    this.isCacheWidth = true,
  });

  const NetworkImgLayer.adaptive({
    super.key,
    required this.src,
    this.type = .def,
    this.fadeInDuration = const Duration(milliseconds: 120),
    this.quality = 10,
    this.borderRadius = Style.mdRadius,
    this.placeHolder,
    this.fit = .cover,
    this.alignment = .center,
    this.isCacheWidth = true,
  }) : width = null,
       height = null;

  final String? src;
  final double? width;
  final double? height;
  final ImageType type;
  final Duration fadeInDuration;
  final int quality;
  final BorderRadius borderRadius;
  final ValueGetter<Widget?>? placeHolder;
  final BoxFit fit;
  final Alignment alignment;
  final bool isCacheWidth;

  static Color? reduceLuxColor = Pref.reduceLuxColor;
  static bool reduce = false;

  @override
  Widget build(BuildContext context) {
    final isEmote = type == .emote;
    final isAvatar = type == .avatar;
    if (src?.isNotEmpty == true) {
      Widget child = _buildImage(context, isEmote: isEmote, isAvatar: isAvatar);
      if (isAvatar) {
        child = ClipOval(child: child);
      } else if (!isEmote) {
        child = ClipRRect(borderRadius: borderRadius, child: child);
      }
      return child;
    } else {
      return placeHolder?.call() ??
          _placeholder(context, isEmote: isEmote, isAvatar: isAvatar);
    }
  }

  Widget _buildImage(
    BuildContext context, {
    required bool isEmote,
    required bool isAvatar,
  }) {
    final imageUrl = ImageUtils.thumbnailUrl(src, quality: quality);
    final image = CachedNetworkImage(
      gaplessPlayback: true,
      isCacheWidth: isCacheWidth,
      imageUrl: imageUrl,
      width: width,
      height: height,
      fit: fit,
      alignment: alignment,
      fadeInDuration: fadeInDuration,
      filterQuality: .low,
      placeholder: (_, _) => placeHolder != null
          ? placeHolder!()
          : _placeholder(context, isEmote: isEmote, isAvatar: isAvatar),
      errorBuilder: (_, _, _) =>
          _placeholder(context, isEmote: isEmote, isAvatar: isAvatar),
      colorBlendMode: reduce ? .modulate : null,
      color: reduce ? reduceLuxColor : null,
    );
    if (!SeamlessVideoCoverSource.matches(context, src!)) return image;
    final w = width;
    final h = height;
    if (w != null && h != null) {
      int? memCacheWidth, memCacheHeight;
      if (w <= h) {
        memCacheWidth = w.cacheSize(context);
      } else {
        memCacheHeight = h.cacheSize(context);
      }
      return SeamlessVideoCoverSource(
        cover: src!,
        provider: ResizeImage.resizeIfNeeded(
          memCacheWidth,
          memCacheHeight,
          CachedNetworkImageProvider(imageUrl),
        ),
        imageSize: Size(w, h),
        fit: fit,
        alignment: alignment,
        borderRadius: borderRadius,
        tint: reduce ? reduceLuxColor : null,
        child: image,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        int? memCacheWidth, memCacheHeight;
        if (isCacheWidth && size.isFinite && size.width > 0 && size.height > 0) {
          if (size.width <= size.height) {
            memCacheWidth = size.width.cacheSize(context);
          } else {
            memCacheHeight = size.height.cacheSize(context);
          }
        }
        return SeamlessVideoCoverSource(
          cover: src!,
          provider: ResizeImage.resizeIfNeeded(
            memCacheWidth,
            memCacheHeight,
            CachedNetworkImageProvider(imageUrl),
          ),
          imageSize: size.isFinite ? size : Size.zero,
          fit: fit,
          alignment: alignment,
          borderRadius: borderRadius,
          tint: reduce ? reduceLuxColor : null,
          child: image,
        );
      },
    );
  }

  Widget _placeholder(
    BuildContext context, {
    required bool isEmote,
    required bool isAvatar,
  }) {
    return Container(
      width: width,
      height: height,
      clipBehavior: isEmote ? .none : .antiAlias,
      decoration: BoxDecoration(
        shape: isAvatar ? .circle : .rectangle,
        color: ColorScheme.of(context).onInverseSurface.withValues(alpha: 0.4),
        borderRadius: isEmote || isAvatar ? null : borderRadius,
      ),
      child: Image.asset(
        gaplessPlayback: true,
        isAvatar ? Assets.avatarPlaceHolder : Assets.loading,
        width: width,
        height: height,
        cacheWidth: width?.cacheSize(context),
        colorBlendMode: reduce ? .modulate : null,
        color: reduce ? reduceLuxColor : null,
      ),
    );
  }
}
