// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:komaport_core/komaport_core.dart';
import 'package:komaport_ui/komaport_ui.dart';

/// Apple Liquid Glass modal sheet presented via [GlassModalSheet.show] for
/// browsing titles decoded from the opened backup.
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
    return GlassModalSheet.show<void>(
      context: context,
      halfSize: 0.7,
      expandedColor: p.backdropMid,
      expandedDarkColor: p.backdropMid,
      builder: (BuildContext context) => BackupLibrarySheet(fileName: fileName, entries: entries),
    );
  }

  @override
  Widget build(BuildContext context) {
    final KomaPalette p = KomaPalette.of(context);
    return Material(
      type: MaterialType.transparency,
      child: Align(
        alignment: AlignmentDirectional.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 14, 16, 10),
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
                    GlassIconButton(
                      surfaceStyle: GlassSurfaceStyle.solid,
                      color: p.sidebarSelection,
                      size: 36,
                      iconSize: 16,
                      semanticLabel: 'Close',
                      icon: KomaIcon(KomaGlyph.close, size: 16, color: p.labelPrimary),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsetsDirectional.fromSTEB(18, 4, 18, 22),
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
