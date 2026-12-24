abstract final class BuildConfig {
  /// Whether this binary is the side-by-side Android Liquid edition.
  ///
  /// The Android build must pair this define with `-Pliquid=1`; use
  /// `tool/build_liquid_android.ps1` so the Dart and Gradle identities cannot
  /// drift apart.
  static const bool liquidEdition = bool.fromEnvironment('pili.liquid');

  static const int versionCode = int.fromEnvironment(
    'pili.code',
    defaultValue: 1,
  );
  static const String versionName = String.fromEnvironment(
    'pili.name',
    defaultValue: 'SNAPSHOT',
  );

  static const int buildTime = int.fromEnvironment('pili.time');
  static const String commitHash = String.fromEnvironment(
    'pili.hash',
    defaultValue: 'N/A',
  );
}
