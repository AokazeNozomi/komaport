// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:komaport_ui/src/components/koma_primary_button.dart';
import 'package:komaport_ui/src/glass/glass_container.dart';
import 'package:komaport_ui/src/icons/koma_icon.dart';
import 'package:komaport_ui/src/theme/koma_theme.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

/// Centered smoked-crystal empty/welcome state: `88pt` Apple Liquid Glass
/// circular emblem inheriting `GlassTheme`, bold `22pt` title, concise
/// secondary copy, sapphire prominent [KomaPrimaryButton], and optional
/// borderless [KomaTextAction].
final class KomaEmptyState extends StatelessWidget {
  const KomaEmptyState({
    required this.glyph,
    required this.title,
    required this.subtitle,
    this.primaryLabel,
    this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
    super.key,
  });

  final KomaGlyph glyph;
  final String title;
  final String subtitle;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    final KomaPalette p = KomaPalette.of(context);
    final TextTheme text = Theme.of(context).textTheme;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 28, vertical: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              GlassContainer(
                useOwnLayer: true,
                width: 88,
                height: 88,
                shape: const LiquidOval(),
                child: Center(
                  child: KomaIcon(
                    glyph,
                    size: 34,
                    color: p.labelPrimary,
                    strokeWidth: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                title,
                textAlign: TextAlign.center,
                style: text.titleLarge,
              ),
              const SizedBox(height: 10),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(color: p.labelSecondary, height: 1.45),
              ),
              if (primaryLabel != null && onPrimary != null) ...<Widget>[
                const SizedBox(height: 28),
                KomaPrimaryButton(
                  label: primaryLabel!,
                  onPressed: onPrimary,
                ),
              ],
              if (secondaryLabel != null && onSecondary != null) ...<Widget>[
                const SizedBox(height: 12),
                KomaTextAction(
                  label: secondaryLabel!,
                  onPressed: onSecondary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
