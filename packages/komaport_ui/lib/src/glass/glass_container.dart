// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:komaport_ui/src/glass/glass_theme.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

/// General-purpose container rendering either live refractive Liquid Glass
/// ([GlassSurfaceStyle.glass]) or an opaque shaped surface
/// ([GlassSurfaceStyle.solid]).
final class GlassContainer extends StatelessWidget {
  const GlassContainer({
    required this.child,
    this.width,
    this.height,
    this.padding,
    this.margin,
    this.shape = const LiquidRoundedSuperellipse(borderRadius: 20),
    this.surfaceStyle = GlassSurfaceStyle.glass,
    this.useOwnLayer = false,
    this.color,
    this.clipBehavior = Clip.antiAlias,
    this.shadows,
    this.fake = false,
    super.key,
  });

  /// Card-oriented constructor sharing the same optical surface options.
  const GlassContainer.card({
    required this.child,
    this.width,
    this.height,
    this.padding,
    this.margin,
    this.shape = const LiquidRoundedSuperellipse(borderRadius: 20),
    this.surfaceStyle = GlassSurfaceStyle.glass,
    this.useOwnLayer = false,
    this.color,
    this.clipBehavior = Clip.antiAlias,
    this.shadows,
    this.fake = false,
    super.key,
  });

  final Widget child;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final LiquidShape shape;
  final GlassSurfaceStyle surfaceStyle;
  final bool useOwnLayer;
  final Color? color;
  final Clip clipBehavior;
  final List<BoxShadow>? shadows;
  final bool fake;

  @override
  Widget build(BuildContext context) {
    final GlassThemeData theme = GlassTheme.of(context);
    final Brightness brightness = theme.brightness ?? Theme.of(context).brightness;

    if (surfaceStyle == GlassSurfaceStyle.solid) {
      final Color fillColor =
          color ?? (brightness == Brightness.dark ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF));
      return Container(
        width: width,
        height: height,
        margin: margin,
        padding: padding,
        clipBehavior: clipBehavior,
        decoration: ShapeDecoration(
          shape: shape,
          color: fillColor,
          shadows: shadows,
        ),
        child: child,
      );
    }

    final LiquidGlassSettings settings = theme.settingsFor(brightness);
    final LiquidGlassAppearance appearance = theme.appearanceFor(brightness, tint: color);
    final bool effectiveFake = fake || theme.fake || MediaQuery.highContrastOf(context);
    final List<BoxShadow> effectiveShadows = shadows ?? theme.shadowsFor(brightness);
    final Widget paddedChild = padding != null ? Padding(padding: padding!, child: child) : child;

    Widget glass = useOwnLayer
        ? LiquidGlass.withOwnLayer(
            settings: settings,
            appearance: appearance,
            shape: shape,
            clipBehavior: clipBehavior,
            shadows: effectiveShadows,
            fake: effectiveFake,
            useBackdropGroup: true,
            child: paddedChild,
          )
        : LiquidGlass.auto(
            settings: settings,
            appearance: appearance,
            shape: shape,
            clipBehavior: clipBehavior,
            shadows: effectiveShadows,
            fake: effectiveFake,
            useBackdropGroup: true,
            child: paddedChild,
          );

    if (width != null || height != null) {
      glass = SizedBox(
        width: width,
        height: height,
        child: glass,
      );
    }

    if (margin != null) {
      glass = Padding(
        padding: margin!,
        child: glass,
      );
    }

    return glass;
  }
}
