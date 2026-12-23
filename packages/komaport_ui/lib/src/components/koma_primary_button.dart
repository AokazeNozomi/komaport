// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart';
import 'package:komaport_ui/src/glass/glass_buttons.dart';
import 'package:komaport_ui/src/theme/koma_theme.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

/// Prominent sapphire Apple Liquid Glass capsule CTA (`borderRadius: 25`)
/// adhering to iOS 26 HIG primary-action restraint.
final class KomaPrimaryButton extends StatelessWidget {
  const KomaPrimaryButton({
    required this.label,
    required this.onPressed,
    this.leading,
    this.enabled = true,
    this.height = 46,
    this.padding = const EdgeInsetsDirectional.symmetric(horizontal: 22),
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final Widget? leading;
  final bool enabled;
  final double height;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final KomaPalette p = KomaPalette.of(context);
    final bool active = enabled && onPressed != null;

    return GlassButton.custom(
      onTap: active ? onPressed! : () {},
      enabled: active,
      useOwnLayer: true,
      height: height,
      style: GlassButtonStyle.prominent,
      tintColor: p.accent,
      shape: const LiquidRoundedSuperellipse(borderRadius: 25),
      stretch: 0.18,
      label: label,
      child: Padding(
        padding: padding,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (leading != null) ...<Widget>[
              leading!,
              const SizedBox(width: 8),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.15,
                color: p.accentOnPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Monochrome Apple Liquid Glass capsule button for secondary actions.
final class KomaSecondaryButton extends StatelessWidget {
  const KomaSecondaryButton({
    required this.label,
    required this.onPressed,
    this.leading,
    this.destructive = false,
    this.enabled = true,
    this.height = 40,
    this.padding = const EdgeInsetsDirectional.symmetric(horizontal: 16),
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final Widget? leading;
  final bool destructive;
  final bool enabled;
  final double height;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final KomaPalette p = KomaPalette.of(context);
    final bool active = enabled && onPressed != null;
    final Color foreground = destructive ? p.destructive : p.labelPrimary;

    return GlassButton.custom(
      onTap: active ? onPressed! : () {},
      enabled: active,
      useOwnLayer: true,
      height: height,
      shape: const LiquidRoundedSuperellipse(borderRadius: 20),
      stretch: 0.12,
      label: label,
      child: Padding(
        padding: padding,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (leading != null) ...<Widget>[
              leading!,
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.1,
                color: active ? foreground : p.labelTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Native borderless Apple Cupertino text action with opacity press feedback
/// (zero Material ripples).
final class KomaTextAction extends StatelessWidget {
  const KomaTextAction({
    required this.label,
    required this.onPressed,
    this.destructive = false,
    this.muted = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool destructive;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final KomaPalette p = KomaPalette.of(context);
    final Color color = onPressed == null
        ? p.labelTertiary
        : destructive
        ? p.destructive
        : muted
        ? p.labelSecondary
        : p.accent;

    return CupertinoButton(
      onPressed: onPressed,
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 10, vertical: 6),
      minimumSize: const Size(0, 32),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          letterSpacing: -0.1,
          color: color,
        ),
      ),
    );
  }
}
