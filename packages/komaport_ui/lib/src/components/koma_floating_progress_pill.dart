// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:komaport_ui/src/components/koma_primary_button.dart';
import 'package:komaport_ui/src/glass/glass_container.dart';
import 'package:komaport_ui/src/glass/glass_controls.dart';
import 'package:komaport_ui/src/theme/koma_theme.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

/// Non-blocking floating Apple Liquid Glass status capsule using native
/// [GlassContainer] and [GlassProgressIndicator.circular].
final class KomaFloatingProgressPill extends StatelessWidget {
  const KomaFloatingProgressPill({
    required this.message,
    this.progress,
    this.onCancel,
    super.key,
  });

  final String message;

  /// Fractional progress in `[0, 1]`, or `null` for indeterminate activity.
  final double? progress;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final KomaPalette p = KomaPalette.of(context);
    final double? clamped = progress?.clamp(0.0, 1.0);

    return GlassContainer(
      useOwnLayer: true,
      shape: const LiquidRoundedSuperellipse(borderRadius: 24),
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 16, vertical: 10),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            GlassProgressIndicator.circular(
              value: clamped,
              size: 18,
              color: clamped == null ? p.labelPrimary : p.accent,
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                message,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: p.labelPrimary,
                  fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                ),
              ),
            ),
            if (onCancel != null) ...<Widget>[
              const SizedBox(width: 6),
              KomaTextAction(label: 'Cancel', onPressed: onCancel, muted: true),
            ],
          ],
        ),
      ),
    );
  }
}
