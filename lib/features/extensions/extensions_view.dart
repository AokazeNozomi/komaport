// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:komaport/features/extensions/extension_library_store.dart';
import 'package:komaport/features/extensions/extensions_controller.dart';
import 'package:komaport/features/settings/settings_controller.dart';
import 'package:komaport_core/komaport_core.dart';
import 'package:komaport_ui/komaport_ui.dart';

/// App-wide Extensions library:
/// - Ecosystem selector (`Aidoku`, `Paperback`, `Tachiyomi`)
/// - `Updates` section with `Update all` when remote catalog has newer versions
/// - `Installed (N)` section with `Edit` / `Done` uninstall mode (no 3-dot row menus)
/// - Searchable `Available` catalog with 1-tap `Install`
final class ExtensionsView extends HookConsumerWidget {
  const ExtensionsView({
    required this.onManageRepositories,
    super.key,
  });

  final VoidCallback onManageRepositories;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final KomaPalette p = KomaPalette.of(context);
    final ExtensionLibraryState library = ref.watch(extensionsControllerProvider);
    final ExtensionsController controller = ref.read(extensionsControllerProvider.notifier);
    final AppSettings settings = ref.watch(settingsControllerProvider);

    final ValueNotifier<SourceEcosystem> activeEcosystem = useState<SourceEcosystem>(SourceEcosystem.aidoku);
    final ValueNotifier<bool> editMode = useState<bool>(false);
    final ValueNotifier<String> query = useState<String>('');
    final TextEditingController searchController = useTextEditingController();

    final SourceEcosystem eco = activeEcosystem.value;
    final List<String> repos = library.repositoriesFor(eco);
    final Map<String, InstalledExtension> installedMap = library.installedFor(eco);
    final List<InstalledExtension> installedList = installedMap.values.toList()
      ..sort((InstalledExtension a, InstalledExtension b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final List<({InstalledExtension installed, UnisourceCatalogEntry remote})> updates = library.updatesFor(eco);

    final ratingPolicy = SourceRatingPolicy(adultContentConfirmed: settings.adultContentConfirmed);
    final List<UnisourceCatalogEntry> visibleCatalog = ratingPolicy.apply(library.catalogFor(eco)).visible;
    final String lowerQuery = query.value.trim().toLowerCase();
    final List<UnisourceCatalogEntry> available = visibleCatalog
        .where((UnisourceCatalogEntry e) => !installedMap.containsKey(e.id))
        .where(
          (UnisourceCatalogEntry e) =>
              lowerQuery.isEmpty ||
              e.name.toLowerCase().contains(lowerQuery) ||
              e.id.toLowerCase().contains(lowerQuery) ||
              e.languages.any((String l) => l.toLowerCase().contains(lowerQuery)),
        )
        .toList();

    return Align(
      alignment: AlignmentDirectional.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780),
        child: ListView(
          padding: const EdgeInsetsDirectional.fromSTEB(0, 8, 0, 96),
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text('Extensions', style: Theme.of(context).textTheme.headlineMedium),
                ),
                if (repos.isNotEmpty)
                  KomaSecondaryButton(
                    label: 'Refresh',
                    leading: KomaIcon(KomaGlyph.refresh, size: 15, color: p.labelPrimary),
                    onPressed: library.busyMessage == null ? () => controller.refreshCatalog(eco) : null,
                  ),
              ],
            ),
            const SizedBox(height: 16),
            GlassSegmentedControl(
              useOwnLayer: true,
              selectedIndex: eco.index,
              segments: const <GlassSegment>[
                GlassSegment(label: 'Aidoku'),
                GlassSegment(label: 'Paperback'),
                GlassSegment(label: 'Tachiyomi'),
              ],
              onSegmentSelected: (int index) {
                activeEcosystem.value = SourceEcosystem.values[index];
                editMode.value = false;
              },
            ),
            if (library.errorMessage != null) ...<Widget>[
              const SizedBox(height: 14),
              GlassGroupedSection(
                surfaceStyle: GlassSurfaceStyle.solid,
                shape: komaSectionShape,
                color: p.surface,
                children: <Widget>[
                  GlassListTile(
                    leading: KomaIcon(KomaGlyph.warning, size: 18, color: p.warning),
                    title: Text(library.errorMessage!, style: TextStyle(color: p.labelPrimary, fontSize: 13)),
                  ),
                ],
              ),
            ],
            if (updates.isNotEmpty) ...<Widget>[
              KomaSectionHeader(
                title: 'Updates',
                count: updates.length,
                trailing: KomaTextAction(
                  label: 'Update all',
                  onPressed: library.busyMessage == null ? () => controller.updateAll(eco) : null,
                ),
              ),
              GlassGroupedSection(
                surfaceStyle: GlassSurfaceStyle.solid,
                shape: komaSectionShape,
                color: p.surface,
                children: <Widget>[
                  for (final item in updates)
                    GlassListTile(
                      leading: _ExtensionAvatar(name: item.remote.name, iconUrl: item.remote.iconUrl),
                      title: Text(
                        item.remote.name,
                        style: TextStyle(color: p.labelPrimary, fontWeight: FontWeight.w500),
                      ),
                      subtitle: Text(
                        '${item.installed.version} → ${item.remote.version}',
                        style: TextStyle(
                          color: p.labelSecondary,
                          fontSize: 12,
                          fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                        ),
                      ),
                      trailing: KomaTextAction(
                        label: 'Update',
                        onPressed: library.busyMessage == null
                            ? () => controller.installOrUpdate(eco, item.remote)
                            : null,
                      ),
                    ),
                ],
              ),
            ],
            KomaSectionHeader(
              title: 'Installed',
              count: installedList.length,
              trailing: installedList.isEmpty
                  ? null
                  : KomaTextAction(
                      label: editMode.value ? 'Done' : 'Edit',
                      onPressed: () => editMode.value = !editMode.value,
                    ),
            ),
            if (installedList.isEmpty)
              GlassGroupedSection(
                surfaceStyle: GlassSurfaceStyle.solid,
                shape: komaSectionShape,
                color: p.surface,
                children: <Widget>[
                  GlassListTile(
                    title: Text('No extensions installed yet', style: TextStyle(color: p.labelSecondary)),
                    subtitle: Text(
                      repos.isEmpty
                          ? 'Add a repository first to browse and download extensions.'
                          : 'Install extensions from the catalog below.',
                      style: TextStyle(color: p.labelTertiary, fontSize: 12),
                    ),
                    trailing: repos.isEmpty ? KomaTextAction(label: 'Add Repo', onPressed: onManageRepositories) : null,
                  ),
                ],
              )
            else
              GlassGroupedSection(
                surfaceStyle: GlassSurfaceStyle.solid,
                shape: komaSectionShape,
                color: p.surface,
                children: <Widget>[
                  for (final InstalledExtension ext in installedList)
                    GlassListTile(
                      leading: editMode.value
                          ? IconButton(
                              tooltip: 'Uninstall ${ext.name}',
                              onPressed: () => controller.uninstall(eco, ext.id),
                              icon: Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(color: p.destructive, shape: BoxShape.circle),
                                child: Center(
                                  child: Container(width: 10, height: 2, color: p.accentOnPrimary),
                                ),
                              ),
                            )
                          : _ExtensionAvatar(name: ext.name, iconUrl: ext.iconUrl),
                      title: Text(
                        ext.name,
                        style: TextStyle(color: p.labelPrimary, fontWeight: FontWeight.w500),
                      ),
                      subtitle: Text(
                        _formatMeta(ext.version, ext.languages, ext.sizeBytes),
                        style: TextStyle(
                          color: p.labelSecondary,
                          fontSize: 12,
                          fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                        ),
                      ),
                      trailing: editMode.value
                          ? KomaTextAction(
                              label: 'Remove',
                              destructive: true,
                              onPressed: () => controller.uninstall(eco, ext.id),
                            )
                          : null,
                    ),
                ],
              ),
            if (repos.isEmpty) ...<Widget>[
              const SizedBox(height: 24),
              KomaEmptyState(
                glyph: KomaGlyph.repositories,
                title: 'No Repositories Configured',
                subtitle: 'Add a third-party extension repository to download and keep extensions up to date.',
                primaryLabel: 'Open Repositories',
                onPrimary: onManageRepositories,
              ),
            ] else ...<Widget>[
              KomaSectionHeader(title: 'Available', count: available.length),
              Padding(
                padding: const EdgeInsetsDirectional.only(bottom: 10),
                child: GlassTextField(
                  useOwnLayer: true,
                  controller: searchController,
                  placeholder: 'Filter extensions by name or language',
                  prefixIcon: KomaIcon(KomaGlyph.search, size: 16, color: p.labelTertiary),
                  onChanged: (String value) => query.value = value,
                ),
              ),
              if (available.isEmpty)
                GlassGroupedSection(
                  surfaceStyle: GlassSurfaceStyle.solid,
                  shape: komaSectionShape,
                  color: p.surface,
                  children: <Widget>[
                    GlassListTile(
                      title: Text(
                        library.catalogFor(eco).isEmpty
                            ? 'Tap Refresh to fetch extensions from your repositories.'
                            : 'No matching extensions found.',
                        style: TextStyle(color: p.labelSecondary),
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
                    for (final UnisourceCatalogEntry entry in available.take(80))
                      GlassListTile(
                        leading: _ExtensionAvatar(name: entry.name, iconUrl: entry.iconUrl),
                        title: Text(
                          entry.name,
                          style: TextStyle(color: p.labelPrimary, fontWeight: FontWeight.w500),
                        ),
                        subtitle: Text(
                          _formatMeta(entry.version, entry.languages, null),
                          style: TextStyle(color: p.labelSecondary, fontSize: 12),
                        ),
                        trailing: KomaTextAction(
                          label: 'Install',
                          onPressed: library.busyMessage == null ? () => controller.installOrUpdate(eco, entry) : null,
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

  static String _formatMeta(String version, List<String> languages, int? sizeBytes) {
    final parts = <String>[
      if (version.isNotEmpty) version,
      if (languages.isNotEmpty) languages.take(3).join(', '),
      if (sizeBytes != null) '${(sizeBytes / 1024).round()} KB',
    ];
    return parts.join(' · ');
  }
}

final class _ExtensionAvatar extends StatelessWidget {
  const _ExtensionAvatar({required this.name, this.iconUrl});

  final String name;
  final String? iconUrl;

  @override
  Widget build(BuildContext context) {
    final KomaPalette p = KomaPalette.of(context);
    final String? url = iconUrl?.trim();
    final String letter = name.trim().isEmpty ? '?' : name.trim().substring(0, 1).toUpperCase();

    return Container(
      width: 36,
      height: 36,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: p.surfaceSecondary,
        borderRadius: BorderRadiusDirectional.circular(9),
        border: komaBorder(p.hairline),
      ),
      child: url != null && url.isNotEmpty
          ? Image.network(
              url,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Center(
                child: Text(
                  letter,
                  style: TextStyle(color: p.labelSecondary, fontWeight: FontWeight.w600),
                ),
              ),
            )
          : Center(
              child: Text(
                letter,
                style: TextStyle(color: p.labelSecondary, fontWeight: FontWeight.w600),
              ),
            ),
    );
  }
}
