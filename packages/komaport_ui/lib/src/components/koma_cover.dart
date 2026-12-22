// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:komaport_ui/src/theme/koma_border.dart';
import 'package:komaport_ui/src/theme/koma_theme.dart';

/// Uniform portrait cover thumbnail (`48×68` by default) used identically for
/// source and destination entries so covers stay optically aligned across rows.
final class KomaCover extends StatelessWidget {
  const KomaCover({
    required this.title,
    this.imageUrl,
    this.width = 48,
    this.height = 68,
    this.radius = 8,
    super.key,
  });

  final String title;
  final String? imageUrl;
  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final KomaPalette p = KomaPalette.of(context);
    final String? url = imageUrl?.trim();
    final bool hasUrl = url != null && url.isNotEmpty;

    return Container(
      width: width,
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: p.surfaceSecondary,
        borderRadius: BorderRadiusDirectional.circular(radius),
        border: komaBorder(p.hairline),
      ),
      child: hasUrl
          ? Image.network(
              url,
              fit: BoxFit.cover,
              width: width,
              height: height,
              errorBuilder: (_, _, _) => _KomaCoverMonogram(title: title),
              loadingBuilder: (BuildContext context, Widget child, ImageChunkEvent? progress) {
                if (progress == null) return child;
                return _KomaCoverMonogram(title: title);
              },
            )
          : _KomaCoverMonogram(title: title),
    );
  }
}

final class _KomaCoverMonogram extends StatelessWidget {
  const _KomaCoverMonogram({required this.title});

  final String title;

  String get _initials {
    final List<String> words = title.trim().split(RegExp(r'\s+')).where((String w) => w.isNotEmpty).toList();
    if (words.isEmpty) return '?';
    if (words.length == 1) return words.first.substring(0, 1).toUpperCase();
    return '${words.first.substring(0, 1)}${words[1].substring(0, 1)}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final KomaPalette p = KomaPalette.of(context);
    return Center(
      child: Text(
        _initials,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.4,
          color: p.labelTertiary,
        ),
      ),
    );
  }
}
