import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show immutable;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:komaport_core/komaport_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persisted metadata for one locally downloaded extension so KomaPort reuses
/// cached artifacts between migrations and surfaces version upgrades cleanly.
@immutable
final class InstalledExtension {
  const InstalledExtension({
    required this.id,
    required this.name,
    required this.ecosystem,
    required this.version,
    required this.cacheKey,
    this.iconUrl,
    this.languages = const <String>[],
    this.sourceIds = const <String>[],
    this.sizeBytes,
    this.installedAtMillis = 0,
  });

  factory InstalledExtension.fromCatalog(
    UnisourceCatalogEntry entry, {
    required SourceEcosystem ecosystem,
    int? sizeBytes,
    int? installedAtMillis,
  }) => InstalledExtension(
    id: entry.id,
    name: entry.name,
    ecosystem: ecosystem,
    version: entry.version,
    cacheKey: entry.cacheKey,
    iconUrl: entry.iconUrl,
    languages: entry.languages,
    sourceIds: entry.sourceIds,
    sizeBytes: sizeBytes,
    installedAtMillis: installedAtMillis ?? DateTime.now().millisecondsSinceEpoch,
  );

  static InstalledExtension? fromJson(Object? raw) {
    if (raw is! Map<String, Object?>) return null;
    final Object? id = raw['id'];
    final Object? name = raw['name'];
    final Object? ecoName = raw['ecosystem'];
    final Object? version = raw['version'];
    final Object? cacheKey = raw['cacheKey'];
    if (id is! String || name is! String || ecoName is! String || version is! String || cacheKey is! String) {
      return null;
    }
    final SourceEcosystem? ecosystem = SourceEcosystem.values
        .where((SourceEcosystem e) => e.name == ecoName)
        .firstOrNull;
    if (ecosystem == null) return null;
    return InstalledExtension(
      id: id,
      name: name,
      ecosystem: ecosystem,
      version: version,
      cacheKey: cacheKey,
      iconUrl: raw['iconUrl'] as String?,
      languages: <String>[
        for (final Object? l in raw['languages'] as List<Object?>? ?? const <Object?>[])
          if (l is String) l,
      ],
      sourceIds: <String>[
        for (final Object? s in raw['sourceIds'] as List<Object?>? ?? const <Object?>[])
          if (s is String) s,
      ],
      sizeBytes: raw['sizeBytes'] is int ? raw['sizeBytes']! as int : null,
      installedAtMillis: raw['installedAtMillis'] is int ? raw['installedAtMillis']! as int : 0,
    );
  }

  final String id;
  final String name;
  final SourceEcosystem ecosystem;
  final String version;
  final String cacheKey;
  final String? iconUrl;
  final List<String> languages;
  final List<String> sourceIds;
  final int? sizeBytes;
  final int installedAtMillis;

  bool hasUpdateFrom(UnisourceCatalogEntry remote) => remote.cacheKey != cacheKey || remote.version != version;

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'name': name,
    'ecosystem': ecosystem.name,
    'version': version,
    'cacheKey': cacheKey,
    if (iconUrl != null) 'iconUrl': iconUrl,
    'languages': languages,
    'sourceIds': sourceIds,
    if (sizeBytes != null) 'sizeBytes': sizeBytes,
    'installedAtMillis': installedAtMillis,
  };
}

/// Platform artifact byte store for installed extensions.
abstract interface class ExtensionArtifactStore {
  ArtifactByteCache? cacheFor(SourceEcosystem ecosystem);
  int? sizeFor(SourceEcosystem ecosystem, String cacheKey);
  void remove(SourceEcosystem ecosystem, String cacheKey);
}

final class InMemoryArtifactByteCache implements ArtifactByteCache {
  final Map<String, Uint8List> _entries = <String, Uint8List>{};

  @override
  bool contains(String cacheKey) => _entries.containsKey(cacheKey);

  @override
  Uint8List? get(String cacheKey) => _entries[cacheKey];

  @override
  void put(String cacheKey, Uint8List bytes) => _entries[cacheKey] = Uint8List.fromList(bytes);

  @override
  void remove(String cacheKey) => _entries.remove(cacheKey);
}

final class InMemoryExtensionArtifactStore implements ExtensionArtifactStore {
  final Map<SourceEcosystem, InMemoryArtifactByteCache> _caches = <SourceEcosystem, InMemoryArtifactByteCache>{
    for (final SourceEcosystem eco in SourceEcosystem.values) eco: InMemoryArtifactByteCache(),
  };

  @override
  ArtifactByteCache? cacheFor(SourceEcosystem ecosystem) => _caches[ecosystem];

  @override
  int? sizeFor(SourceEcosystem ecosystem, String cacheKey) => _caches[ecosystem]?.get(cacheKey)?.length;

  @override
  void remove(SourceEcosystem ecosystem, String cacheKey) => _caches[ecosystem]?.remove(cacheKey);
}

final Provider<ExtensionArtifactStore> extensionArtifactStoreProvider = Provider<ExtensionArtifactStore>(
  (Ref ref) => InMemoryExtensionArtifactStore(),
);

/// App-wide persisted repositories and installed extensions across ecosystems.
@immutable
final class ExtensionLibraryState {
  const ExtensionLibraryState({
    this.repositories = const <SourceEcosystem, List<String>>{},
    this.installed = const <SourceEcosystem, Map<String, InstalledExtension>>{},
    this.catalogs = const <SourceEcosystem, List<UnisourceCatalogEntry>>{},
    this.selectedForMigration = const <SourceEcosystem, Set<String>>{},
    this.busyMessage,
    this.errorMessage,
  });

  static const String prefsKey = 'komaport_extension_library_v1';

  final Map<SourceEcosystem, List<String>> repositories;
  final Map<SourceEcosystem, Map<String, InstalledExtension>> installed;
  final Map<SourceEcosystem, List<UnisourceCatalogEntry>> catalogs;
  final Map<SourceEcosystem, Set<String>> selectedForMigration;
  final String? busyMessage;
  final String? errorMessage;

  List<String> repositoriesFor(SourceEcosystem eco) => repositories[eco] ?? const <String>[];

  Map<String, InstalledExtension> installedFor(SourceEcosystem eco) =>
      installed[eco] ?? const <String, InstalledExtension>{};

  List<UnisourceCatalogEntry> catalogFor(SourceEcosystem eco) => catalogs[eco] ?? const <UnisourceCatalogEntry>[];

  Set<String> selectedIdsFor(SourceEcosystem eco) => selectedForMigration[eco] ?? const <String>{};

  int get totalInstalledCount =>
      installed.values.fold<int>(0, (int sum, Map<String, InstalledExtension> m) => sum + m.length);

  int get totalRepositoryCount => repositories.values.fold<int>(0, (int sum, List<String> list) => sum + list.length);

  List<({InstalledExtension installed, UnisourceCatalogEntry remote})> updatesFor(SourceEcosystem eco) {
    final Map<String, InstalledExtension> local = installedFor(eco);
    final updates = <({InstalledExtension installed, UnisourceCatalogEntry remote})>[];
    for (final UnisourceCatalogEntry remote in catalogFor(eco)) {
      final InstalledExtension? current = local[remote.id];
      if (current != null && current.hasUpdateFrom(remote)) {
        updates.add((installed: current, remote: remote));
      }
    }
    return updates;
  }

  int get totalUpdateCount =>
      SourceEcosystem.values.fold<int>(0, (int sum, SourceEcosystem eco) => sum + updatesFor(eco).length);

  factory ExtensionLibraryState.fromPrefs(SharedPreferences prefs) {
    final String? raw = prefs.getString(prefsKey);
    if (raw == null || raw.isEmpty) return const ExtensionLibraryState();
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, Object?>) return const ExtensionLibraryState();

      final repos = <SourceEcosystem, List<String>>{};
      final Object? rawRepos = decoded['repositories'];
      if (rawRepos is Map<String, Object?>) {
        for (final MapEntry<String, Object?> e in rawRepos.entries) {
          final SourceEcosystem? eco = SourceEcosystem.values.where((SourceEcosystem x) => x.name == e.key).firstOrNull;
          if (eco != null && e.value is List<Object?>) {
            repos[eco] = <String>[
              for (final Object? u in e.value! as List<Object?>)
                if (u is String && u.trim().isNotEmpty) u.trim(),
            ];
          }
        }
      }

      final installed = <SourceEcosystem, Map<String, InstalledExtension>>{};
      final Object? rawInstalled = decoded['installed'];
      if (rawInstalled is Map<String, Object?>) {
        for (final MapEntry<String, Object?> e in rawInstalled.entries) {
          final SourceEcosystem? eco = SourceEcosystem.values.where((SourceEcosystem x) => x.name == e.key).firstOrNull;
          if (eco != null && e.value is List<Object?>) {
            final byId = <String, InstalledExtension>{};
            for (final item in e.value! as List<Object?>) {
              final InstalledExtension? rec = InstalledExtension.fromJson(item);
              if (rec != null) byId[rec.id] = rec;
            }
            installed[eco] = byId;
          }
        }
      }

      final selected = <SourceEcosystem, Set<String>>{};
      final Object? rawSelected = decoded['selectedForMigration'];
      if (rawSelected is Map<String, Object?>) {
        for (final MapEntry<String, Object?> e in rawSelected.entries) {
          final SourceEcosystem? eco = SourceEcosystem.values.where((SourceEcosystem x) => x.name == e.key).firstOrNull;
          if (eco != null && e.value is List<Object?>) {
            selected[eco] = <String>{
              for (final Object? id in e.value! as List<Object?>)
                if (id is String && id.isNotEmpty) id,
            };
          }
        }
      }

      return ExtensionLibraryState(
        repositories: repos,
        installed: installed,
        selectedForMigration: selected,
      );
    } on Object {
      return const ExtensionLibraryState();
    }
  }

  Map<String, Object?> toPersistedJson() => <String, Object?>{
    'repositories': <String, List<String>>{
      for (final MapEntry<SourceEcosystem, List<String>> e in repositories.entries) e.key.name: e.value,
    },
    'installed': <String, List<Map<String, Object?>>>{
      for (final MapEntry<SourceEcosystem, Map<String, InstalledExtension>> e in installed.entries)
        e.key.name: <Map<String, Object?>>[for (final InstalledExtension rec in e.value.values) rec.toJson()],
    },
    'selectedForMigration': <String, List<String>>{
      for (final MapEntry<SourceEcosystem, Set<String>> e in selectedForMigration.entries)
        e.key.name: e.value.toList()..sort(),
    },
  };

  ExtensionLibraryState copyWith({
    Map<SourceEcosystem, List<String>>? repositories,
    Map<SourceEcosystem, Map<String, InstalledExtension>>? installed,
    Map<SourceEcosystem, List<UnisourceCatalogEntry>>? catalogs,
    Map<SourceEcosystem, Set<String>>? selectedForMigration,
    String? busyMessage,
    bool clearBusy = false,
    String? errorMessage,
    bool clearError = false,
  }) => ExtensionLibraryState(
    repositories: repositories ?? this.repositories,
    installed: installed ?? this.installed,
    catalogs: catalogs ?? this.catalogs,
    selectedForMigration: selectedForMigration ?? this.selectedForMigration,
    busyMessage: clearBusy ? null : (busyMessage ?? this.busyMessage),
    errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
  );
}
