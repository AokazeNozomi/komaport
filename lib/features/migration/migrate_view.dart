// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:komaport/features/migration/backup_library_view.dart';
import 'package:komaport/features/migration/match_review_view.dart';
import 'package:komaport/features/migration/migration_controller.dart';
import 'package:komaport/features/migration/migration_extensions_view.dart';
import 'package:komaport_core/komaport_core.dart';
import 'package:komaport_ui/komaport_ui.dart';

/// Primary Migrate workspace view transitioning smoothly from LockBox-styled
/// empty state to backup setup, extension selection, match review, and export.
final class MigrateView extends ConsumerWidget {
  const MigrateView({
    required this.onManageExtensions,
    super.key,
  });

  final VoidCallback onManageExtensions;

  static const List<BackupFormat> _targetFormats = <BackupFormat>[
    Aidoku(),
    Paperback(),
    Mihon(),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final MigrationState migration = ref.watch(migrationControllerProvider);
    final MigrationController controller = ref.read(migrationControllerProvider.notifier);

    return switch (migration.stage) {
      MigrationStage.empty => KomaEmptyState(
        glyph: KomaGlyph.migrate,
        title: 'Open a Backup',
        subtitle: 'Convert reading progress, library entries, and history across Aidoku, Paperback, and Mihon.',
        primaryLabel: 'Open Backup',
        onPrimary: controller.pickBackupFile,
        secondaryLabel: 'Manage Extensions',
        onSecondary: onManageExtensions,
      ),
      MigrationStage.selectingExtensions => const MigrationExtensionsView(),
      MigrationStage.reviewingMatches => const MatchReviewView(),
      MigrationStage.loaded => _BackupSetupView(
        migration: migration,
        controller: controller,
        targetFormats: _targetFormats,
      ),
      MigrationStage.completed => _MigrationCompleteView(
        migration: migration,
        controller: controller,
      ),
    };
  }
}

final class _BackupSetupView extends StatelessWidget {
  const _BackupSetupView({
    required this.migration,
    required this.controller,
    required this.targetFormats,
  });

  final MigrationState migration;
  final MigrationController controller;
  final List<BackupFormat> targetFormats;

  @override
  Widget build(BuildContext context) {
    final KomaPalette p = KomaPalette.of(context);
    final int targetIndex = targetFormats.indexWhere((BackupFormat f) => f.alias == migration.targetFormat.alias);

    return Align(
      alignment: AlignmentDirectional.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 740),
        child: ListView(
          padding: const EdgeInsetsDirectional.fromSTEB(0, 8, 0, 96),
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text('Migrate', style: Theme.of(context).textTheme.headlineMedium),
                ),
                KomaTextAction(label: 'Change file', onPressed: controller.pickBackupFile, muted: true),
              ],
            ),
            const SizedBox(height: 16),
            const KomaSectionHeader(title: 'Source Backup', padding: EdgeInsetsDirectional.fromSTEB(4, 0, 4, 8)),
            GlassGroupedSection(
              surfaceStyle: GlassSurfaceStyle.solid,
              shape: komaSectionShape,
              color: p.surface,
              children: <Widget>[
                GlassListTile(
                  leading: KomaIcon(KomaGlyph.document, size: 20, color: p.labelPrimary),
                  title: Text(
                    migration.fileName ?? 'Backup',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: p.labelPrimary, fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '${_formatLabel(migration.sourceFormat)} · ${migration.libraryEntries.length} title${migration.libraryEntries.length == 1 ? '' : 's'}',
                    style: TextStyle(
                      color: p.labelSecondary,
                      fontSize: 12,
                      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                    ),
                  ),
                  trailing: KomaTextAction(
                    label: 'Library',
                    onPressed: () => BackupLibrarySheet.show(
                      context,
                      fileName: migration.fileName ?? 'Backup',
                      entries: migration.libraryEntries,
                    ),
                  ),
                ),
              ],
            ),
            const KomaSectionHeader(title: 'Destination Format', padding: EdgeInsetsDirectional.fromSTEB(4, 18, 4, 8)),
            GlassGroupedSection(
              surfaceStyle: GlassSurfaceStyle.solid,
              shape: komaSectionShape,
              color: p.surface,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsetsDirectional.all(14),
                  child: GlassSegmentedControl(
                    useOwnLayer: true,
                    selectedIndex: targetIndex < 0 ? 0 : targetIndex,
                    segments: const <GlassSegment>[
                      GlassSegment(label: 'Aidoku'),
                      GlassSegment(label: 'Paperback'),
                      GlassSegment(label: 'Mihon'),
                    ],
                    onSegmentSelected: (int index) => controller.setTargetFormat(targetFormats[index]),
                  ),
                ),
              ],
            ),
            if (migration.errorMessage != null) ...<Widget>[
              const SizedBox(height: 14),
              GlassGroupedSection(
                surfaceStyle: GlassSurfaceStyle.solid,
                shape: komaSectionShape,
                color: p.surface,
                children: <Widget>[
                  GlassListTile(
                    leading: KomaIcon(KomaGlyph.warning, size: 18, color: p.warning),
                    title: Text(migration.errorMessage!, style: TextStyle(color: p.labelPrimary, fontSize: 13)),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 24),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: KomaPrimaryButton(
                label: 'Continue',
                enabled: !migration.isBusy,
                onPressed: controller.beginMigration,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _formatLabel(BackupFormat? format) => switch (format) {
    Aidoku() => 'Aidoku',
    Paperback() => 'Paperback',
    Mihon() => 'Mihon',
    Tachimanga() => 'Tachimanga',
    Mangayomi() => 'Mangayomi',
    _ => format?.alias ?? 'Unknown',
  };
}

final class _MigrationCompleteView extends StatelessWidget {
  const _MigrationCompleteView({
    required this.migration,
    required this.controller,
  });

  final MigrationState migration;
  final MigrationController controller;

  @override
  Widget build(BuildContext context) {
    final KomaPalette p = KomaPalette.of(context);
    final ConversionReport? report = migration.report;
    final int transferred =
        report?.entries
            .where((ReportEntry e) => e.kind == RecordKind.manga && e.disposition == RecordDisposition.transferred)
            .length ??
        0;
    final int unresolved =
        report?.entries
            .where((ReportEntry e) => e.kind == RecordKind.manga && e.disposition == RecordDisposition.unresolved)
            .length ??
        0;

    return KomaEmptyState(
      glyph: KomaGlyph.download,
      title: 'Backup Ready',
      subtitle: unresolved == 0
          ? '$transferred title${transferred == 1 ? '' : 's'} converted cleanly with full reading state.'
          : '$transferred title${transferred == 1 ? '' : 's'} transferred · $unresolved unresolved.',
      primaryLabel: 'Save Backup',
      onPrimary: () async {
        final bool saved = await controller.saveOutputBackup();
        if (saved && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Backup saved', style: TextStyle(color: p.labelPrimary)),
              backgroundColor: p.surface,
            ),
          );
        }
      },
      secondaryLabel: 'Start Another',
      onSecondary: controller.reset,
    );
  }
}
