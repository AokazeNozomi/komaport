// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:komaport_ui/src/glass/glass_theme.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

/// Visual weight for [GlassButton].
enum GlassButtonStyle {
  /// Neutral translucent glass button.
  regular,

  /// Tinted high-emphasis glass button for primary actions.
  prominent,
}

/// Interactive Liquid Glass capsule button with spring stretch and touch glow.
final class GlassButton extends StatelessWidget {
  const GlassButton.custom({
    required this.onTap,
    required this.child,
    this.enabled = true,
    this.useOwnLayer = false,
    this.height,
    this.width,
    this.style = GlassButtonStyle.regular,
    this.tintColor,
    this.shape = const LiquidRoundedSuperellipse(borderRadius: 22),
    this.stretch = 0.15,
    this.label,
    super.key,
  });

  final VoidCallback onTap;
  final Widget child;
  final bool enabled;
  final bool useOwnLayer;
  final double? height;
  final double? width;
  final GlassButtonStyle style;
  final Color? tintColor;
  final LiquidShape shape;
  final double stretch;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final GlassThemeData theme = GlassTheme.of(context);
    final Brightness brightness = theme.brightness ?? Theme.of(context).brightness;
    final LiquidGlassSettings settings = theme.settingsFor(brightness);
    final bool effectiveFake = theme.fake || MediaQuery.highContrastOf(context);
    final List<BoxShadow> shadows = theme.shadowsFor(brightness);

    final Color? effectiveTint = switch ((style, tintColor)) {
      (GlassButtonStyle.prominent, final Color tint) => tint.withValues(alpha: enabled ? tint.a * 0.88 : tint.a * 0.35),
      (_, final Color? tint) => tint,
    };

    final LiquidGlassAppearance appearance = style == GlassButtonStyle.prominent && effectiveTint != null
        ? LiquidGlassAppearance.ios27Regular(
            brightness: brightness,
            tint: effectiveTint,
            visibility: enabled ? 1.0 : 0.72,
          )
        : theme.appearanceFor(
            brightness,
            tint: effectiveTint,
            visibility: enabled ? 1.0 : 0.72,
          );

    final Widget content = GlassGlow(
      child: Align(
        widthFactor: width == null ? 1.0 : null,
        heightFactor: height == null ? 1.0 : null,
        child: child,
      ),
    );

    Widget glass = useOwnLayer
        ? LiquidGlass.withOwnLayer(
            settings: settings,
            appearance: appearance,
            shape: shape,
            shadows: shadows,
            fake: effectiveFake,
            useBackdropGroup: true,
            child: content,
          )
        : LiquidGlass.auto(
            settings: settings,
            appearance: appearance,
            shape: shape,
            shadows: shadows,
            fake: effectiveFake,
            useBackdropGroup: true,
            child: content,
          );

    if (width != null || height != null) {
      glass = SizedBox(
        width: width,
        height: height,
        child: glass,
      );
    }

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? onTap : null,
          child: LiquidStretch(
            interactionScale: enabled ? 1.03 : 1.0,
            stretch: enabled ? stretch : 0.0,
            child: glass,
          ),
        ),
      ),
    );
  }
}

/// Circular icon button rendered as either refractive Liquid Glass or a solid
/// monochrome fill (for controls placed inside another glass platter).
final class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    required this.icon,
    required this.onPressed,
    this.surfaceStyle = GlassSurfaceStyle.glass,
    this.useOwnLayer = false,
    this.color,
    this.size = 40,
    this.iconSize = 18,
    this.semanticLabel,
    super.key,
  });

  final Widget icon;
  final VoidCallback? onPressed;
  final GlassSurfaceStyle surfaceStyle;
  final bool useOwnLayer;
  final Color? color;
  final double size;
  final double iconSize;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final Widget themedIcon = IconTheme.merge(
      data: IconThemeData(size: iconSize),
      child: icon,
    );

    Widget button;
    if (surfaceStyle == GlassSurfaceStyle.solid) {
      final Brightness brightness = Theme.of(context).brightness;
      final Color fill = color ?? (brightness == Brightness.dark ? const Color(0x1EFFFFFF) : const Color(0x12000000));
      button = SizedBox.square(
        dimension: size,
        child: DecoratedBox(
          decoration: BoxDecoration(shape: BoxShape.circle, color: fill),
          child: CupertinoButton(
            padding: EdgeInsetsDirectional.zero,
            minimumSize: Size.square(size),
            onPressed: onPressed,
            child: Center(child: themedIcon),
          ),
        ),
      );
    } else {
      final GlassThemeData theme = GlassTheme.of(context);
      final Brightness brightness = theme.brightness ?? Theme.of(context).brightness;
      final LiquidGlassSettings settings = theme.settingsFor(brightness);
      final LiquidGlassAppearance appearance = theme.appearanceFor(
        brightness,
        tint: color,
        visibility: enabled ? 1.0 : 0.65,
      );
      final bool effectiveFake = theme.fake || MediaQuery.highContrastOf(context);
      final List<BoxShadow> shadows = theme.shadowsFor(brightness);
      final Widget content = GlassGlow(child: Center(child: themedIcon));

      final Widget glass = SizedBox.square(
        dimension: size,
        child: useOwnLayer
            ? LiquidGlass.withOwnLayer(
                settings: settings,
                appearance: appearance,
                shape: const LiquidOval(),
                shadows: shadows,
                fake: effectiveFake,
                useBackdropGroup: true,
                child: content,
              )
            : LiquidGlass.auto(
                settings: settings,
                appearance: appearance,
                shape: const LiquidOval(),
                shadows: shadows,
                fake: effectiveFake,
                useBackdropGroup: true,
                child: content,
              ),
      );

      button = MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onPressed,
          child: LiquidStretch(
            interactionScale: enabled ? 1.05 : 1.0,
            stretch: enabled ? 0.15 : 0.0,
            child: glass,
          ),
        ),
      );
    }

    button = Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel,
      child: button,
    );

    if (semanticLabel case final label? when label.isNotEmpty) {
      button = Tooltip(message: label, child: button);
    }

    return button;
  }
}

/// Action descriptor inside a [GlassButtonGroup].
@immutable
final class GlassButtonGroupItem {
  const GlassButtonGroupItem({
    required this.icon,
    required this.label,
    this.onTap,
  });

  final Widget icon;
  final String label;
  final VoidCallback? onTap;
}

/// Single refractive capsule grouping related icon actions with optional
/// hairline dividers.
final class GlassButtonGroup extends StatelessWidget {
  const GlassButtonGroup.icons({
    required this.items,
    this.useOwnLayer = false,
    this.showDividers = true,
    this.borderRadius = 22,
    this.iconSize = 17,
    this.itemPadding = const EdgeInsetsDirectional.all(10),
    super.key,
  });

  final List<GlassButtonGroupItem> items;
  final bool useOwnLayer;
  final bool showDividers;
  final double borderRadius;
  final double iconSize;
  final EdgeInsetsGeometry itemPadding;

  @override
  Widget build(BuildContext context) {
    final GlassThemeData theme = GlassTheme.of(context);
    final Brightness brightness = theme.brightness ?? Theme.of(context).brightness;
    final LiquidGlassSettings settings = theme.settingsFor(brightness);
    final LiquidGlassAppearance appearance = theme.appearanceFor(brightness);
    final bool effectiveFake = theme.fake || MediaQuery.highContrastOf(context);
    final List<BoxShadow> shadows = theme.shadowsFor(brightness);
    final dividerColor = brightness == Brightness.dark ? const Color(0x28FFFFFF) : const Color(0x1E000000);

    final Widget row = GlassGlow(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final (int i, GlassButtonGroupItem item) in items.indexed) ...<Widget>[
            if (showDividers && i > 0) Container(width: 0.75, height: 18, color: dividerColor),
            Tooltip(
              message: item.label,
              child: Semantics(
                button: true,
                enabled: item.onTap != null,
                label: item.label,
                child: CupertinoButton(
                  padding: itemPadding,
                  minimumSize: Size.zero,
                  onPressed: item.onTap,
                  child: IconTheme.merge(
                    data: IconThemeData(size: iconSize),
                    child: item.icon,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );

    final LiquidShape shape = LiquidRoundedSuperellipse(borderRadius: borderRadius);
    final Widget glass = useOwnLayer
        ? LiquidGlass.withOwnLayer(
            settings: settings,
            appearance: appearance,
            shape: shape,
            shadows: shadows,
            fake: effectiveFake,
            useBackdropGroup: true,
            child: row,
          )
        : LiquidGlass.auto(
            settings: settings,
            appearance: appearance,
            shape: shape,
            shadows: shadows,
            fake: effectiveFake,
            useBackdropGroup: true,
            child: row,
          );

    return LiquidStretch(
      interactionScale: 1.02,
      stretch: 0.1,
      child: glass,
    );
  }
}
