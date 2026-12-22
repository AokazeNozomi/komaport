// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:komaport_core/komaport_core.dart';
import 'package:komaport_ui/komaport_ui.dart';

/// Clean modal inspector for browsing titles decoded from the opened backup.
final class BackupLibrarySheet extends StatelessWidget {
  const BackupLibrarySheet({
    required this.fileName,
    required this.entries,
    super.key,
  });

  final String fileName;
  final List<SourceMangaData> entries;

  static Future<void> show(
    BuildContext context, {
    required String fileName,
    required List<SourceMangaData> entries,
  }) {
    final KomaPalette p = KomaPalette.of(context);
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: p.isDark ? 0.56 : 0.28),
      builder: (BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 640),
          child: Padding(
            padding: const EdgeInsetsDirectional.all(20),
            child: BackupLibrarySheet(fileName: fileName, entries: entries),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final KomaPalette p = KomaPalette.of(context);
    return Material(
      color: Colors.transparent,
      child: ClipRRect(
        borderRadius: BorderRadiusDirectional.circular(28),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: p.backdropMid,
            borderRadius: BorderRadiusDirectional.circular(28),
            border: komaBorder(p.hairline, width: 1),
          ),
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(22, 18, 12, 10),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('Backup Library', style: Theme.of(context).textTheme.titleLarge),
                          Text(
                            '$fileName · ${entries.length} title${entries.length == 1 ? '' : 's'}',
                            style: TextStyle(
                              fontSize: 12,
                              color: p.labelSecondary,
                              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: KomaIcon(KomaGlyph.close, size: 17, color: p.labelSecondary),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsetsDirectional.fromSTEB(18, 4, 18, 20),
                  children: <Widget>[
                    GlassGroupedSection(
                      surfaceStyle: GlassSurfaceStyle.solid,
                      shape: komaSectionShape,
                      color: p.surface,
                      children: <Widget>[
                        for (final SourceMangaData item in entries)
                          GlassListTile(
                            leading: KomaCover(
                              title: item.details.title,
                              imageUrl: item.details.coverImageUrl,
                            ),
                            title: Text(
                              item.details.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: p.labelPrimary, fontWeight: FontWeight.w500),
                            ),
                            subtitle: Text(
                              '${item.chapters.length} chapter${item.chapters.length == 1 ? '' : 's'}',
                              style: TextStyle(
                                color: p.labelSecondary,
                                fontSize: 12,
                                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
