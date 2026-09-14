// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/widgets.dart';

import 'theme.dart';
import 'theme_data.dart';

/// The Material panel whose background is being built.
enum MaterialUISurfaceKind { dialog, popupMenu, dropdownMenu, menu, bottomSheet }

/// Geometry and semantic role supplied to a custom Material surface builder.
@immutable
class MaterialUISurfaceDetails {
  const MaterialUISurfaceDetails({required this.kind, this.shape});

  final MaterialUISurfaceKind kind;
  final ShapeBorder? shape;
}

/// Builds only a panel background. Content remains in a stable sibling tree.
typedef MaterialUISurfaceBuilder =
    Widget Function(
      BuildContext context,
      MaterialUISurfaceDetails details,
      Widget fallback,
    );

/// Optional package-wide surface customization injected through [ThemeData].
@immutable
class MaterialUISurfaceTheme extends ThemeExtension<MaterialUISurfaceTheme> {
  const MaterialUISurfaceTheme({this.builder});

  final MaterialUISurfaceBuilder? builder;

  @override
  MaterialUISurfaceTheme copyWith({MaterialUISurfaceBuilder? builder}) {
    return MaterialUISurfaceTheme(builder: builder ?? this.builder);
  }

  @override
  MaterialUISurfaceTheme lerp(
    covariant MaterialUISurfaceTheme? other,
    double t,
  ) {
    if (other == null) return this;
    return t < 0.5 ? this : other;
  }
}

/// Hosts a replaceable background without moving or rebuilding panel content.
class MaterialUISurface extends StatelessWidget {
  const MaterialUISurface({
    super.key,
    required this.details,
    required this.fallback,
    required this.surfaceFallback,
    required this.child,
  });

  final MaterialUISurfaceDetails details;

  /// The complete upstream panel used when no customization is configured.
  final Widget fallback;

  /// The upstream background-only panel used when a builder declines styling.
  final Widget surfaceFallback;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final builder = Theme.of(context).extension<MaterialUISurfaceTheme>()?.builder;
    if (builder == null) return fallback;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(child: builder(context, details, surfaceFallback)),
        child,
      ],
    );
  }
}
