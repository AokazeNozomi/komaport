import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// SF-Symbol-proportioned monochrome vector glyphs painted cleanly across
/// desktop, mobile, and web platforms without bundled icon font drift.
enum KomaGlyph {
  sidebarLeft,
  gear,
  migrate,
  extensions,
  repositories,
  document,
  download,
  checkmark,
  plus,
  trash,
  search,
  chevronRight,
  chevronLeft,
  close,
  refresh,
  warning,
  swap,
  folder,
}

/// Renders a [KomaGlyph] using crisp vector paths matching Apple SF Symbol
/// optical stroke weights.
final class KomaIcon extends StatelessWidget {
  const KomaIcon(
    this.glyph, {
    this.size = 18,
    this.color,
    this.strokeWidth = 1.65,
    super.key,
  });

  final KomaGlyph glyph;
  final double size;
  final Color? color;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final Color effective = color ?? IconTheme.of(context).color ?? const Color(0xFFFFFFFF);
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _KomaGlyphPainter(glyph: glyph, color: effective, strokeWidth: strokeWidth),
      ),
    );
  }
}

final class _KomaGlyphPainter extends CustomPainter {
  const _KomaGlyphPainter({
    required this.glyph,
    required this.color,
    required this.strokeWidth,
  });

  final KomaGlyph glyph;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.shortestSide;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth * (s / 20.0)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (glyph) {
      case KomaGlyph.sidebarLeft:
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(s * 0.12, s * 0.18, s * 0.76, s * 0.64),
          Radius.circular(s * 0.14),
        );
        canvas.drawRRect(rect, paint);
        canvas.drawLine(Offset(s * 0.38, s * 0.19), Offset(s * 0.38, s * 0.81), paint);
        canvas.drawLine(Offset(s * 0.21, s * 0.35), Offset(s * 0.29, s * 0.35), paint);
        canvas.drawLine(Offset(s * 0.21, s * 0.48), Offset(s * 0.29, s * 0.48), paint);
      case KomaGlyph.gear:
        final center = Offset(s * 0.5, s * 0.5);
        canvas.drawCircle(center, s * 0.16, paint);
        canvas.drawCircle(center, s * 0.31, paint);
        for (var i = 0; i < 8; i++) {
          final double a = (i * math.pi) / 4;
          canvas.drawLine(
            Offset(center.dx + math.cos(a) * s * 0.31, center.dy + math.sin(a) * s * 0.31),
            Offset(center.dx + math.cos(a) * s * 0.41, center.dy + math.sin(a) * s * 0.41),
            paint,
          );
        }
      case KomaGlyph.migrate:
        canvas.drawLine(Offset(s * 0.18, s * 0.34), Offset(s * 0.8, s * 0.34), paint);
        final top = Path()
          ..moveTo(s * 0.64, s * 0.18)
          ..lineTo(s * 0.82, s * 0.34)
          ..lineTo(s * 0.64, s * 0.5);
        canvas.drawPath(top, paint);
        canvas.drawLine(Offset(s * 0.82, s * 0.66), Offset(s * 0.2, s * 0.66), paint);
        final bottom = Path()
          ..moveTo(s * 0.36, s * 0.5)
          ..lineTo(s * 0.18, s * 0.66)
          ..lineTo(s * 0.36, s * 0.82);
        canvas.drawPath(bottom, paint);
      case KomaGlyph.extensions:
        final double gap = s * 0.08;
        final double tile = s * 0.34;
        final r = Radius.circular(s * 0.09);
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.12, s * 0.12, tile, tile), r), paint);
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.12 + tile + gap, s * 0.12, tile, tile), r), paint);
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.12, s * 0.12 + tile + gap, tile, tile), r), paint);
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.12 + tile + gap, s * 0.12 + tile + gap, tile, tile), r),
          paint,
        );
      case KomaGlyph.repositories:
        final center = Offset(s * 0.5, s * 0.5);
        final double radius = s * 0.37;
        canvas.drawCircle(center, radius, paint);
        canvas.drawOval(Rect.fromCenter(center: center, width: radius * 0.95, height: radius * 2), paint);
        canvas.drawLine(Offset(s * 0.14, s * 0.5), Offset(s * 0.86, s * 0.5), paint);
      case KomaGlyph.document:
        final path = Path()
          ..moveTo(s * 0.24, s * 0.14)
          ..lineTo(s * 0.58, s * 0.14)
          ..lineTo(s * 0.78, s * 0.34)
          ..lineTo(s * 0.78, s * 0.86)
          ..lineTo(s * 0.24, s * 0.86)
          ..close();
        canvas.drawPath(path, paint);
        canvas.drawLine(Offset(s * 0.58, s * 0.14), Offset(s * 0.58, s * 0.34), paint);
        canvas.drawLine(Offset(s * 0.58, s * 0.34), Offset(s * 0.78, s * 0.34), paint);
      case KomaGlyph.download:
        canvas.drawLine(Offset(s * 0.5, s * 0.16), Offset(s * 0.5, s * 0.64), paint);
        final arrow = Path()
          ..moveTo(s * 0.32, s * 0.48)
          ..lineTo(s * 0.5, s * 0.66)
          ..lineTo(s * 0.68, s * 0.48);
        canvas.drawPath(arrow, paint);
        final tray = Path()
          ..moveTo(s * 0.18, s * 0.7)
          ..lineTo(s * 0.18, s * 0.82)
          ..lineTo(s * 0.82, s * 0.82)
          ..lineTo(s * 0.82, s * 0.7);
        canvas.drawPath(tray, paint);
      case KomaGlyph.checkmark:
        final path = Path()
          ..moveTo(s * 0.2, s * 0.52)
          ..lineTo(s * 0.42, s * 0.74)
          ..lineTo(s * 0.82, s * 0.28);
        canvas.drawPath(path, paint..strokeWidth = (strokeWidth + 0.35) * (s / 20.0));
      case KomaGlyph.plus:
        canvas.drawLine(Offset(s * 0.5, s * 0.2), Offset(s * 0.5, s * 0.8), paint);
        canvas.drawLine(Offset(s * 0.2, s * 0.5), Offset(s * 0.8, s * 0.5), paint);
      case KomaGlyph.trash:
        canvas.drawLine(Offset(s * 0.18, s * 0.28), Offset(s * 0.82, s * 0.28), paint);
        canvas.drawLine(Offset(s * 0.38, s * 0.18), Offset(s * 0.62, s * 0.18), paint);
        final body = Path()
          ..moveTo(s * 0.26, s * 0.28)
          ..lineTo(s * 0.31, s * 0.82)
          ..lineTo(s * 0.69, s * 0.82)
          ..lineTo(s * 0.74, s * 0.28);
        canvas.drawPath(body, paint);
        canvas.drawLine(Offset(s * 0.42, s * 0.42), Offset(s * 0.42, s * 0.7), paint);
        canvas.drawLine(Offset(s * 0.58, s * 0.42), Offset(s * 0.58, s * 0.7), paint);
      case KomaGlyph.search:
        canvas.drawCircle(Offset(s * 0.44, s * 0.44), s * 0.27, paint);
        canvas.drawLine(Offset(s * 0.64, s * 0.64), Offset(s * 0.84, s * 0.84), paint);
      case KomaGlyph.chevronRight:
        final path = Path()
          ..moveTo(s * 0.36, s * 0.22)
          ..lineTo(s * 0.66, s * 0.5)
          ..lineTo(s * 0.36, s * 0.78);
        canvas.drawPath(path, paint);
      case KomaGlyph.chevronLeft:
        final path = Path()
          ..moveTo(s * 0.64, s * 0.22)
          ..lineTo(s * 0.34, s * 0.5)
          ..lineTo(s * 0.64, s * 0.78);
        canvas.drawPath(path, paint);
      case KomaGlyph.close:
        canvas.drawLine(Offset(s * 0.24, s * 0.24), Offset(s * 0.76, s * 0.76), paint);
        canvas.drawLine(Offset(s * 0.76, s * 0.24), Offset(s * 0.24, s * 0.76), paint);
      case KomaGlyph.refresh:
        final rect = Rect.fromCircle(center: Offset(s * 0.5, s * 0.5), radius: s * 0.32);
        canvas.drawArc(rect, -math.pi * 0.75, math.pi * 1.55, false, paint);
        final arrow = Path()
          ..moveTo(s * 0.66, s * 0.16)
          ..lineTo(s * 0.78, s * 0.28)
          ..lineTo(s * 0.64, s * 0.36);
        canvas.drawPath(arrow, paint);
      case KomaGlyph.warning:
        final tri = Path()
          ..moveTo(s * 0.5, s * 0.16)
          ..lineTo(s * 0.85, s * 0.8)
          ..lineTo(s * 0.15, s * 0.8)
          ..close();
        canvas.drawPath(tri, paint);
        canvas.drawLine(Offset(s * 0.5, s * 0.4), Offset(s * 0.5, s * 0.58), paint);
        canvas.drawCircle(Offset(s * 0.5, s * 0.7), s * 0.025, paint..style = PaintingStyle.fill);
      case KomaGlyph.swap:
        canvas.drawLine(Offset(s * 0.2, s * 0.36), Offset(s * 0.8, s * 0.36), paint);
        canvas.drawLine(Offset(s * 0.64, s * 0.22), Offset(s * 0.8, s * 0.36), paint);
        canvas.drawLine(Offset(s * 0.8, s * 0.64), Offset(s * 0.2, s * 0.64), paint);
        canvas.drawLine(Offset(s * 0.36, s * 0.78), Offset(s * 0.2, s * 0.64), paint);
      case KomaGlyph.folder:
        final path = Path()
          ..moveTo(s * 0.14, s * 0.26)
          ..lineTo(s * 0.4, s * 0.26)
          ..lineTo(s * 0.48, s * 0.35)
          ..lineTo(s * 0.86, s * 0.35)
          ..lineTo(s * 0.86, s * 0.78)
          ..lineTo(s * 0.14, s * 0.78)
          ..close();
        canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_KomaGlyphPainter oldDelegate) =>
      glyph != oldDelegate.glyph || color != oldDelegate.color || strokeWidth != oldDelegate.strokeWidth;
}
