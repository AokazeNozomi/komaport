import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:komaport/features/extensions/extension_library_store.dart';
import 'package:komaport/features/migration/migration_service.dart';
import 'package:komaport/features/settings/settings_controller.dart';
import 'package:komaport_core/komaport_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:source_runtime/source_contracts.dart';

final NotifierProvider<ExtensionsController, ExtensionLibraryState> extensionsControllerProvider =
    NotifierProvider<ExtensionsController, ExtensionLibraryState>(ExtensionsController.new);

/// Manages app-wide persisted repositories, catalog refreshes, downloaded
/// extensions, version updates, uninstalls with disk cleanup, and per-migration
/// selection checkmarks.
final class ExtensionsController extends Notifier<ExtensionLibraryState> {
  @override
  ExtensionLibraryState build() {
    final SharedPreferences prefs = ref.watch(sharedPreferencesProvider);
    return ExtensionLibraryState.fromPrefs(prefs);
  }

  Future<void> addRepository(SourceEcosystem ecosystem, String rawUrl) async {
    final String url = rawUrl.trim();
    if (url.isEmpty) return;
    final Uri? parsed = Uri.tryParse(url);
    if (parsed == null || (parsed.scheme != 'https' && parsed.scheme != 'http')) {
      state = state.copyWith(errorMessage: 'Enter a valid http:// or https:// repository URL.');
      return;
    }
    final List<String> current = state.repositoriesFor(ecosystem);
    if (current.contains(url)) return;
    final updatedRepos = <SourceEcosystem, List<String>>{
      ...state.repositories,
      ecosystem: <String>[...current, url],
    };
    state = state.copyWith(repositories: updatedRepos, clearError: true);
    await _persist();
    await refreshCatalog(ecosystem);
  }

  Future<void> removeRepository(SourceEcosystem ecosystem, String url) async {
    final List<String> next = state.repositoriesFor(ecosystem).where((String u) => u != url).toList();
    final updatedRepos = <SourceEcosystem, List<String>>{
      ...state.repositories,
      ecosystem: next,
    };
    state = state.copyWith(repositories: updatedRepos, clearError: true);
    await _persist();
  }

  Future<void> refreshCatalog(SourceEcosystem ecosystem) async {
    final List<String> urls = state.repositoriesFor(ecosystem);
    if (urls.isEmpty) {
      final cleared = <SourceEcosystem, List<UnisourceCatalogEntry>>{
        ...state.catalogs,
        ecosystem: const <UnisourceCatalogEntry>[],
      };
      state = state.copyWith(catalogs: cleared, clearError: true);
      return;
    }

    final MigrationService service = ref.read(migrationServiceProvider);
    final BackupFormat format = _formatFor(ecosystem);
    final SourceOutcome<UnisourceLoader> loaderOutcome = service.runtimes.loaderFor(format);
    switch (loaderOutcome) {
      case SourceFailed<UnisourceLoader>(:final SourceFailure failure):
        state = state.copyWith(errorMessage: failure.message);
      case SourceSuccess<UnisourceLoader>(value: final UnisourceLoader loader):
        state = state.copyWith(busyMessage: 'Refreshing ${_labelOf(ecosystem)} catalog…', clearError: true);
        final warnings = <String>[];
        try {
          final List<UnisourceCatalogEntry> fetched = await loader.fetchCatalogs(
            urls,
            onWarning: warnings.add,
          );
          final updatedCatalogs = <SourceEcosystem, List<UnisourceCatalogEntry>>{
            ...state.catalogs,
            ecosystem: fetched,
          };
          state = state.copyWith(
            catalogs: updatedCatalogs,
            clearBusy: true,
            errorMessage: warnings.isEmpty ? null : warnings.first,
            clearError: warnings.isEmpty,
          );
        } on Object catch (e) {
          state = state.copyWith(clearBusy: true, errorMessage: 'Failed to refresh catalog: $e');
        }
    }
  }

  Future<void> installOrUpdate(SourceEcosystem ecosystem, UnisourceCatalogEntry entry) async {
    final MigrationService service = ref.read(migrationServiceProvider);
    final ExtensionArtifactStore artifacts = ref.read(extensionArtifactStoreProvider);
    final SourceOutcome<UnisourceLoader> loaderOutcome = service.runtimes.loaderFor(_formatFor(ecosystem));
    switch (loaderOutcome) {
      case SourceFailed<UnisourceLoader>(:final SourceFailure failure):
        state = state.copyWith(errorMessage: failure.message);
      case SourceSuccess<UnisourceLoader>(value: final UnisourceLoader loader):
        state = state.copyWith(busyMessage: 'Downloading ${entry.name}…', clearError: true);
        try {
          final SourceOutcome<Uint8List> downloaded = await loader.downloadArtifact(entry);
          switch (downloaded) {
            case SourceFailed<Uint8List>(:final SourceFailure failure):
              state = state.copyWith(clearBusy: true, errorMessage: 'Download failed: ${failure.message}');
            case SourceSuccess<Uint8List>(value: final Uint8List bytes):
              final InstalledExtension? previous = state.installedFor(ecosystem)[entry.id];
              if (previous != null && previous.cacheKey != entry.cacheKey) {
                artifacts.remove(ecosystem, previous.cacheKey);
              }
              artifacts.cacheFor(ecosystem)?.put(entry.cacheKey, bytes);
              final record = InstalledExtension.fromCatalog(
                entry,
                ecosystem: ecosystem,
                sizeBytes: bytes.length,
              );
              final nextEco = <String, InstalledExtension>{
                ...state.installedFor(ecosystem),
                entry.id: record,
              };
              final nextSelected = <String>{
                ...state.selectedIdsFor(ecosystem),
                entry.id,
              };
              state = state.copyWith(
                installed: <SourceEcosystem, Map<String, InstalledExtension>>{
                  ...state.installed,
                  ecosystem: nextEco,
                },
                selectedForMigration: <SourceEcosystem, Set<String>>{
                  ...state.selectedForMigration,
                  ecosystem: nextSelected,
                },
                clearBusy: true,
              );
              await _persist();
          }
        } on Object catch (e) {
          state = state.copyWith(clearBusy: true, errorMessage: 'Install failed: $e');
        }
    }
  }

  Future<void> updateAll(SourceEcosystem ecosystem) async {
    final List<({InstalledExtension installed, UnisourceCatalogEntry remote})> pending = state.updatesFor(ecosystem);
    for (final item in pending) {
      await installOrUpdate(ecosystem, item.remote);
    }
  }

  Future<void> uninstall(SourceEcosystem ecosystem, String extensionId) async {
    final Map<String, InstalledExtension> current = state.installedFor(ecosystem);
    final InstalledExtension? existing = current[extensionId];
    if (existing == null) return;
    ref.read(extensionArtifactStoreProvider).remove(ecosystem, existing.cacheKey);
    final nextEco = Map<String, InstalledExtension>.of(current)..remove(extensionId);
    final nextSelected = Set<String>.of(state.selectedIdsFor(ecosystem))..remove(extensionId);
    state = state.copyWith(
      installed: <SourceEcosystem, Map<String, InstalledExtension>>{
        ...state.installed,
        ecosystem: nextEco,
      },
      selectedForMigration: <SourceEcosystem, Set<String>>{
        ...state.selectedForMigration,
        ecosystem: nextSelected,
      },
    );
    await _persist();
  }

  Future<void> toggleSelectedForMigration(SourceEcosystem ecosystem, String extensionId) async {
    final next = Set<String>.of(state.selectedIdsFor(ecosystem));
    if (!next.add(extensionId)) next.remove(extensionId);
    state = state.copyWith(
      selectedForMigration: <SourceEcosystem, Set<String>>{
        ...state.selectedForMigration,
        ecosystem: next,
      },
    );
    await _persist();
  }

  Future<void> _persist() async {
    final SharedPreferences prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(ExtensionLibraryState.prefsKey, jsonEncode(state.toPersistedJson()));
  }

  static BackupFormat _formatFor(SourceEcosystem eco) => switch (eco) {
    SourceEcosystem.aidoku => const Aidoku(),
    SourceEcosystem.paperback => const Paperback(),
    SourceEcosystem.tachi => const Mihon(),
  };

  static String _labelOf(SourceEcosystem eco) => switch (eco) {
    SourceEcosystem.aidoku => 'Aidoku',
    SourceEcosystem.paperback => 'Paperback',
    SourceEcosystem.tachi => 'Tachiyomi',
  };
}
