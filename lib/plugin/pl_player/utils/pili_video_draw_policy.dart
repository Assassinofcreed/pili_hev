/// Internal video drawing choices for the landscape seamless-fullscreen path.
enum PiliVideoDrawStrategy {
  legacy,
  filteredOverlayOnly,
  filteredAllStates;

  bool get usesFilteredOverlay => this != legacy;

  bool get usesSharedDescription => this == filteredAllStates;
}

/// Resolves the production strategy before the landscape player is mounted.
///
/// Glass appearance is deliberately not an input. The playback repair belongs
/// to the Liquid binary and remains active when its glass styling is disabled.
abstract final class PiliVideoDrawPolicy {
  static PiliVideoDrawStrategy resolve({
    required bool isAndroid,
    required bool liquidEdition,
    required bool horizontalSeamlessLayout,
    required bool diagnosticOverride,
    required bool diagnosticUsesFilteredOverlay,
    required bool diagnosticUsesSharedDescription,
  }) {
    if (!isAndroid || !liquidEdition || !horizontalSeamlessLayout) {
      return PiliVideoDrawStrategy.legacy;
    }
    if (!diagnosticOverride) {
      return PiliVideoDrawStrategy.filteredAllStates;
    }
    if (diagnosticUsesSharedDescription) {
      return PiliVideoDrawStrategy.filteredAllStates;
    }
    if (diagnosticUsesFilteredOverlay) {
      return PiliVideoDrawStrategy.filteredOverlayOnly;
    }
    return PiliVideoDrawStrategy.legacy;
  }
}
