# PiliPlus controlled fork

This directory is based on `liquid_glass_easy` 4.2.0. PiliPlus keeps it as a
local dependency override so experimental shader changes do not leak into app
pages or depend on an unpublished package build.

Local changes:

- add `KyantRefraction` as a third runtime-shader profile;
- port Kyant's circular edge-displacement curve;
- port Kyant's seven-sample chromatic dispersion for the single-lens shader;
- pack pixel-based displacement correctly on both Skia and Impeller;
- interpolate the new profile in the animated bottom-navigation pill.

The original package remains covered by `LICENSE`. Kyant-derived portions are
covered by `LICENSE.KYANT-APACHE-2.0` and identified in `NOTICE.KYANT`.
