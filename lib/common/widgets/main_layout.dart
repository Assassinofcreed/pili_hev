import 'package:PiliPlus/common/widgets/slotted_layout_helper.dart';
import 'package:flutter/rendering.dart' show ChildLayoutHelper;
import 'package:material_ui/material_ui.dart';

enum MainType { sideBar, bottomNav, body }

class MainLayout
    extends SlottedMultiChildRenderObjectWidget<MainType, RenderBox> {
  const MainLayout({
    super.key,
    required this.sideBar,
    required this.bottomNav,
    required this.body,
    this.overlaySideBar = false,
  });

  final Widget? sideBar;
  final Widget? bottomNav;
  final Widget body;
  final bool overlaySideBar;

  @override
  Iterable<MainType> get slots => MainType.values;

  @override
  Widget? childForSlot(slot) => switch (slot) {
    .sideBar => sideBar,
    .bottomNav => bottomNav,
    .body => body,
  };

  @override
  SlottedContainerRenderObjectMixin<MainType, RenderBox> createRenderObject(
    BuildContext context,
  ) {
    return RenderMainLayout(overlaySideBar);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderMainLayout renderObject,
  ) {
    renderObject.overlaySideBar = overlaySideBar;
  }
}

class RenderMainLayout extends RenderBox
    with
        SlottedContainerRenderObjectMixin<MainType, RenderBox>,
        SlottedLayoutMixin {
  RenderMainLayout(this._overlaySideBar);

  bool _overlaySideBar;
  bool get overlaySideBar => _overlaySideBar;
  set overlaySideBar(bool value) {
    if (_overlaySideBar == value) return;
    _overlaySideBar = value;
    markNeedsLayout();
    markNeedsPaint();
  }

  RenderBox? get sideBar => childForSlot(.sideBar);
  RenderBox? get bottomNav => childForSlot(.bottomNav);
  RenderBox get body => childForSlot(.body)!;

  @override
  Iterable<MainType> get slots => MainType.values;

  @override
  void performLayout() {
    final constraints = this.constraints;
    size = constraints.biggest;

    final Offset bodyOffset;
    final BoxConstraints bodyConstraints;

    final sideBar = this.sideBar;
    if (sideBar != null) {
      final sideBarWidth = ChildLayoutHelper.layoutChild(
        sideBar,
        BoxConstraints.tightFor(height: constraints.maxHeight),
      ).width;
      setOffset(sideBar, .zero);

      if (overlaySideBar) {
        bodyOffset = .zero;
        bodyConstraints = BoxConstraints.tightFor(
          width: constraints.maxWidth,
          height: constraints.maxHeight,
        );
      } else {
        bodyOffset = Offset(sideBarWidth, 0);
        bodyConstraints = BoxConstraints.tightFor(
          width: constraints.maxWidth - sideBarWidth,
          height: constraints.maxHeight,
        );
      }
    } else {
      final bottomNav = this.bottomNav;
      if (bottomNav != null) {
        final bottomNavSize = ChildLayoutHelper.layoutChild(
          bottomNav,
          constraints.loosen(),
        );
        setOffset(
          bottomNav,
          Offset(
            (constraints.maxWidth - bottomNavSize.width) / 2,
            constraints.maxHeight - bottomNavSize.height,
          ),
        );
      }

      bodyOffset = .zero;
      bodyConstraints = BoxConstraints.tightFor(
        width: constraints.maxWidth,
        height: constraints.maxHeight,
      );
    }

    final body = this.body..layout(bodyConstraints);
    setOffset(body, bodyOffset);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    void doPaint(RenderBox? child) {
      if (child != null) {
        context.paintChild(child, getOffset(child) + offset);
      }
    }

    if (overlaySideBar) {
      doPaint(body);
      doPaint(sideBar);
    } else {
      doPaint(sideBar);
      doPaint(body);
    }
    doPaint(bottomNav);
  }
}
