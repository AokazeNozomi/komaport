// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:komaport/features/extensions/extension_library_store.dart';
import 'package:komaport/features/extensions/extensions_controller.dart';
import 'package:komaport/features/migration/migration_controller.dart';
import 'package:komaport_core/komaport_core.dart';
import 'package:komaport_ui/komaport_ui.dart';

/// Per-migration extension selection using native Apple Liquid Glass widgets:
/// - [GlassIconButton] back button
/// - `Missing from backup` section with 1-tap `Install` / `Install all`
/// - `Installed (N)` section with pure native trailing [KomaCheckmark]s and
///   `semanticsChecked` accessibility state (no boxes, no `Select`/`Selected` pills)
final class MigrationExtensionsView extends ConsumerWidget {
  const MigrationExtensionsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final KomaPalette p = KomaPalette.of(context);
    final MigrationState migration = ref.watch(migrationControllerProvider);
    final MigrationController migrationController = ref.read(migrationControllerProvider.notifier);
    final ExtensionLibraryState library = ref.watch(extensionsControllerProvider);
    final ExtensionsController extensionsController = ref.read(extensionsControllerProvider.notifier);

    final SourceEcosystem eco = migration.targetEcosystem;
    final Map<String, InstalledExtension> installed = library.installedFor(eco);
    final Set<String> selectedIds = library.selectedIdsFor(eco);
    final Set<String> backupSourceIds = migration.backupSourceIds;

    final catalogById = <String, UnisourceCatalogEntry>{
      for (final UnisourceCatalogEntry e in migration.availableCatalog) e.id: e,
    };

    final List<UnisourceCatalogEntry> missingFromBackup = migration.availableCatalog
        .where((UnisourceCatalogEntry e) => !installed.containsKey(e.id))
        .where((UnisourceCatalogEntry e) => backupSourceIds.any((String sid) => entryHostsSource(e, sid)))
        .toList();

    final installedEntries = <UnisourceCatalogEntry>[
      for (final InstalledExtension rec in installed.values)
        if (catalogById.containsKey(rec.id)) catalogById[rec.id]!,
    ]..sort((UnisourceCatalogEntry a, UnisourceCatalogEntry b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    final List<UnisourceCatalogEntry> selectedEntries = installedEntries
        .where((UnisourceCatalogEntry e) => selectedIds.contains(e.id))
        .toList();

    return Align(
      alignment: AlignmentDirectional.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780),
        child: ListView(
          padding: const EdgeInsetsDirectional.fromSTEB(0, 8, 0, 112),
          children: <Widget>[
            Row(
              children: <Widget>[
                GlassIconButton(
                  useOwnLayer: true,
                  size: 40,
                  iconSize: 17,
                  semanticLabel: 'Back',
                  icon: KomaIcon(KomaGlyph.chevronLeft, size: 17, color: p.labelPrimary),
                  onPressed: migrationController.cancelActiveStage,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('Choose Extensions', style: Theme.of(context).textTheme.headlineMedium),
                ),
                KomaPrimaryButton(
                  label: 'Continue',
                  enabled: selectedEntries.isNotEmpty && library.busyMessage == null,
                  height: 40,
                  padding: const EdgeInsetsDirectional.symmetric(horizontal: 18),
                  onPressed: selectedEntries.isEmpty
                      ? null
                      : () => migrationController.confirmSelectedExtensions(selectedEntries),
                ),
              ],
            ),
            if (missingFromBackup.isNotEmpty) ...<Widget>[
              KomaSectionHeader(
                title: 'Missing from backup',
                count: missingFromBackup.length,
                trailing: KomaTextAction(
                  label: 'Install all',
                  onPressed: library.busyMessage == null
                      ? () async {
                          for (final e in missingFromBackup) {
                            await extensionsController.installOrUpdate(eco, e);
                          }
                        }
                      : null,
                ),
              ),
              GlassGroupedSection(
                surfaceStyle: GlassSurfaceStyle.solid,
                shape: komaSectionShape,
                color: p.surface,
                children: <Widget>[
                  for (final UnisourceCatalogEntry entry in missingFromBackup)
                    GlassListTile(
                      title: Text(
                        entry.name,
                        style: TextStyle(color: p.labelPrimary, fontWeight: FontWeight.w500),
                      ),
                      subtitle: Text(
                        entry.languages.isEmpty ? entry.version : '${entry.version} · ${entry.languages.join(', ')}',
                        style: TextStyle(color: p.labelSecondary, fontSize: 12),
                      ),
                      trailing: KomaTextAction(
                        label: 'Install',
                        onPressed: library.busyMessage == null
                            ? () => extensionsController.installOrUpdate(eco, entry)
                            : null,
                      ),
                    ),
                ],
              ),
            ],
            KomaSectionHeader(title: 'Installed', count: installedEntries.length),
            if (installedEntries.isEmpty)
              GlassGroupedSection(
                surfaceStyle: GlassSurfaceStyle.solid,
                shape: komaSectionShape,
                color: p.surface,
                children: <Widget>[
                  GlassListTile(
                    title: Text(
                      'No installed extensions for this target yet',
                      style: TextStyle(color: p.labelSecondary),
                    ),
                    subtitle: Text(
                      'Install extensions below or in the Extensions tab to include them in this migration.',
                      style: TextStyle(color: p.labelTertiary, fontSize: 12),
                    ),
                  ),
                ],
              )
            else
              GlassGroupedSection(
                surfaceStyle: GlassSurfaceStyle.solid,
                shape: komaSectionShape,
                color: p.surface,
                children: <Widget>[
                  for (final UnisourceCatalogEntry entry in installedEntries)
                    GlassListTile(
                      semanticsChecked: selectedIds.contains(entry.id),
                      onTap: () => extensionsController.toggleSelectedForMigration(eco, entry.id),
                      title: Text(
                        entry.name,
                        style: TextStyle(color: p.labelPrimary, fontWeight: FontWeight.w500),
                      ),
                      subtitle: Text(
                        entry.languages.isEmpty ? entry.version : '${entry.version} · ${entry.languages.join(', ')}',
                        style: TextStyle(color: p.labelSecondary, fontSize: 12),
                      ),
                      trailing: KomaCheckmark(selected: selectedIds.contains(entry.id)),
                    ),
                ],
              ),
            if (installedEntries.isEmpty && migration.availableCatalog.isNotEmpty) ...<Widget>[
              KomaSectionHeader(title: 'Available to Install', count: migration.availableCatalog.length),
              GlassGroupedSection(
                surfaceStyle: GlassSurfaceStyle.solid,
                shape: komaSectionShape,
                color: p.surface,
                children: <Widget>[
                  for (final UnisourceCatalogEntry entry in migration.availableCatalog.take(30))
                    GlassListTile(
                      title: Text(
                        entry.name,
                        style: TextStyle(color: p.labelPrimary, fontWeight: FontWeight.w500),
                      ),
                      subtitle: Text(
                        entry.languages.isEmpty ? entry.version : '${entry.version} · ${entry.languages.join(', ')}',
                        style: TextStyle(color: p.labelSecondary, fontSize: 12),
                      ),
                      trailing: KomaTextAction(
                        label: 'Install',
                        onPressed: library.busyMessage == null
                            ? () => extensionsController.installOrUpdate(eco, entry)
                            : null,
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
