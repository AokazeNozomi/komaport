// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

/// Rendering mode for KomaPort glass surfaces.
///
/// Use [solid] for nested controls inside an existing floating glass platter
/// (or modal sheet canvases) to preserve Apple Liquid Glass hierarchy without
/// glass-on-glass stacking or redundant shader passes.
enum GlassSurfaceStyle {
  /// Live refractive Liquid Glass rendered by `liquid_glass_renderer`.
  glass,

  /// Opaque solid surface with zero backdrop shader passes.
  solid,
}

/// Optical preset family matching Apple iOS 27 Liquid Glass materials.
enum GlassOpticalProfile {
  /// Standard frosted glass used for floating chrome, bars, cards, and buttons.
  regular,

  /// Clear luminous crystal glass with subtle chromatic dispersion.
  clear,
}

/// Immutable configuration supplied via [GlassTheme] to KomaPort glass widgets.
@immutable
final class GlassThemeData {
  const GlassThemeData({
    this.brightness,
    this.profile = GlassOpticalProfile.regular,
    this.tintAmount = 0.0,
    this.fake = false,
  });

  /// Creates an iOS 27 calibrated glass theme configuration.
  factory GlassThemeData.ios27({
    Brightness? brightness,
    GlassOpticalProfile profile = GlassOpticalProfile.regular,
    double tintAmount = 0.0,
    bool fake = false,
  }) => GlassThemeData(
    brightness: brightness,
    profile: profile,
    tintAmount: tintAmount,
    fake: fake,
  );

  /// Explicit brightness override, or `null` to follow [Theme.of].
  final Brightness? brightness;

  /// Active optical material profile.
  final GlassOpticalProfile profile;

  /// iOS 27 Liquid Glass tint slider position in `[0, 1]`.
  final double tintAmount;

  /// Forces the lightweight fake glass renderer when `true`.
  final bool fake;

  /// Optical settings for the resolved [brightness].
  LiquidGlassSettings settingsFor(Brightness brightness) => switch (profile) {
    GlassOpticalProfile.regular => LiquidGlassSettings.ios27Regular(
      brightness: brightness,
      tintAmount: tintAmount,
    ),
    GlassOpticalProfile.clear => LiquidGlassSettings.ios27Clear(tintAmount: tintAmount).copyWith(
      frost: 4.5,
      dispersion: brightness == Brightness.dark ? -0.05 : -0.04,
    ),
  };

  /// Per-shape appearance for the resolved [brightness].
  LiquidGlassAppearance appearanceFor(
    Brightness brightness, {
    Color? tint,
    double visibility = 1.0,
  }) {
    final Color effectiveTint = tint ?? const Color(0x00007AFF);
    return switch (profile) {
      GlassOpticalProfile.regular => LiquidGlassAppearance.ios27Regular(
        brightness: brightness,
        tint: effectiveTint,
        visibility: visibility,
      ),
      GlassOpticalProfile.clear => LiquidGlassAppearance.ios27Clear(
        tint: effectiveTint,
        visibility: visibility,
      ),
    };
  }

  /// Pure unblurred refractive lens settings for sliding tab/segment thumbs.
  LiquidGlassSettings get lensSettings => LiquidGlassSettings.ios27Clear();

  /// Pure unblurred refractive lens appearance for sliding tab/segment thumbs.
  LiquidGlassAppearance get lensAppearance => const LiquidGlassAppearance.ios27Clear();

  /// Subtle iOS 27 ambient drop shadow cut out cleanly behind glass silhouettes.
  List<BoxShadow> shadowsFor(Brightness brightness) => <BoxShadow>[
    BoxShadow(
      color: brightness == Brightness.dark ? const Color(0x38000000) : const Color(0x18000000),
      blurRadius: 20,
      offset: const Offset(0, 6),
    ),
  ];

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is GlassThemeData &&
        other.brightness == brightness &&
        other.profile == profile &&
        other.tintAmount == tintAmount &&
        other.fake == fake;
  }

  @override
  int get hashCode => Object.hash(brightness, profile, tintAmount, fake);
}

/// Inherited scope supplying [GlassThemeData] to descendant glass widgets.
final class GlassTheme extends InheritedWidget {
  const GlassTheme({
    required this.data,
    required super.child,
    super.key,
  });

  final GlassThemeData data;

  /// Returns the nearest [GlassThemeData], or `null` when none is mounted.
  static GlassThemeData? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GlassTheme>()?.data;

  /// Returns the nearest [GlassThemeData], falling back to defaults.
  static GlassThemeData of(BuildContext context) => maybeOf(context) ?? const GlassThemeData();

  @override
  bool updateShouldNotify(GlassTheme oldWidget) => data != oldWidget.data;
}

/// Convenience [LiquidGlassLayer] bound to the ambient [GlassTheme] and
/// high-contrast accessibility settings.
final class GlassLayer extends StatelessWidget {
  const GlassLayer({
    required this.child,
    this.settings,
    this.defaultAppearance,
    this.fake = false,
    this.useBackdropGroup = false,
    this.backdropKey,
    super.key,
  });

  final Widget child;
  final LiquidGlassSettings? settings;
  final LiquidGlassAppearance? defaultAppearance;
  final bool fake;
  final bool useBackdropGroup;
  final BackdropKey? backdropKey;

  @override
  Widget build(BuildContext context) {
    final GlassThemeData theme = GlassTheme.of(context);
    final Brightness brightness = theme.brightness ?? Theme.of(context).brightness;
    final bool effectiveFake = fake || theme.fake || MediaQuery.highContrastOf(context);

    return LiquidGlassLayer(
      settings: settings ?? theme.settingsFor(brightness),
      defaultAppearance: defaultAppearance ?? theme.appearanceFor(brightness),
      fake: effectiveFake,
      useBackdropGroup: useBackdropGroup,
      backdropKey: backdropKey,
      child: child,
    );
  }
}
