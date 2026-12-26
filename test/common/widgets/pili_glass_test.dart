import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:PiliPlus/common/theme/pili_glass_theme.dart';
import 'package:PiliPlus/common/widgets/custom_toast.dart';
import 'package:PiliPlus/common/widgets/flutter/refresh_indicator.dart'
    as pili_refresh;
import 'package:PiliPlus/common/widgets/liquid_glass/pili_glass.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/pili_glass_refresh.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/pili_playback_diagnostics.dart';
import 'package:PiliPlus/common/widgets/main_layout.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/common/widgets/sliver/sliver_floating_header.dart';
import 'package:PiliPlus/models/common/app_visual_style.dart';
import 'package:PiliPlus/models/common/glass_optics_profile.dart';
import 'package:PiliPlus/models/common/liquid_glass_settings.dart';
import 'package:PiliPlus/plugin/pl_player/utils/pili_video_draw_policy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:liquid_glass_easy/src/widgets/lens/render_liquid_glass_lens.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'glass shadow preserves multiply pixels with the black fast path',
    (
      tester,
    ) async {
      for (final color in [Colors.black, const Color(0x80203040)]) {
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: LiquidGlassShadow(
                color: color,
                blur: 24,
                opacity: 0.1,
                offset: const Offset(0, 4),
                cornerRadius: 22.5,
                child: const SizedBox(width: 280, height: 45),
              ),
            ),
          ),
        );
        final painter = tester
            .widget<CustomPaint>(find.byType(CustomPaint))
            .painter!;
        for (final background in [
          const Color(0xFFFAFAFA),
          const Color(0xFF121212),
          const Color(0x804080C0),
          const Color(0x00000000),
        ]) {
          await tester.runAsync(() async {
            Future<List<int>> rasterize({required bool reference}) async {
              final recorder = ui.PictureRecorder();
              final canvas = Canvas(recorder)
                ..drawColor(background, BlendMode.src)
                ..translate(50, 70);
              if (reference) {
                final legacyCanvas = _MultiplyShadowCanvas(canvas);
                painter.paint(legacyCanvas, const Size(280, 45));
                expect(
                  legacyCanvas.originalBlendMode,
                  color == Colors.black
                      ? BlendMode.srcOver
                      : BlendMode.multiply,
                );
              } else {
                painter.paint(canvas, const Size(280, 45));
              }
              final picture = recorder.endRecording();
              final image = await picture.toImage(400, 220);
              final pixels = (await image.toByteData())!.buffer
                  .asUint8List()
                  .toList();
              image.dispose();
              picture.dispose();
              return pixels;
            }

            final actual = await rasterize(reference: false);
            final expected = await rasterize(reference: true);
            var maxDelta = 0;
            for (var i = 0; i < actual.length; i++) {
              final delta = (actual[i] - expected[i]).abs();
              if (delta > maxDelta) maxDelta = delta;
            }
            expect(
              maxDelta,
              lessThanOrEqualTo(1),
              reason: '$color on $background',
            );
          });
        }
      }
    },
  );

  setUp(() {
    PiliGlass.debugSettingsOverride = LiquidGlassSettings.official;
  });

  tearDown(() {
    PiliGlass.debugEnabledOverride = null;
    PiliGlass.debugOpticsOverride = null;
    PiliGlass.debugSettingsOverride = null;
  });

  test('visual style labels are stable', () {
    expect(AppVisualStyle.current.label, '当前风格');
    expect(AppVisualStyle.liquidGlass.label, '液态玻璃');
  });

  test('standard edition always resolves the current style', () {
    expect(
      AppVisualStyle.fromStorage(
        AppVisualStyle.liquidGlass.storageValue,
        liquidEdition: false,
      ),
      AppVisualStyle.current,
    );
  });

  test('liquid edition defaults invalid or missing values to glass', () {
    for (final value in <Object?>[null, -1, 999, 'liquidGlass']) {
      expect(
        AppVisualStyle.fromStorage(value, liquidEdition: true),
        AppVisualStyle.liquidGlass,
      );
    }
  });

  test('liquid edition restores a persisted current-style selection', () {
    final stored = AppVisualStyle.current.storageValue;
    expect(
      AppVisualStyle.fromStorage(stored, liquidEdition: true),
      AppVisualStyle.current,
    );
  });

  test('optical profile defaults invalid or missing values to current', () {
    for (final value in <Object?>[null, -1, 999, 'kyant']) {
      expect(
        GlassOpticsProfile.fromStorage(value),
        GlassOpticsProfile.current,
      );
    }
  });

  test('optical profile restores the Kyant experiment', () {
    expect(
      GlassOpticsProfile.fromStorage(GlassOpticsProfile.kyant.storageValue),
      GlassOpticsProfile.kyant,
    );
    expect(GlassOpticsProfile.current.label, '现有光学');
    expect(GlassOpticsProfile.kyant.label, 'Kyant 完整材质（实验）');
  });

  test('liquid glass presets expose stable official and custom values', () {
    expect(LiquidGlassPreset.official.label, '官方');
    expect(LiquidGlassPreset.clear.label, '清透');
    expect(LiquidGlassPreset.strong.label, '强折射');
    expect(LiquidGlassPreset.custom.label, '自定义');
    expect(
      LiquidGlassSettings.official.matchingPreset,
      LiquidGlassPreset.official,
    );
    expect(LiquidGlassSettings.clear.matchingPreset, LiquidGlassPreset.clear);
    expect(
      LiquidGlassSettings.strong.matchingPreset,
      LiquidGlassPreset.strong,
    );
    expect(
      LiquidGlassSettings.official
          .copyWith(refractionAmount: 25)
          .matchingPreset,
      LiquidGlassPreset.custom,
    );
  });

  test('invalid liquid glass storage values fall back or clamp safely', () {
    final settings = LiquidGlassSettings.fromStorage(
      refractionHeight: double.nan,
      refractionAmount: 999,
      blurRadius: -20,
      tintOpacity: 'opaque',
      saturation: 1.6,
      chromaticAberration: 'yes',
      depthEffect: true,
    );

    expect(settings.refractionHeight, 24);
    expect(settings.refractionAmount, 36);
    expect(settings.blurRadius, 0);
    expect(settings.tintOpacity, 0.4);
    expect(settings.saturation, 1.6);
    expect(settings.chromaticAberration, isTrue);
    expect(settings.depthEffect, isTrue);
  });

  testWidgets('Kyant A/B applies the complete control material recipe', (
    tester,
  ) async {
    late LiquidGlassStyle currentStyle;
    late LiquidGlassStyle kyantStyle;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            PiliGlass.debugOpticsOverride = GlassOpticsProfile.current;
            currentStyle = PiliGlass.styleFor(context);
            PiliGlass.debugOpticsOverride = GlassOpticsProfile.kyant;
            kyantStyle = PiliGlass.styleFor(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(currentStyle.refraction.refractionType, isNull);
    final kyant = kyantStyle.refraction.refractionType as KyantRefraction;
    expect(kyant.refractionHeight, 12);
    expect(kyant.refractionAmount, 24);
    expect(kyant.depthEffect, isFalse);
    expect(kyantStyle.refraction.chromaticAberration, 0);
    expect(kyantStyle.shape?.cornerRadius, 28);
    expect(kyantStyle.shape?.borderWidth, 0.85);
    expect(kyantStyle.shape?.borderType, isA<OpticalBorder>());
    expect(kyantStyle.appearance.blur.sigmaX, 2);
    expect(kyantStyle.appearance.color, Colors.transparent);
    expect(kyantStyle.appearance.saturation, 1.5);
    expect(kyantStyle.appearance.shadow, isNotNull);
    expect(currentStyle.appearance.blur.sigmaX, 3);
    expect(currentStyle.appearance.saturation, 1.04);
  });

  testWidgets('Kyant navigation panel matches upstream material values', (
    tester,
  ) async {
    late LiquidGlassStyle style;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            PiliGlass.debugOpticsOverride = GlassOpticsProfile.kyant;
            style = PiliGlass.styleFor(
              context,
              role: PiliGlassMaterialRole.navigation,
            );
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    final kyant = style.refraction.refractionType as KyantRefraction;
    expect(kyant.refractionHeight, 24);
    expect(kyant.refractionAmount, 24);
    expect(style.appearance.blur.sigmaX, 8);
    expect(style.appearance.saturation, 1.5);
    expect(style.appearance.color.a, closeTo(0.4, 0.01));
  });

  testWidgets('Kyant selected pill uses upstream bottom-tab tuning', (
    tester,
  ) async {
    late LiquidGlassRefraction refraction;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            PiliGlass.debugOpticsOverride = GlassOpticsProfile.kyant;
            refraction = PiliGlass.navigationPillRefraction(
              PiliGlassTheme.of(context),
            );
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    final kyant = refraction.refractionType as KyantRefraction;
    expect(kyant.refractionHeight, 10);
    expect(kyant.refractionAmount, 14);
    expect(refraction.chromaticAberration, 1);
  });

  testWidgets('custom tuning scales controls and the selected capsule', (
    tester,
  ) async {
    PiliGlass.debugOpticsOverride = GlassOpticsProfile.kyant;
    PiliGlass.debugSettingsOverride = LiquidGlassSettings.strong;
    late LiquidGlassStyle controlStyle;
    late LiquidGlassStyle navigationStyle;
    late LiquidGlassRefraction pillRefraction;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            controlStyle = PiliGlass.styleFor(context);
            navigationStyle = PiliGlass.styleFor(
              context,
              role: PiliGlassMaterialRole.navigation,
            );
            pillRefraction = PiliGlass.navigationPillRefraction(
              PiliGlassTheme.of(context),
            );
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    final control = controlStyle.refraction.refractionType as KyantRefraction;
    final navigation =
        navigationStyle.refraction.refractionType as KyantRefraction;
    final pill = pillRefraction.refractionType as KyantRefraction;
    expect(control.refractionHeight, 16);
    expect(control.refractionAmount, 36);
    expect(controlStyle.appearance.blur.sigmaX, 2.5);
    expect(navigation.refractionHeight, 32);
    expect(navigationStyle.appearance.blur.sigmaX, 10);
    expect(navigation.depthEffect, isTrue);
    expect(pill.refractionHeight, closeTo(13.333333, 0.0001));
    expect(pill.refractionAmount, 21);
    expect(pill.depthEffect, isTrue);
  });

  test('glass theme keeps the restrained optical defaults', () {
    final theme = PiliGlassTheme.fromColorScheme(
      ColorScheme.fromSeed(seedColor: Colors.blue),
    );

    expect(theme.blurSigma, 3);
    expect(theme.distortion, 0.06);
    expect(theme.distortionWidth, 24);
    expect(theme.chromaticAberration, 0.0015);
    expect(theme.borderWidth, 1);
    expect(theme.motionDuration, const Duration(milliseconds: 260));
    expect(theme.tint, theme.strongTint);
  });

  test('grouped glass avoids Android composed-backdrop black blocks', () {
    expect(PiliGlass.groupEngineBlurEnabled, isFalse);
  });

  test('main chrome insets merge each edge without dropping its parent', () {
    expect(
      MainChromeInsets.merge(
        const EdgeInsets.only(left: 96, bottom: 104),
        const EdgeInsets.only(top: 112, bottom: 16),
      ),
      const EdgeInsets.fromLTRB(96, 112, 0, 104),
    );
  });

  testWidgets('disabled glass passes a glass surface through unchanged', (
    tester,
  ) async {
    PiliGlass.debugEnabledOverride = false;
    const childKey = ValueKey('current-child');
    await tester.pumpWidget(
      const MaterialApp(
        home: PiliGlassSurface(
          child: SizedBox(key: childKey, width: 40, height: 40),
        ),
      ),
    );

    expect(find.byKey(childKey), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == 'LiquidGlassLens',
      ),
      findsNothing,
    );
  });

  test('glass appearance state does not control the video drawing repair', () {
    for (final glassEnabled in <bool>[false, true]) {
      PiliGlass.debugEnabledOverride = glassEnabled;
      expect(
        PiliVideoDrawPolicy.resolve(
          isAndroid: true,
          liquidEdition: true,
          horizontalSeamlessLayout: true,
          diagnosticOverride: false,
          diagnosticUsesFilteredOverlay: false,
          diagnosticUsesSharedDescription: false,
        ),
        PiliVideoDrawStrategy.filteredAllStates,
      );
    }
  });

  testWidgets('playback bar keeps the legacy row when Liquid is disabled', (
    tester,
  ) async {
    PiliGlass.debugEnabledOverride = false;
    const currentKey = ValueKey('current-playback-row');
    const liquidKey = ValueKey('liquid-playback-row');

    await tester.pumpWidget(
      const MaterialApp(
        home: PiliGlassPlaybackBar(
          currentChild: SizedBox(key: currentKey, height: 45),
          child: SizedBox(key: liquidKey, height: 45),
        ),
      ),
    );

    expect(find.byKey(currentKey), findsOneWidget);
    expect(find.byKey(liquidKey), findsNothing);
    expect(find.byType(LiquidGlassLens), findsNothing);
  });

  testWidgets('playback chrome uses the complete home navigation material', (
    tester,
  ) async {
    PiliGlass.debugEnabledOverride = true;
    PiliGlass.debugOpticsOverride = GlassOpticsProfile.kyant;
    PiliGlass.debugSettingsOverride = LiquidGlassSettings.strong;
    var tapped = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              const PiliGlassPlaybackBar(
                currentChild: SizedBox(height: 45),
                child: SizedBox(height: 45),
              ),
              PiliGlassFloatingActionButton(
                useLiquidGlass: true,
                heroTag: null,
                tooltip: '发表评论',
                onPressed: () => tapped = true,
                child: const Icon(Icons.reply),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    expect(
      tester.getSize(find.byType(PiliGlassPlaybackBar)).height,
      PiliGlass.playbackBarHeight,
    );
    expect(
      tester.getSize(find.byType(PiliGlassFloatingActionButton)),
      const Size.square(PiliGlass.floatingActionButtonSize),
    );
    expect(find.byType(FloatingActionButton), findsNothing);

    final lenses = tester
        .widgetList<LiquidGlassLens>(find.byType(LiquidGlassLens))
        .toList();
    expect(lenses, hasLength(2));
    for (final lens in lenses) {
      final refraction =
          lens.style.refraction.refractionType as KyantRefraction;
      expect(lens.style.appearance.blur.sigmaX, 10);
      expect(lens.style.appearance.blur.sigmaY, 10);
      expect(lens.style.appearance.color.a, closeTo(0.32, 0.01));
      expect(lens.style.appearance.saturation, 1.7);
      expect(lens.style.appearance.shadow, isNotNull);
      expect(refraction.refractionHeight, 32);
      expect(refraction.refractionAmount, 36);
      expect(refraction.depthEffect, isTrue);
    }

    await tester.tap(find.byTooltip('发表评论'));
    expect(tapped, isTrue);
    expect(tester.takeException(), isNull);
  });

  test('playback performance diagnostics stay off in normal builds', () {
    if (PiliPlaybackDiagnostics.enabled) return;
    expect(PiliPlaybackDiagnostics.enabled, isFalse);
    expect(PiliPlaybackDiagnostics.runtimeControls, isFalse);
    expect(PiliPlaybackDiagnostics.variant, 'normal');
    expect(
      PiliPlaybackDiagnostics.mode.value,
      PiliPlaybackDiagnostics.textureFrameReuseMode,
    );
    expect(PiliPlaybackDiagnostics.reuseVideoTexture, isTrue);
    expect(PiliPlaybackDiagnostics.fullscreenTextureOverlay, isTrue);
    expect(PiliPlaybackDiagnostics.surfaceBackendComparison, isFalse);
    expect(
      PiliPlaybackDiagnostics.androidVideoOutputBackend,
      'surface-texture',
    );
    expect(PiliPlaybackDiagnostics.rendererComparison, isFalse);
    expect(PiliPlaybackDiagnostics.requestedRendererBackend, isEmpty);
    expect(PiliPlaybackDiagnostics.fullscreenScaleComparison, isFalse);
    expect(PiliPlaybackDiagnostics.fullscreenScaleMode, 'layout-scale');
    expect(PiliPlaybackDiagnostics.useFilteredFullscreenScale, isFalse);
    expect(PiliPlaybackDiagnostics.fullscreenDrawComparison, isFalse);
    expect(
      PiliPlaybackDiagnostics.fullscreenDrawMode,
      'filtered-overlay-only',
    );
    expect(PiliPlaybackDiagnostics.useFilteredAllStates, isFalse);
    expect(PiliPlaybackDiagnostics.overridesVideoDrawStrategy, isFalse);
    expect(PiliPlaybackDiagnostics.disableSeamlessEntry, isFalse);
  });

  test('playback diagnostics contain only the two texture paths', () {
    expect(PiliPlaybackDiagnostics.modes, <String>[
      PiliPlaybackDiagnostics.originalTextureMode,
      PiliPlaybackDiagnostics.textureFrameReuseMode,
    ]);
    final initialMode = PiliPlaybackDiagnostics.mode.value;
    PiliPlaybackDiagnostics.nextMode();
    if (PiliPlaybackDiagnostics.runtimeControls) {
      expect(PiliPlaybackDiagnostics.mode.value, isNot(initialMode));
      PiliPlaybackDiagnostics.nextMode();
      expect(PiliPlaybackDiagnostics.mode.value, initialMode);
    } else {
      expect(PiliPlaybackDiagnostics.mode.value, initialMode);
    }
  });

  test('fullscreen diagnostic variables remain independent', () {
    if (!PiliPlaybackDiagnostics.enabled) {
      expect(PiliPlaybackDiagnostics.reuseVideoTexture, isTrue);
      expect(PiliPlaybackDiagnostics.fullscreenTextureOverlay, isTrue);
      return;
    }

    expect(PiliPlaybackDiagnostics.overridesVideoDrawStrategy, isTrue);

    const variant = PiliPlaybackDiagnostics.variant;
    if (variant == 'fullscreen-baseline') {
      expect(PiliPlaybackDiagnostics.reuseVideoTexture, isTrue);
      expect(PiliPlaybackDiagnostics.fullscreenTextureOverlay, isTrue);
    } else if (variant == 'fullscreen-no-frame-reuse') {
      expect(PiliPlaybackDiagnostics.reuseVideoTexture, isFalse);
      expect(PiliPlaybackDiagnostics.fullscreenTextureOverlay, isTrue);
    } else if (variant == 'fullscreen-single-texture') {
      expect(PiliPlaybackDiagnostics.reuseVideoTexture, isTrue);
      expect(PiliPlaybackDiagnostics.fullscreenTextureOverlay, isFalse);
    }
  });

  test('surface backend comparison accepts only the selected native output', () {
    const backend = PiliPlaybackDiagnostics.androidVideoOutputBackend;
    expect(backend, anyOf('surface-texture', 'surface-producer'));
    if (PiliPlaybackDiagnostics.surfaceBackendComparison) {
      expect(PiliPlaybackDiagnostics.overridesVideoDrawStrategy, isTrue);
      expect(
        PiliPlaybackDiagnostics.variant,
        '${backend == 'surface-producer' ? 'surface-producer' : 'surface-texture'}-animated',
      );
      expect(PiliPlaybackDiagnostics.reuseVideoTexture, isTrue);
      expect(PiliPlaybackDiagnostics.fullscreenTextureOverlay, isTrue);
    }
  });

  test('renderer comparison keeps SurfaceTexture as the only video output', () {
    if (!PiliPlaybackDiagnostics.rendererComparison) return;
    expect(PiliPlaybackDiagnostics.overridesVideoDrawStrategy, isTrue);
    expect(
      PiliPlaybackDiagnostics.requestedRendererBackend,
      anyOf('vulkan', 'opengles'),
    );
    expect(
      PiliPlaybackDiagnostics.androidVideoOutputBackend,
      'surface-texture',
    );
    expect(PiliPlaybackDiagnostics.reuseVideoTexture, isTrue);
    expect(PiliPlaybackDiagnostics.fullscreenTextureOverlay, isTrue);
    expect(PiliPlaybackDiagnostics.surfaceBackendComparison, isFalse);
    expect(PiliPlaybackDiagnostics.disableSeamlessEntry, isTrue);
  });

  test('fullscreen scale comparison selects one Vulkan overlay path', () {
    if (!PiliPlaybackDiagnostics.fullscreenScaleComparison) return;
    expect(PiliPlaybackDiagnostics.overridesVideoDrawStrategy, isTrue);
    expect(
      PiliPlaybackDiagnostics.fullscreenScaleMode,
      anyOf('layout-scale', 'filtered-scale'),
    );
    expect(
      PiliPlaybackDiagnostics.useFilteredFullscreenScale,
      PiliPlaybackDiagnostics.fullscreenScaleMode == 'filtered-scale',
    );
    expect(
      PiliPlaybackDiagnostics.androidVideoOutputBackend,
      'surface-texture',
    );
    expect(PiliPlaybackDiagnostics.fullscreenTextureOverlay, isTrue);
    expect(PiliPlaybackDiagnostics.disableSeamlessEntry, isTrue);
  });

  test('fullscreen draw comparison selects one shared drawing path', () {
    if (!PiliPlaybackDiagnostics.fullscreenDrawComparison) return;
    expect(PiliPlaybackDiagnostics.overridesVideoDrawStrategy, isTrue);
    expect(
      PiliPlaybackDiagnostics.fullscreenDrawMode,
      anyOf('filtered-overlay-only', 'filtered-all-states'),
    );
    expect(PiliPlaybackDiagnostics.useFilteredFullscreenScale, isTrue);
    expect(
      PiliPlaybackDiagnostics.useFilteredAllStates,
      PiliPlaybackDiagnostics.fullscreenDrawMode == 'filtered-all-states',
    );
    expect(
      PiliPlaybackDiagnostics.androidVideoOutputBackend,
      'surface-texture',
    );
    expect(PiliPlaybackDiagnostics.fullscreenTextureOverlay, isTrue);
    expect(PiliPlaybackDiagnostics.disableSeamlessEntry, isTrue);
  });

  test('frame timing summary reports nearest-rank percentiles and budget', () {
    final summary = PiliGlassFrameTimingSummary.fromDurations(
      List.generate(100, (index) => Duration(milliseconds: index + 1)),
      frameBudget: const Duration(milliseconds: 16),
    );

    expect(summary.p50Ms, 50);
    expect(summary.p95Ms, 95);
    expect(summary.p99Ms, 99);
    expect(summary.overBudgetRatio, 0.84);
  });

  test('blur filter cache reuses only an unchanged sigma pair', () {
    final cache = LiquidGlassBlurFilterCache();
    final first = cache.resolve(sigmaX: 8, sigmaY: 8);

    expect(cache.resolve(sigmaX: 8, sigmaY: 8), same(first));
    expect(cache.resolve(sigmaX: 9, sigmaY: 8), isNot(same(first)));
    cache.clear();
    expect(cache.resolve(sigmaX: 8, sigmaY: 8), isNot(same(first)));
  });

  testWidgets('shared FAB adapter requires an explicit opt-in', (tester) async {
    PiliGlass.debugEnabledOverride = true;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PiliGlassFloatingActionButton(
            heroTag: null,
            onPressed: () {},
            child: const Icon(Icons.reply),
          ),
        ),
      ),
    );

    expect(find.byType(LiquidGlassLens), findsNothing);
    expect(
      tester
          .widget<FloatingActionButton>(find.byType(FloatingActionButton))
          .backgroundColor,
      isNull,
    );
  });

  testWidgets('playback layout overlays Liquid chrome on real content', (
    tester,
  ) async {
    PiliGlass.debugEnabledOverride = true;
    const barKey = ValueKey('playback-bar');
    const contentKey = ValueKey('playback-content');

    await tester.pumpWidget(
      const MaterialApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 240,
            height: 200,
            child: PiliGlassPlaybackLayout(
              bar: SizedBox(key: barKey, height: 45),
              child: ColoredBox(key: contentKey, color: Colors.blue),
            ),
          ),
        ),
      ),
    );

    expect(tester.getTopLeft(find.byKey(contentKey)).dy, 0);
    expect(tester.getSize(find.byKey(contentKey)).height, 200);
    expect(
      tester.getTopLeft(find.byKey(barKey)),
      const Offset(
        PiliGlass.playbackBarHorizontalMargin,
        PiliGlass.playbackBarVerticalMargin,
      ),
    );
    expect(
      tester.getSize(find.byKey(barKey)).width,
      240 - PiliGlass.playbackBarHorizontalMargin * 2,
    );
  });

  testWidgets('playback layout preserves the legacy vertical geometry', (
    tester,
  ) async {
    PiliGlass.debugEnabledOverride = false;
    const barKey = ValueKey('legacy-playback-bar');
    const contentKey = ValueKey('legacy-playback-content');

    await tester.pumpWidget(
      const MaterialApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 240,
            height: 200,
            child: PiliGlassPlaybackLayout(
              bar: SizedBox(key: barKey, height: 45),
              child: ColoredBox(key: contentKey, color: Colors.blue),
            ),
          ),
        ),
      ),
    );

    expect(tester.getTopLeft(find.byKey(contentKey)).dy, 45);
    expect(tester.getSize(find.byKey(contentKey)).height, 155);
    expect(tester.getTopLeft(find.byKey(barKey)).dy, 0);
  });

  testWidgets('floating header clips painting and hits above its top inset', (
    tester,
  ) async {
    final scrollController = ScrollController();
    var taps = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox(
          width: 300,
          height: 240,
          child: CustomScrollView(
            controller: scrollController,
            slivers: [
              SliverFloatingHeaderWidget(
                backgroundColor: Colors.white,
                paintClipStart: 45,
                child: Padding(
                  padding: const EdgeInsets.only(top: 45),
                  child: GestureDetector(
                    key: const ValueKey('sort-control'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => taps++,
                    child: const SizedBox(height: 40),
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 600)),
            ],
          ),
        ),
      ),
    );

    final sortControl = find.byKey(const ValueKey('sort-control'));
    expect(tester.getTopLeft(sortControl).dy, 45);
    await tester.tapAt(const Offset(150, 65));
    expect(taps, 1);

    scrollController.jumpTo(40);
    await tester.pump();
    expect(tester.getTopLeft(sortControl).dy, 5);
    await tester.tapAt(const Offset(150, 20));
    expect(taps, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unified header is one finite glass surface', (tester) async {
    PiliGlass.debugEnabledOverride = true;

    await tester.pumpWidget(
      const MaterialApp(
        home: Align(
          alignment: Alignment.topCenter,
          child: PiliGlassHeader(
            child: SizedBox(
              height: 96,
              child: Column(
                children: [
                  Text('搜索与操作'),
                  Text('统一标签栏'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(
      find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == 'LiquidGlassLens',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'primary unified header keeps controls below the system status bar',
    (tester) async {
      PiliGlass.debugEnabledOverride = true;
      const childKey = ValueKey('primary-header-controls');

      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(400, 800),
              viewPadding: EdgeInsets.only(top: 32),
            ),
            child: Align(
              alignment: Alignment.topCenter,
              child: PiliGlassHeader(
                primary: true,
                margin: EdgeInsets.zero,
                child: SizedBox(key: childKey, width: 200, height: 50),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(tester.getTopLeft(find.byKey(childKey)).dy, 32);
      expect(tester.getSize(find.byType(PiliGlassHeader)).height, 82);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('current style does not build a scroll-edge backdrop pass', (
    tester,
  ) async {
    PiliGlass.debugEnabledOverride = false;

    await tester.pumpWidget(
      const MaterialApp(
        home: PiliGlassScrollEdge(edge: PiliGlassEdge.top, height: 60),
      ),
    );

    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('Kyant material samples the raw backdrop without edge pre-blur', (
    tester,
  ) async {
    PiliGlass.debugEnabledOverride = true;
    PiliGlass.debugOpticsOverride = GlassOpticsProfile.kyant;

    await tester.pumpWidget(
      const MaterialApp(
        home: PiliGlassScrollEdge(edge: PiliGlassEdge.top, height: 60),
      ),
    );

    expect(find.byType(BackdropFilter), findsNothing);
    expect(find.byType(LiquidGlassScrollEdge), findsNothing);
  });

  testWidgets('liquid refresh indicator renders in the root overlay', (
    tester,
  ) async {
    PiliGlass.debugEnabledOverride = true;
    final refreshKey = GlobalKey<pili_refresh.RefreshIndicatorState>();
    final completed = Completer<void>();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: pili_refresh.RefreshIndicator(
            key: refreshKey,
            onRefresh: () => completed.future,
            indicatorDisplacement: 40,
            child: ListView(children: const [SizedBox(height: 1000)]),
          ),
        ),
      ),
    );

    final portal = tester.widget<OverlayPortal>(find.byType(OverlayPortal));
    expect(portal.overlayLocation, OverlayChildLocation.rootOverlay);
    refreshKey.currentState!.show();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    await tester.pump();
    expect(portal.controller.isShowing, isTrue);
    expect(
      find.byType(RefreshProgressIndicator, skipOffstage: false),
      findsOneWidget,
    );

    completed.complete();
    await tester.pumpAndSettle();
  });

  testWidgets(
    'liquid scroll padding inherits only vertical chrome by default',
    (
      tester,
    ) async {
      PiliGlass.debugEnabledOverride = true;
      EdgeInsets? resolved;

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(400, 800),
              viewPadding: EdgeInsets.only(bottom: 12),
            ),
            child: MainChromeInsets(
              insets: const EdgeInsets.fromLTRB(96, 112, 8, 104),
              child: Builder(
                builder: (context) {
                  resolved = MainChromeInsets.resolveScrollPadding(
                    context,
                    current: const EdgeInsets.only(bottom: 100),
                    liquidMinimum: const EdgeInsets.only(top: 7, bottom: 16),
                  );
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ),
      );

      expect(resolved, const EdgeInsets.fromLTRB(0, 112, 0, 104));
    },
  );

  testWidgets(
    'main chrome safe area reserves rail interactions only in liquid',
    (
      tester,
    ) async {
      const childKey = ValueKey('safe-main-content');

      Future<Rect> pump(bool liquid) async {
        PiliGlass.debugEnabledOverride = liquid;
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(liquid),
            home: const Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 400,
                height: 300,
                child: MainChromeInsets(
                  insets: EdgeInsets.only(left: 96, right: 8),
                  child: MainChromeSafeArea(
                    child: SizedBox.expand(key: childKey),
                  ),
                ),
              ),
            ),
          ),
        );
        return tester.getRect(find.byKey(childKey));
      }

      final currentRect = await pump(false);
      expect(currentRect.left, 0);
      expect(currentRect.width, 400);

      final liquidRect = await pump(true);
      expect(liquidRect.left, 96);
      expect(liquidRect.width, 296);
    },
  );

  testWidgets('overlay glass app bar keeps the body laid out and visible', (
    tester,
  ) async {
    PiliGlass.debugEnabledOverride = true;
    const bodyKey = ValueKey('settings-body');

    await tester.pumpWidget(
      const MaterialApp(
        home: SimpleScaffold(
          extendBodyBehindAppBar: true,
          appBar: PiliGlassAppBar(
            title: Text('设置'),
            bottomHeight: 46,
            bottom: Center(child: Text('搜索')),
          ),
          body: ColoredBox(
            key: bodyKey,
            color: Colors.blue,
            child: SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.getSize(find.byKey(bodyKey)), const Size(800, 600));
    expect(find.text('设置'), findsOneWidget);
    expect(find.text('搜索'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == 'LiquidGlassLens',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('selection state swaps inside one glass app bar lens', (
    tester,
  ) async {
    PiliGlass.debugEnabledOverride = true;

    await tester.pumpWidget(
      MaterialApp(
        home: SimpleScaffold(
          extendBodyBehindAppBar: true,
          appBar: PiliGlassSelectableAppBar(
            selecting: true,
            title: const Text('普通标题'),
            selectionTitle: const Text('已选: 2'),
            onCancel: () {},
            onSelectAll: () {},
            onRemove: () {},
            current: AppBar(title: const Text('当前风格')),
            bottomHeight: kTextTabBarHeight,
            bottom: const Text('统一标签栏'),
          ),
          body: const SizedBox.expand(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('已选: 2'), findsOneWidget);
    expect(find.text('统一标签栏'), findsOneWidget);
    expect(find.text('当前风格'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == 'LiquidGlassLens',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('main-tab glass app bar never infers a back button', (
    tester,
  ) async {
    PiliGlass.debugEnabledOverride = true;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => Scaffold(
                  appBar: PiliGlassSelectableAppBar(
                    selecting: false,
                    automaticallyImplyLeading: false,
                    title: const Text('观看记录'),
                    selectionTitle: const Text('已选: 0'),
                    onCancel: () {},
                    onSelectAll: () {},
                    onRemove: () {},
                  ),
                  body: const SizedBox.expand(),
                ),
              ),
            ),
            child: const Text('打开'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();

    expect(find.text('观看记录'), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);
  });

  testWidgets('current style keeps the native top tab bar unchanged', (
    tester,
  ) async {
    PiliGlass.debugEnabledOverride = false;
    const currentKey = ValueKey('native-top-tabs');

    await tester.pumpWidget(
      MaterialApp(
        home: DefaultTabController(
          length: 2,
          child: Builder(
            builder: (context) {
              final controller = DefaultTabController.of(context);
              return PiliGlassTabBar(
                controller: controller,
                labels: const ['推荐', '热门'],
                current: const SizedBox(key: currentKey),
              );
            },
          ),
        ),
      ),
    );

    expect(find.byKey(currentKey), findsOneWidget);
    expect(
      find.byKey(const ValueKey('lg-selection-pill-static')),
      findsNothing,
    );
    expect(find.byType(LiquidGlassLens), findsNothing);
  });

  testWidgets('liquid top tabs hand off to a moving refracting pill', (
    tester,
  ) async {
    PiliGlass.debugEnabledOverride = true;
    late TabController controller;
    final taps = <int>[];

    await tester.pumpWidget(
      MaterialApp(
        home: DefaultTabController(
          length: 3,
          child: Builder(
            builder: (context) {
              controller = DefaultTabController.of(context);
              return Center(
                child: SizedBox(
                  width: 320,
                  child: PiliGlassTabBar(
                    controller: controller,
                    labels: const ['直播', '推荐', '热门'],
                    onTap: taps.add,
                    current: const SizedBox.shrink(),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );

    expect(
      find.byKey(const ValueKey('lg-selection-pill-static')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('lg-selection-pill-moving')),
      findsNothing,
    );

    await tester.tap(find.text('热门'));
    await tester.pump();

    expect(controller.index, 2);
    expect(taps, [2]);
    final selectedColor = Theme.of(
      tester.element(find.text('热门')),
    ).colorScheme.primary;
    expect(tester.widget<Text>(find.text('热门')).style?.color, selectedColor);
    expect(
      find.byKey(const ValueKey('lg-selection-pill-moving')),
      findsOneWidget,
    );
    expect(find.byType(LiquidGlassLens), findsOneWidget);
    final movingLens = tester.element(find.byType(LiquidGlassLens));
    final movingLensSize = tester.getSize(find.byType(LiquidGlassLens));

    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 80));
    expect(
      identical(
        tester.element(find.byType(LiquidGlassLens)),
        movingLens,
      ),
      isTrue,
    );
    expect(
      tester.getSize(find.byType(LiquidGlassLens)).height,
      greaterThan(movingLensSize.height),
    );

    await tester.pump(const Duration(milliseconds: 260));
    expect(controller.indexIsChanging, isFalse);
    // The page has arrived, but the same lens must finish its landing.
    expect(tester.element(find.byType(LiquidGlassLens)), same(movingLens));

    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('lg-selection-pill-static')),
      findsOneWidget,
    );
    expect(find.byType(LiquidGlassLens), findsNothing);

    await tester.tap(find.text('热门'));
    await tester.pump();
    expect(taps, [2, 2]);
  });

  testWidgets('reduced motion changes top tabs without a glass transition', (
    tester,
  ) async {
    PiliGlass.debugEnabledOverride = true;
    late TabController controller;

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: DefaultTabController(
            length: 2,
            child: Builder(
              builder: (context) {
                controller = DefaultTabController.of(context);
                return PiliGlassTabBar(
                  controller: controller,
                  labels: const ['全部', '视频'],
                  current: const SizedBox.shrink(),
                );
              },
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('视频'));
    await tester.pump();

    expect(controller.index, 1);
    expect(
      find.byKey(const ValueKey('lg-selection-pill-moving')),
      findsNothing,
    );
    expect(find.byType(LiquidGlassLens), findsNothing);
  });

  testWidgets('reduced motion disables chrome deformation duration', (
    tester,
  ) async {
    Duration? duration;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(
            builder: (context) {
              duration = PiliGlass.motionDuration(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    expect(duration, Duration.zero);
  });

  testWidgets('liquid navigation supports two through six labelled items', (
    tester,
  ) async {
    for (final count in <int>[2, 3, 4, 5, 6]) {
      var selected = 0;
      final callbacks = <int>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(disableAnimations: true),
              child: Align(
                alignment: Alignment.bottomCenter,
                child: PiliGlassBottomNavigation(
                  selectedIndex: selected,
                  onChanged: (value) {
                    selected = value;
                    callbacks.add(value);
                  },
                  items: List.generate(
                    count,
                    (index) => PiliGlassNavigationItem(
                      label: '入口$index',
                      iconBuilder: (_) => const Icon(Icons.circle_outlined),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      for (var index = 0; index < count; index++) {
        expect(find.text('入口$index'), findsOneWidget);
      }

      await tester.tap(find.text('入口0'));
      await tester.pump();
      expect(callbacks, <int>[0]);
      callbacks.clear();

      await tester.tap(find.text('入口${count - 1}'));
      await tester.pump();
      expect(selected, count - 1);
      expect(callbacks, <int>[count - 1]);
    }
  });

  testWidgets('liquid navigation keeps selected holds for pill dragging', (
    tester,
  ) async {
    final callbacks = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.bottomCenter,
          child: PiliGlassBottomNavigation(
            selectedIndex: 0,
            onChanged: callbacks.add,
            items: List.generate(
              3,
              (index) => PiliGlassNavigationItem(
                label: '入口$index',
                iconBuilder: (_) => const Icon(Icons.circle_outlined),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('入口0').first),
    );
    await tester.pump(const Duration(milliseconds: 120));
    await gesture.up();
    await tester.pump();

    expect(callbacks, isEmpty);
  });

  testWidgets('liquid navigation fits a window narrower than 220dp', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(200, 400),
            disableAnimations: true,
          ),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: PiliGlassBottomNavigation(
              selectedIndex: 0,
              onChanged: (_) {},
              items: List.generate(
                6,
                (index) => PiliGlassNavigationItem(
                  label: '窄入口$index',
                  iconBuilder: (_) => const Icon(Icons.circle_outlined),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    final tabBar = find.byWidgetPredicate(
      (widget) => widget.runtimeType.toString() == 'LiquidGlassTabBar',
    );
    final dynamic tabBarWidget = tester.widget(tabBar);
    expect(tabBarWidget.width as double, lessThanOrEqualTo(176));
  });

  testWidgets('overlay sidebar keeps the body full width and wins hit tests', (
    tester,
  ) async {
    var sideTaps = 0;
    var bodyTaps = 0;
    const bodyKey = ValueKey('body');
    const sideKey = ValueKey('side');

    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox(
          width: 400,
          height: 300,
          child: MainLayout(
            overlaySideBar: true,
            sideBar: SizedBox(
              key: sideKey,
              width: 80,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => sideTaps++,
              ),
            ),
            bottomNav: null,
            body: GestureDetector(
              key: bodyKey,
              behavior: HitTestBehavior.opaque,
              onTap: () => bodyTaps++,
            ),
          ),
        ),
      ),
    );

    final layoutRect = tester.getRect(find.byType(MainLayout));
    expect(tester.getSize(find.byKey(bodyKey)).width, layoutRect.width);
    expect(tester.getTopLeft(find.byKey(bodyKey)).dx, layoutRect.left);

    await tester.tapAt(layoutRect.topLeft + const Offset(20, 20));
    expect(sideTaps, 1);
    expect(bodyTaps, 0);
  });

  testWidgets('reserved sidebar mode still offsets the body', (tester) async {
    const bodyKey = ValueKey('reserved-body');
    await tester.pumpWidget(
      const MaterialApp(
        home: SizedBox(
          width: 400,
          height: 300,
          child: MainLayout(
            sideBar: SizedBox(width: 80),
            bottomNav: null,
            body: SizedBox(key: bodyKey),
          ),
        ),
      ),
    );

    final layoutRect = tester.getRect(find.byType(MainLayout));
    expect(tester.getSize(find.byKey(bodyKey)).width, layoutRect.width - 80);
    expect(tester.getTopLeft(find.byKey(bodyKey)).dx, layoutRect.left + 80);
  });

  testWidgets('main chrome insets are inherited', (tester) async {
    EdgeInsets? value;
    await tester.pumpWidget(
      MainChromeInsets(
        insets: const EdgeInsets.only(left: 92, bottom: 104),
        child: Builder(
          builder: (context) {
            value = MainChromeInsets.of(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(value, const EdgeInsets.only(left: 92, bottom: 104));
  });

  testWidgets(
    'compact top tabs keep fixed cells and scroll selection visible',
    (
      tester,
    ) async {
      PiliGlass.debugEnabledOverride = true;
      late TabController controller;
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 180,
              child: DefaultTabController(
                length: 4,
                child: Builder(
                  builder: (context) {
                    controller = DefaultTabController.of(context);
                    return PiliGlassTabBar(
                      controller: controller,
                      labels: const ['全部', '稍后再看', '历史记录', '超长分类标签'],
                      compact: true,
                      height: 48,
                      padding: 4,
                      current: const SizedBox.shrink(),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final scrollable = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      expect(scrollable.position.maxScrollExtent, greaterThan(0));
      controller.index = 3;
      await tester.pumpAndSettle();
      expect(scrollable.position.pixels, greaterThan(0));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'compact tab refresh keeps vertical ancestor and manual offset fixed',
    (tester) async {
      PiliGlass.debugEnabledOverride = true;
      final outerController = PageController(initialPage: 1);
      final labels = ValueNotifier<List<String>>(
        const ['全部(318)', '稍后再看', '历史记录', '收藏夹项目'],
      );
      addTearDown(outerController.dispose);
      addTearDown(labels.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 240,
            height: 420,
            child: PageView(
              controller: outerController,
              scrollDirection: Axis.vertical,
              children: [
                const SizedBox.expand(),
                Align(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: 220,
                    child: DefaultTabController(
                      length: 4,
                      child: Builder(
                        builder: (context) => ValueListenableBuilder(
                          valueListenable: labels,
                          builder: (context, value, child) => PiliGlassTabBar(
                            controller: DefaultTabController.of(context),
                            labels: value,
                            compact: true,
                            height: 48,
                            padding: 4,
                            current: const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox.expand(),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      outerController.jumpToPage(1);
      await tester.pumpAndSettle();

      final tabFinder = find.byType(PiliGlassTabBar);
      final horizontalScrollable = find.descendant(
        of: tabFinder,
        matching: find.byType(Scrollable),
      );
      final horizontalPosition = tester
          .state<ScrollableState>(horizontalScrollable)
          .position;
      horizontalPosition.jumpTo(
        math.min(90, horizontalPosition.maxScrollExtent),
      );
      await tester.pump();
      expect(horizontalPosition.pixels, greaterThan(0));

      final outerOffset = outerController.offset;
      final headerTop = tester.getTopLeft(tabFinder).dy;
      final manualOffset = horizontalPosition.pixels;
      labels.value = const [
        '全部(316)',
        '稍后再看',
        '历史记录',
        '收藏夹项目',
      ];

      for (var frame = 0; frame < 20; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(outerController.offset, closeTo(outerOffset, 0.01));
        expect(tester.getTopLeft(tabFinder).dy, closeTo(headerTop, 0.01));
        expect(horizontalPosition.pixels, closeTo(manualOffset, 0.01));
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'compact tab selection scrolls only its local horizontal position',
    (tester) async {
      PiliGlass.debugEnabledOverride = true;
      final outerController = PageController(initialPage: 1);
      late TabController tabController;
      addTearDown(outerController.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 260,
            height: 240,
            child: PageView(
              controller: outerController,
              children: [
                const SizedBox.expand(),
                Center(
                  child: SizedBox(
                    width: 180,
                    child: DefaultTabController(
                      length: 4,
                      child: Builder(
                        builder: (context) {
                          tabController = DefaultTabController.of(context);
                          return PiliGlassTabBar(
                            controller: tabController,
                            labels: const [
                              '全部',
                              '稍后再看',
                              '历史记录',
                              '超长分类标签',
                            ],
                            compact: true,
                            height: 48,
                            padding: 4,
                            current: const SizedBox.shrink(),
                          );
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox.expand(),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      outerController.jumpToPage(1);
      await tester.pumpAndSettle();

      final outerOffset = outerController.offset;
      final tabFinder = find.byType(PiliGlassTabBar);
      final headerTop = tester.getTopLeft(tabFinder).dy;
      final horizontalPosition = tester
          .state<ScrollableState>(
            find.descendant(
              of: tabFinder,
              matching: find.byType(Scrollable),
            ),
          )
          .position;
      tabController.index = 3;

      for (var frame = 0; frame < 20; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(outerController.offset, closeTo(outerOffset, 0.01));
        expect(tester.getTopLeft(tabFinder).dy, closeTo(headerTop, 0.01));
      }
      expect(horizontalPosition.pixels, greaterThan(0));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'compact tab responds safely to resize controller replacement and dispose',
    (tester) async {
      PiliGlass.debugEnabledOverride = true;
      final harnessKey = GlobalKey<_CompactTabsHarnessState>();
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: _CompactTabsHarness(key: harnessKey),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final tabFinder = find.byType(PiliGlassTabBar);
      final horizontalPosition = tester
          .state<ScrollableState>(
            find.descendant(
              of: tabFinder,
              matching: find.byType(Scrollable),
            ),
          )
          .position;
      expect(horizontalPosition.maxScrollExtent, 0);

      harnessKey.currentState!.resize(150);
      await tester.pumpAndSettle();
      expect(horizontalPosition.maxScrollExtent, greaterThan(0));

      harnessKey.currentState!.replaceController(initialIndex: 2);
      await tester.pumpAndSettle();
      expect(horizontalPosition.pixels, greaterThan(0));

      harnessKey.currentState!.replaceController(initialIndex: 0);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('open dialog refreshes only its glass background', (
    tester,
  ) async {
    PiliGlass.debugEnabledOverride = true;
    final scheme = ColorScheme.fromSeed(seedColor: Colors.blue);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          colorScheme: scheme,
          extensions: [
            PiliGlassTheme.fromColorScheme(scheme),
            const MaterialUISurfaceTheme(
              builder: buildPiliGlassMaterialSurface,
            ),
          ],
        ),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (context) => const AlertDialog(
                title: Text('输入测试'),
                content: TextField(key: ValueKey('dialog-input')),
              ),
            ),
            child: const Text('打开'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
    expect(find.byType(LiquidGlassLens), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('dialog-input')), 'draft');

    notifyPiliGlassSurfaces();
    await tester.pump();
    expect(find.text('draft'), findsOneWidget);
    expect(find.byType(LiquidGlassLens), findsOneWidget);

    PiliGlass.debugEnabledOverride = false;
    notifyPiliGlassSurfaces();
    await tester.pump();
    expect(find.text('draft'), findsOneWidget);
    expect(find.byType(LiquidGlassLens), findsNothing);
  });

  testWidgets('bottom selection sheets require explicit surface opt-in', (
    tester,
  ) async {
    PiliGlass.debugEnabledOverride = true;
    final scheme = ColorScheme.fromSeed(seedColor: Colors.blue);

    Future<void> showSheet(BuildContext context, bool useGlass) {
      return showModalBottomSheet<void>(
        context: context,
        useMaterialUISurface: useGlass,
        builder: (context) => SizedBox(
          height: 160,
          child: Column(
            children: [
              Text(useGlass ? 'glass-sheet' : 'plain-sheet'),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('close-sheet'),
              ),
            ],
          ),
        ),
      );
    }

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          colorScheme: scheme,
          extensions: [
            PiliGlassTheme.fromColorScheme(scheme),
            const MaterialUISurfaceTheme(
              builder: buildPiliGlassMaterialSurface,
            ),
          ],
        ),
        home: Builder(
          builder: (context) => Column(
            children: [
              TextButton(
                onPressed: () => showSheet(context, false),
                child: const Text('open-plain-sheet'),
              ),
              TextButton(
                onPressed: () => showSheet(context, true),
                child: const Text('open-glass-sheet'),
              ),
            ],
          ),
        ),
      ),
    );

    await tester.tap(find.text('open-plain-sheet'));
    await tester.pumpAndSettle();
    expect(find.text('plain-sheet'), findsOneWidget);
    expect(find.byType(LiquidGlassLens), findsNothing);
    await tester.tap(find.text('close-sheet'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('open-glass-sheet'));
    await tester.pumpAndSettle();
    expect(find.text('glass-sheet'), findsOneWidget);
    expect(find.byType(LiquidGlassLens), findsOneWidget);
  });

  testWidgets(
    'bottom sheet material surface preserves top corner radius instead of zero',
    (tester) async {
      PiliGlass.debugEnabledOverride = true;
      PiliGlass.debugOpticsOverride = GlassOpticsProfile.kyant;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => buildPiliGlassMaterialSurface(
              context,
              const MaterialUISurfaceDetails(
                kind: MaterialUISurfaceKind.bottomSheet,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
                ),
              ),
              const SizedBox.shrink(),
            ),
          ),
        ),
      );

      final lens = tester.widget<LiquidGlassLens>(find.byType(LiquidGlassLens));
      expect(lens.style.shape?.cornerRadius, 25);
    },
  );

  testWidgets(
    'Kyant style adapts across light, dark, and pure-black themes with static dispersion',
    (tester) async {
      PiliGlass.debugOpticsOverride = GlassOpticsProfile.kyant;
      PiliGlass.debugSettingsOverride = LiquidGlassSettings.official;
      late LiquidGlassStyle lightPanel;
      late LiquidGlassStyle darkPanel;
      late LiquidGlassStyle pureBlackPanel;
      late LiquidGlassStyle darkPill;

      await tester.pumpWidget(
        MaterialApp(
          home: Column(
            children: [
              Theme(
                data: ThemeData(
                  colorScheme: ColorScheme.fromSeed(
                    seedColor: Colors.pink,
                    brightness: Brightness.light,
                  ),
                ),
                child: Builder(
                  builder: (context) {
                    lightPanel = PiliGlass.styleFor(
                      context,
                      role: PiliGlassMaterialRole.panel,
                    );
                    return const SizedBox.shrink();
                  },
                ),
              ),
              Theme(
                data: ThemeData(
                  colorScheme: ColorScheme.fromSeed(
                    seedColor: Colors.pink,
                    brightness: Brightness.dark,
                  ),
                ),
                child: Builder(
                  builder: (context) {
                    darkPanel = PiliGlass.styleFor(
                      context,
                      role: PiliGlassMaterialRole.panel,
                    );
                    darkPill = PiliGlass.selectionPillGlassStyle(
                      context,
                      radius: 28,
                    );
                    return const SizedBox.shrink();
                  },
                ),
              ),
              Theme(
                data: ThemeData(
                  colorScheme: ColorScheme.fromSeed(
                    seedColor: Colors.pink,
                    brightness: Brightness.dark,
                  ).copyWith(surface: Colors.black),
                ),
                child: Builder(
                  builder: (context) {
                    pureBlackPanel = PiliGlass.styleFor(
                      context,
                      role: PiliGlassMaterialRole.panel,
                    );
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ],
          ),
        ),
      );

      expect(lightPanel.refraction.chromaticAberration, greaterThan(0));
      expect(darkPanel.appearance.color, isNot(lightPanel.appearance.color));
      expect(
        pureBlackPanel.appearance.color,
        isNot(darkPanel.appearance.color),
      );
      expect(
        pureBlackPanel.shape!.lightIntensity,
        greaterThan(darkPanel.shape!.lightIntensity),
      );
      expect(darkPill.appearance.color, const Color(0x14FFFFFF));
    },
  );

  testWidgets(
    'PiliGlassTabBar auto-switches to horizontal scrolling when many tabs are cramped',
    (tester) async {
      PiliGlass.debugEnabledOverride = true;
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 320,
              child: DefaultTabController(
                length: 7,
                child: Builder(
                  builder: (context) => PiliGlassTabBar(
                    controller: DefaultTabController.of(context),
                    labels: const ['视频', '番剧', '影视', '专栏', '笔记', '话题', '课堂'],
                    current: const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final scrollable = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      expect(scrollable.position.maxScrollExtent, greaterThan(0));
      expect(PiliGlass.playbackBarClearance, PiliGlass.playbackBarHeight + 8);
    },
  );

  testWidgets(
    'popupMenu glass surface promotes tiny default radius to 20 and clips foreground',
    (tester) async {
      PiliGlass.debugEnabledOverride = true;
      addTearDown(() => PiliGlass.debugEnabledOverride = null);

      Future<double> radiusFor(ShapeBorder? shape) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => SizedBox(
                width: 120,
                height: 200,
                child: buildPiliGlassMaterialSurface(
                  context,
                  MaterialUISurfaceDetails(
                    kind: MaterialUISurfaceKind.popupMenu,
                    shape: shape,
                  ),
                  const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        );
        return tester.widget<PiliGlassSurface>(find.byType(PiliGlassSurface)).radius;
      }

      expect(await radiusFor(null), 20.0);
      expect(
        await radiusFor(
          const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(4)),
          ),
        ),
        20.0,
      );
      expect(
        await radiusFor(
          const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(14)),
          ),
        ),
        14.0,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            useMaterial3: true,
            popupMenuTheme: const PopupMenuThemeData(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(20)),
              ),
            ),
            extensions: const [
              MaterialUISurfaceTheme(builder: buildPiliGlassMaterialSurface),
            ],
          ),
          home: Scaffold(
            body: Center(
              child: PopupMenuButton<String>(
                initialValue: '自动',
                itemBuilder: (_) => const [
                  PopupMenuItem(value: '拉伸', child: Text('拉伸')),
                  PopupMenuItem(value: '自动', child: Text('自动')),
                ],
                child: const Text('画面比例'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('画面比例'));
      await tester.pumpAndSettle();

      expect(
        tester.widget<PiliGlassSurface>(find.byType(PiliGlassSurface)).radius,
        20.0,
      );
      final menuSurface = tester.widget<MaterialUISurface>(
        find.byType(MaterialUISurface),
      );
      final foregroundMaterial = menuSurface.child as Material;
      expect(foregroundMaterial.clipBehavior, Clip.antiAlias);
      // Selected item renders inset rounded pill instead of edge-to-edge ColoredBox.
      expect(
        find.descendant(
          of: find.byType(MaterialUISurface),
          matching: find.byType(ColoredBox),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(MaterialUISurface),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is DecoratedBox &&
                widget.decoration is BoxDecoration &&
                (widget.decoration as BoxDecoration).borderRadius ==
                    const BorderRadius.all(Radius.circular(12)),
          ),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'PiliGlassPressable animates on press without blocking child InkWell taps',
    (tester) async {
      PiliGlass.debugEnabledOverride = true;
      addTearDown(() => PiliGlass.debugEnabledOverride = null);
      var tapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: PiliGlassPressable(
                highlightRadius: const BorderRadius.all(Radius.circular(16)),
                child: InkWell(
                  onTap: () => tapped = true,
                  child: const SizedBox(
                    width: 80,
                    height: 44,
                    child: Center(child: Text('点击')),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('点击')),
      );
      await tester.pump(const Duration(milliseconds: 60));
      expect(
        tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
        0.96,
      );
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tapped, isTrue);
      expect(
        tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
        1.0,
      );
    },
  );

  testWidgets(
    'CustomToast, LoadingWidget, and NotifyWarning use PiliGlassSurface in Liquid mode',
    (tester) async {
      PiliGlass.debugEnabledOverride = true;
      addTearDown(() => PiliGlass.debugEnabledOverride = null);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CustomToast('已点赞'),
                LoadingWidget('加载中'),
                NotifyWarning('网络异常'),
              ],
            ),
          ),
        ),
      );

      expect(find.byType(PiliGlassSurface), findsNWidgets(3));
      expect(find.text('已点赞'), findsOneWidget);
      expect(find.text('加载中'), findsOneWidget);
      expect(find.text('网络异常'), findsOneWidget);

      PiliGlass.debugEnabledOverride = false;
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                LoadingWidget('加载中'),
                NotifyWarning('网络异常'),
              ],
            ),
          ),
        ),
      );
      expect(find.byType(PiliGlassSurface), findsNothing);
    },
  );

  testWidgets(
    'non-snapshotting Android page transitions avoid SnapshotWidget during animation',
    (tester) async {
      for (final builder in const <PageTransitionsBuilder>[
        FadeForwardsPageTransitionsBuilder(allowSnapshotting: false),
        ZoomPageTransitionsBuilder(
          allowSnapshotting: false,
          allowEnterRouteSnapshotting: false,
        ),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(builder),
            theme: ThemeData(
              useMaterial3: true,
              platform: TargetPlatform.android,
              pageTransitionsTheme: PageTransitionsTheme(
                builders: {TargetPlatform.android: builder},
              ),
            ),
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const Scaffold(
                      body: Center(child: Text('目标页')),
                    ),
                  ),
                ),
                child: const Text('跳转'),
              ),
            ),
          ),
        );

        await tester.tap(find.text('跳转'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));

        expect(find.byType(SnapshotWidget), findsNothing);
        expect(find.text('目标页'), findsOneWidget);
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets(
    'PiliGlassRail respects top/bottom viewPadding and removes them for child',
    (tester) async {
      PiliGlass.debugEnabledOverride = true;
      addTearDown(() => PiliGlass.debugEnabledOverride = null);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1238, 826);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      EdgeInsets? innerPadding;
      const surfaceKey = ValueKey('rail-surface');

      await tester.pumpWidget(
        Theme(
          data: ThemeData.light(),
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(1238, 826),
              padding: EdgeInsets.only(top: 38, bottom: 20),
              viewPadding: EdgeInsets.only(top: 38, bottom: 20),
            ),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: 146,
                  height: 826,
                  child: PiliGlassRail(
                    margin: const EdgeInsets.fromLTRB(
                      PiliGlass.railGap,
                      PiliGlassSidebarPageHeader.verticalMargin,
                      PiliGlass.railGap,
                      PiliGlass.railGap,
                    ),
                    child: Builder(
                      key: surfaceKey,
                      builder: (context) {
                        innerPadding = MediaQuery.paddingOf(context);
                        return const SizedBox.expand();
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      final surfaceRect = tester.getRect(find.byKey(surfaceKey));
      expect(
        surfaceRect.top,
        38 + PiliGlassSidebarPageHeader.verticalMargin,
      );
      expect(
        surfaceRect.bottom,
        826 - 20 - PiliGlass.railGap,
      );
      expect(innerPadding?.top, 0);
      expect(innerPadding?.bottom, 0);
    },
  );
}

class _CompactTabsHarness extends StatefulWidget {
  const _CompactTabsHarness({super.key});

  @override
  State<_CompactTabsHarness> createState() => _CompactTabsHarnessState();
}

class _CompactTabsHarnessState extends State<_CompactTabsHarness>
    with TickerProviderStateMixin {
  late TabController _controller = TabController(length: 3, vsync: this);
  double _width = 320;

  void resize(double width) => setState(() => _width = width);

  void replaceController({required int initialIndex}) {
    final oldController = _controller;
    setState(() {
      _controller = TabController(
        length: 3,
        initialIndex: initialIndex,
        vsync: this,
      );
    });
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => oldController.dispose(),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _width,
      child: PiliGlassTabBar(
        controller: _controller,
        labels: const ['全部', '稍后再看', '历史记录'],
        compact: true,
        height: 48,
        padding: 4,
        current: const SizedBox.shrink(),
      ),
    );
  }
}

// Replay the production shadow painter with its original blend operation;
// this avoids duplicating its geometry, blur, alpha or deformation formulas.
class _MultiplyShadowCanvas implements Canvas {
  _MultiplyShadowCanvas(this.delegate);

  final Canvas delegate;
  BlendMode? originalBlendMode;

  @override
  void drawPath(Path path, Paint paint) {
    originalBlendMode = paint.blendMode;
    delegate.drawPath(path, paint..blendMode = BlendMode.multiply);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
