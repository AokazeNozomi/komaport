// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:komaport_ui/src/icons/koma_icon.dart';
import 'package:komaport_ui/src/theme/koma_theme.dart';

/// Native Apple-style trailing selection checkmark with no surrounding box or
/// pill chrome.
final class KomaCheckmark extends StatelessWidget {
  const KomaCheckmark({
    required this.selected,
    this.size = 18,
    super.key,
  });

  final bool selected;
  final double size;

  @override
  Widget build(BuildContext context) {
    final KomaPalette p = KomaPalette.of(context);
    return SizedBox.square(
      dimension: size + 6,
      child: Center(
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          opacity: selected ? 1.0 : 0.0,
          child: AnimatedScale(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutBack,
            scale: selected ? 1.0 : 0.72,
            child: KomaIcon(
              KomaGlyph.checkmark,
              size: size,
              color: p.accent,
              strokeWidth: 2.0,
            ),
          ),
        ),
      ),
    );
  }
}
