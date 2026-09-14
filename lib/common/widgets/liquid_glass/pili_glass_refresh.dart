import 'package:flutter/foundation.dart';

/// Invalidates only glass surface backgrounds hosted by already-open routes.
final ValueNotifier<int> piliGlassSurfaceRevision = ValueNotifier<int>(0);

void notifyPiliGlassSurfaces() {
  piliGlassSurfaceRevision.value++;
}
