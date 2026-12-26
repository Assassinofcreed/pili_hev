# PiliPlus local patches

Source: `material_ui 1.14.0` from <https://pub.dev/packages/material_ui>.

The upstream BSD license is preserved in `LICENSE`. The package is vendored so
PiliPlus can expose an optional, theme-driven surface builder at the exact
paint boundary of dialogs and menus. When no builder is supplied, upstream
painting and behavior remain unchanged.

Local changes:

- Add `MaterialUISurfaceTheme` and `MaterialUISurface` as an optional
  dependency-neutral surface hook.
- Route dialog, popup-menu, dropdown-menu, and menu-anchor panel backgrounds
  through that hook without importing PiliPlus application code.


The 2.2.2-pre migration uses the published 1.14.0 archive and retains the Android
Material patches (including `hero_controller.patch`, `app_bar.patch`, and
`flexible_space_bar.patch`), local surface hooks, and transition controls.
