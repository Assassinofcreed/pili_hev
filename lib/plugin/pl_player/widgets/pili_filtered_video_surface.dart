import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:media_kit_video/media_kit_video.dart';

/// Immutable source geometry shared by every video drawing location.
@immutable
class PiliVideoDrawDescription {
  const PiliVideoDrawDescription._({
    required this.textureId,
    required this.videoRect,
    required this.devicePixelRatio,
    required this.aspectRatio,
    required this.inputSize,
  });

  static PiliVideoDrawDescription? resolve({
    required int? textureId,
    required Rect? videoRect,
    required double devicePixelRatio,
    required double? aspectRatio,
  }) {
    if (textureId == null ||
        videoRect == null ||
        videoRect.isEmpty ||
        !devicePixelRatio.isFinite ||
        devicePixelRatio <= 0 ||
        (aspectRatio != null && (!aspectRatio.isFinite || aspectRatio <= 0))) {
      return null;
    }
    final height = videoRect.height / devicePixelRatio;
    final width = aspectRatio == null
        ? videoRect.width / devicePixelRatio
        : height * aspectRatio;
    final inputSize = Size(width, height);
    if (!inputSize.width.isFinite ||
        !inputSize.height.isFinite ||
        inputSize.isEmpty) {
      return null;
    }
    return PiliVideoDrawDescription._(
      textureId: textureId,
      videoRect: videoRect,
      devicePixelRatio: devicePixelRatio,
      aspectRatio: aspectRatio,
      inputSize: inputSize,
    );
  }

  final int textureId;
  final Rect videoRect;
  final double devicePixelRatio;
  final double? aspectRatio;
  final Size inputSize;

  String get diagnosticLabel =>
      'textureId=$textureId '
      'video=${videoRect.width.toStringAsFixed(1)}x${videoRect.height.toStringAsFixed(1)} '
      'dpr=${devicePixelRatio.toStringAsFixed(3)} '
      'aspect=${aspectRatio?.toStringAsFixed(4) ?? 'native'} '
      'input=${inputSize.width.toStringAsFixed(1)}x${inputSize.height.toStringAsFixed(1)}';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PiliVideoDrawDescription &&
          textureId == other.textureId &&
          videoRect == other.videoRect &&
          devicePixelRatio == other.devicePixelRatio &&
          aspectRatio == other.aspectRatio &&
          inputSize == other.inputSize;

  @override
  int get hashCode => Object.hash(
    textureId,
    videoRect,
    devicePixelRatio,
    aspectRatio,
    inputSize,
  );
}

/// Keeps one description synchronized with a [VideoController].
class PiliVideoDrawDescriptionController
    extends ValueNotifier<PiliVideoDrawDescription?> {
  PiliVideoDrawDescriptionController({this.onChanged}) : super(null);

  final ValueChanged<PiliVideoDrawDescription?>? onChanged;

  VideoController? _controller;
  double _devicePixelRatio = 1;
  double? _aspectRatio;

  void bind({
    required VideoController? controller,
    required double devicePixelRatio,
    required double? aspectRatio,
  }) {
    if (_controller != controller) {
      _controller?.id.removeListener(_recompute);
      _controller?.rect.removeListener(_recompute);
      _controller = controller;
      _controller?.id.addListener(_recompute);
      _controller?.rect.addListener(_recompute);
    }
    _devicePixelRatio = devicePixelRatio;
    _aspectRatio = aspectRatio;
    _recompute();
  }

  void updateConfiguration({
    required double devicePixelRatio,
    required double? aspectRatio,
  }) {
    _devicePixelRatio = devicePixelRatio;
    _aspectRatio = aspectRatio;
    _recompute();
  }

  void _recompute() {
    final controller = _controller;
    final next = PiliVideoDrawDescription.resolve(
      textureId: controller?.id.value,
      videoRect: controller?.rect.value,
      devicePixelRatio: _devicePixelRatio,
      aspectRatio: _aspectRatio,
    );
    if (next == value) return;
    value = next;
    onChanged?.call(next);
  }

  @override
  void dispose() {
    _controller?.id.removeListener(_recompute);
    _controller?.rect.removeListener(_recompute);
    _controller = null;
    super.dispose();
  }
}

/// Geometry for drawing a fixed-size video input into a viewport.
class FullscreenFilteredScaleGeometry {
  FullscreenFilteredScaleGeometry._({
    required this.inputSize,
    required this.viewportSize,
    required this.sourceRect,
    required this.destinationRect,
    required this.filterMatrix,
  });

  factory FullscreenFilteredScaleGeometry.resolve({
    required Size inputSize,
    required Size viewportSize,
    required BoxFit fit,
    Alignment alignment = Alignment.center,
  }) {
    if (!_validSize(inputSize) || !_validSize(viewportSize)) {
      throw ArgumentError(
        'Input and viewport sizes must be finite and positive.',
      );
    }
    final fitted = applyBoxFit(fit, inputSize, viewportSize);
    final sourceRect = alignment.inscribe(
      fitted.source,
      Offset.zero & inputSize,
    );
    final destinationRect = alignment.inscribe(
      fitted.destination,
      Offset.zero & viewportSize,
    );
    if (sourceRect.isEmpty || destinationRect.isEmpty) {
      throw ArgumentError(
        'The fitted source and destination must be non-empty.',
      );
    }

    final scaleX = destinationRect.width / sourceRect.width;
    final scaleY = destinationRect.height / sourceRect.height;
    final translationX = destinationRect.left - sourceRect.left * scaleX;
    final translationY = destinationRect.top - sourceRect.top * scaleY;
    final matrix = Matrix4.identity()
      ..translateByDouble(translationX, translationY, 0, 1)
      ..scaleByDouble(scaleX, scaleY, 1, 1);

    return FullscreenFilteredScaleGeometry._(
      inputSize: inputSize,
      viewportSize: viewportSize,
      sourceRect: sourceRect,
      destinationRect: destinationRect,
      filterMatrix: matrix,
    );
  }

  final Size inputSize;
  final Size viewportSize;
  final Rect sourceRect;
  final Rect destinationRect;
  final Matrix4 filterMatrix;

  Offset mapInputPoint(Offset point) => MatrixUtils.transformPoint(
    filterMatrix,
    point,
  );

  static bool _validSize(Size value) =>
      value.width.isFinite &&
      value.height.isFinite &&
      value.width > 0 &&
      value.height > 0;
}

/// Identity captured when a filtered transition starts.
class FullscreenFilteredScaleGuard {
  const FullscreenFilteredScaleGuard({
    required this.textureId,
    required this.videoRect,
    required this.viewportSize,
  });

  final int textureId;
  final Rect videoRect;
  final Size viewportSize;

  bool matches({
    required int? textureId,
    required Rect? videoRect,
    required Size? viewportSize,
  }) =>
      textureId == this.textureId &&
      videoRect == this.videoRect &&
      viewportSize == this.viewportSize;
}

/// Applies fit geometry to a fixed-size video input layer.
class PiliFilteredVideoSurface extends StatelessWidget {
  const PiliFilteredVideoSurface({
    super.key,
    required this.description,
    required this.viewportSize,
    required this.fit,
    required this.child,
    this.alignment = Alignment.center,
    this.flipX = false,
    this.flipY = false,
    this.userTransform,
  });

  final PiliVideoDrawDescription description;
  final Size viewportSize;
  final BoxFit fit;
  final Alignment alignment;
  final Widget child;
  final bool flipX;
  final bool flipY;
  final Matrix4? userTransform;

  @override
  Widget build(BuildContext context) {
    final geometry = FullscreenFilteredScaleGeometry.resolve(
      inputSize: description.inputSize,
      viewportSize: viewportSize,
      fit: fit,
      alignment: alignment,
    );
    Widget result = ClipRect(
      child: Transform.flip(
        flipX: flipX,
        flipY: flipY,
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: geometry.inputSize.width,
          maxWidth: geometry.inputSize.width,
          minHeight: geometry.inputSize.height,
          maxHeight: geometry.inputSize.height,
          child: ImageFiltered(
            enabled: true,
            imageFilter: ui.ImageFilter.matrix(
              geometry.filterMatrix.storage,
              filterQuality: ui.FilterQuality.medium,
            ),
            child: SizedBox.fromSize(
              size: geometry.inputSize,
              child: child,
            ),
          ),
        ),
      ),
    );
    if (userTransform case final transform?) {
      result = Transform(
        transform: transform,
        alignment: Alignment.center,
        child: result,
      );
    }
    return result;
  }
}
