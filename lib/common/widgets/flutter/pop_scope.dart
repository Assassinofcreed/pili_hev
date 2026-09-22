// Copyright 2014 The Flutter Authors. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// ignore_for_file: prefer_initializing_formals

import 'package:material_ui/material_ui.dart' hide PopScope;

final Map<ModalRoute<dynamic>, Set<PopScopeState<dynamic>>> _popEntriesByRoute =
    {};

abstract class PopScopeState<T extends StatefulWidget> extends State<T>
    implements PopEntry<Object> {
  ModalRoute<dynamic>? _route;

  /// Whether another pop entry on the same route currently blocks popping.
  ///
  /// A nested [PopScope] and the main page receive the same pop notification.
  /// The main page uses this to avoid handling a back gesture that belongs to
  /// the nested scope (for example, cancelling multi-select mode).
  @protected
  bool get hasBlockingNestedPopEntry =>
      _popEntriesByRoute[_route]?.any(
        (entry) => !identical(entry, this) && !entry.canPopNotifier.value,
      ) ??
      false;

  @override
  void onPopInvoked(bool didPop) {}

  @override
  late final ValueNotifier<bool> canPopNotifier;

  bool get initCanPop => true;

  @override
  void initState() {
    super.initState();
    canPopNotifier = ValueNotifier<bool>(initCanPop);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ModalRoute<dynamic>? nextRoute = ModalRoute.of(context);
    if (nextRoute != _route) {
      _unregisterPopEntry();
      _route = nextRoute;
      if (nextRoute != null) {
        nextRoute.registerPopEntry(this);
        (_popEntriesByRoute[nextRoute] ??= {}).add(this);
      }
    }
  }

  void _unregisterPopEntry() {
    final route = _route;
    if (route == null) return;
    route.unregisterPopEntry(this);
    final entries = _popEntriesByRoute[route];
    entries?.remove(this);
    if (entries?.isEmpty ?? false) {
      _popEntriesByRoute.remove(route);
    }
  }

  @override
  void dispose() {
    _unregisterPopEntry();
    _route = null;
    canPopNotifier.dispose();
    super.dispose();
  }
}

// ignore: camel_case_types
typedef popScope = PopScope;

class PopScope extends StatefulWidget {
  const PopScope({
    super.key,
    required this.child,
    this.canPop = true,
    required this.onPopInvokedWithResult,
  });

  final Widget child;

  final PopInvokedWithResultCallback<Object> onPopInvokedWithResult;

  final bool canPop;

  @override
  State<PopScope> createState() => _PopScopeState();
}

class _PopScopeState<T extends PopScope> extends PopScopeState<T> {
  @override
  bool get initCanPop => widget.canPop;

  @override
  void onPopInvokedWithResult(bool didPop, Object? result) {
    widget.onPopInvokedWithResult(didPop, result);
  }

  @override
  void didUpdateWidget(T oldWidget) {
    super.didUpdateWidget(oldWidget);
    canPopNotifier.value = widget.canPop;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
