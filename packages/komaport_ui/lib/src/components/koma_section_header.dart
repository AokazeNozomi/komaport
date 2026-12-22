// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:komaport_ui/src/theme/koma_theme.dart';

/// Clean Apple HIG grouped section header with optional tabular count and
/// trailing action widget (such as `Edit`/`Done` or `Update all`).
final class KomaSectionHeader extends StatelessWidget {
  const KomaSectionHeader({
    required this.title,
    this.count,
    this.trailing,
    this.padding = const EdgeInsetsDirectional.fromSTEB(16, 18, 12, 8),
    super.key,
  });

  final String title;
  final int? count;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final KomaPalette p = KomaPalette.of(context);
    final String label = count == null ? title : '$title ($count)';

    return Padding(
      padding: padding,
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.1,
                color: p.labelSecondary,
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
