import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

class DanmakuMaskTransformScope extends InheritedWidget {
  const DanmakuMaskTransformScope({
    super.key,
    required this.transform,
    required super.child,
  });

  final ValueListenable<Matrix4> transform;

  static ValueListenable<Matrix4>? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<DanmakuMaskTransformScope>()
      ?.transform;

  @override
  bool updateShouldNotify(DanmakuMaskTransformScope oldWidget) =>
      !identical(transform, oldWidget.transform);
}

class DanmakuMaskLayer extends SingleChildRenderObjectWidget {
  const DanmakuMaskLayer({
    super.key,
    required this.image,
    required this.sourceSize,
    required this.fit,
    required this.flipX,
    required this.flipY,
    required this.transform,
    this.topOffset = 4,
    super.child,
  });

  final ui.Image? image;
  final Size sourceSize;
  final BoxFit fit;
  final bool flipX;
  final bool flipY;
  final ValueListenable<Matrix4>? transform;
  final double topOffset;

  @override
  RenderDanmakuMaskLayer createRenderObject(BuildContext context) =>
      RenderDanmakuMaskLayer(
        image: image,
        sourceSize: sourceSize,
        fit: fit,
        flipX: flipX,
        flipY: flipY,
        transform: transform,
        topOffset: topOffset,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderDanmakuMaskLayer renderObject,
  ) {
    renderObject
      ..image = image
      ..sourceSize = sourceSize
      ..fit = fit
      ..flipX = flipX
      ..flipY = flipY
      ..transform = transform
      ..topOffset = topOffset;
  }
}

class RenderDanmakuMaskLayer extends RenderProxyBox {
  RenderDanmakuMaskLayer({
    required this._image,
    required this._sourceSize,
    required this._fit,
    required this._flipX,
    required this._flipY,
    required this._transform,
    required this._topOffset,
    RenderBox? child,
  }) : super(child);

  ui.Image? _image;
  Size _sourceSize;
  BoxFit _fit;
  bool _flipX;
  bool _flipY;
  double _topOffset;
  ValueListenable<Matrix4>? _transform;

  @override
  ShaderMaskLayer? get layer => super.layer as ShaderMaskLayer?;

  @override
  bool get alwaysNeedsCompositing => child != null;

  set image(ui.Image? value) {
    if (identical(_image, value)) return;
    _image = value;
    markNeedsPaint();
  }

  set sourceSize(Size value) {
    if (_sourceSize == value) return;
    _sourceSize = value;
    markNeedsPaint();
  }

  set fit(BoxFit value) {
    if (_fit == value) return;
    _fit = value;
    markNeedsPaint();
  }

  set flipX(bool value) {
    if (_flipX == value) return;
    _flipX = value;
    markNeedsPaint();
  }

  set flipY(bool value) {
    if (_flipY == value) return;
    _flipY = value;
    markNeedsPaint();
  }

  set topOffset(double value) {
    if (_topOffset == value) return;
    _topOffset = value;
    markNeedsPaint();
  }

  set transform(ValueListenable<Matrix4>? value) {
    if (identical(_transform, value)) return;
    if (attached) _transform?.removeListener(_transformChanged);
    _transform = value;
    if (attached) _transform?.addListener(_transformChanged);
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _transform?.addListener(_transformChanged);
  }

  @override
  void detach() {
    _transform?.removeListener(_transformChanged);
    super.detach();
  }

  void _transformChanged() => markNeedsPaint();

  @override
  void paint(PaintingContext context, Offset offset) {
    final image = _image;
    final sourceSize = _sourceSize;
    if (image == null ||
        sourceSize.isEmpty ||
        !sourceSize.width.isFinite ||
        !sourceSize.height.isFinite ||
        image.width <= 0 ||
        image.height <= 0 ||
        size.isEmpty) {
      layer = null;
      super.paint(context, offset);
      return;
    }

    final viewport = Size(size.width, size.height + _topOffset);
    final fitted = applyBoxFit(_fit, sourceSize, viewport);
    if (fitted.source.isEmpty || fitted.destination.isEmpty) {
      layer = null;
      super.paint(context, offset);
      return;
    }

    final sourceRect = Alignment.center.inscribe(
      fitted.source,
      Offset.zero & sourceSize,
    );
    final destinationRect = Alignment.center.inscribe(
      fitted.destination,
      Offset.zero & viewport,
    );
    final fitMatrix = Matrix4.identity()
      ..translateByDouble(
        destinationRect.left,
        destinationRect.top,
        0,
        1,
      )
      ..scaleByDouble(
        destinationRect.width / sourceRect.width,
        destinationRect.height / sourceRect.height,
        1,
        1,
      )
      ..translateByDouble(-sourceRect.left, -sourceRect.top, 0, 1);

    final mirrorMatrix = Matrix4.identity();
    if (_flipX) {
      mirrorMatrix
        ..translateByDouble(viewport.width, 0, 0, 1)
        ..scaleByDouble(-1, 1, 1, 1);
    }
    if (_flipY) {
      mirrorMatrix
        ..translateByDouble(0, viewport.height, 0, 1)
        ..scaleByDouble(1, -1, 1, 1);
    }

    final userTransform = _transform?.value ?? Matrix4.identity();
    final videoTransform = Matrix4.identity()
      ..translateByDouble(0, -_topOffset, 0, 1)
      ..multiply(userTransform)
      ..multiply(mirrorMatrix)
      ..multiply(fitMatrix)
      ..scaleByDouble(
        sourceSize.width / image.width,
        sourceSize.height / image.height,
        1,
        1,
      );
    // A compositing layer also masks the danmaku's AnimatedOpacity and
    // RepaintBoundary children, whose paint commands use separate canvases.
    layer ??= ShaderMaskLayer();
    layer!
      ..shader = ui.ImageShader(
        image,
        TileMode.decal,
        TileMode.decal,
        videoTransform.storage,
        filterQuality: FilterQuality.low,
      )
      ..maskRect = offset & size
      ..blendMode = BlendMode.dstOut;
    context.pushLayer(layer!, super.paint, offset);
  }
}
