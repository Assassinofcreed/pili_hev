import 'dart:async';

import 'package:PiliPlus/models/common/nav_bar_config.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

enum MainTabAction { refresh, scrollToTop }

typedef MainTabActionHandler =
    Future<void> Function(
      Set<MainTabAction> actions,
    );

class MainTabActionController extends GetxController {
  final Map<NavigationBarType, _MainTabActionRegistration> _registrations = {};
  final Map<NavigationBarType, _PendingMainTabActions> _pendingActions = {};

  void register({
    required NavigationBarType type,
    required Object owner,
    required MainTabActionHandler handler,
  }) {
    _registrations[type] = _MainTabActionRegistration(owner, handler);
    _schedule(type);
  }

  void unregister({required NavigationBarType type, required Object owner}) {
    if (_registrations[type]?.owner == owner) {
      _registrations.remove(type);
    }
  }

  void dispatch({
    required NavigationBarType type,
    required MainTabAction action,
    required bool Function() isCurrent,
  }) {
    final registration = _registrations[type];
    if (action == MainTabAction.scrollToTop &&
        registration != null &&
        isCurrent()) {
      unawaited(registration.handler({action}));
      return;
    }
    _pendingActions.putIfAbsent(
        type,
        () => _PendingMainTabActions(isCurrent),
      )
      ..isCurrent = isCurrent
      ..actions.add(action);
    _schedule(type);
  }

  void cancelPending() => _pendingActions.clear();

  void _schedule(NavigationBarType type) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pending = _pendingActions[type];
      if (pending == null) {
        return;
      }
      if (!pending.isCurrent()) {
        _pendingActions.remove(type);
        return;
      }
      final registration = _registrations[type];
      if (registration == null) {
        return;
      }
      _pendingActions.remove(type);
      unawaited(registration.handler(pending.actions));
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }
}

class _MainTabActionRegistration {
  const _MainTabActionRegistration(this.owner, this.handler);

  final Object owner;
  final MainTabActionHandler handler;
}

class _PendingMainTabActions {
  _PendingMainTabActions(this.isCurrent);

  bool Function() isCurrent;
  final Set<MainTabAction> actions = {};
}
