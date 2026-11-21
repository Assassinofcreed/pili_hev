import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

abstract interface class LocalMaskSession {
  ValueNotifier<ui.Image?> get picture;
  Future<void> update();
  void setActive(bool value, {bool preservePicture = false});
  void invalidate({bool preservePicture = false});
  void dispose();
}
