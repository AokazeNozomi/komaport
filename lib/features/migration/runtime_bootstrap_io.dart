import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kDebugMode;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:komaport/features/extensions/extension_library_store.dart';
import 'package:komaport/features/migration/migration_service.dart';
import 'package:komaport_core/komaport_core.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:riverpod/misc.dart' show Override;
import 'package:source_runtime_flutter/source_runtime_flutter_io.dart';
import 'package:unisource/io.dart';
import 'package:unisource/tachi.dart';

final Logger _log = Logger('runtime_bootstrap');

/// Global navigator key passed to [SourceRuntimeHost] for in-app interactive
/// challenge WebViews on iOS/Android.
final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

/// Starts local desktop/mobile Unisource runtimes (Aidoku WASM, Paperback
/// QuickJS, Tachiyomi JVM/Android/iOS) and returns Riverpod overrides wiring
/// [migrationServiceProvider] and [extensionArtifactStoreProvider].
Future<List<Override>> startPlatformRuntimeOverrides() async {
  try {
    final Directory supportDir = await getApplicationSupportDirectory();
    final storageRoot = Directory(p.join(supportDir.path, 'unisource'))..createSync(recursive: true);

    final SourceOutcome<SourceRuntimeHost> started = await SourceRuntimeHost.start(
      SourceRuntimeHostConfig(
        storageDirectoryPath: storageRoot.path,
        navigatorKey: rootNavigatorKey,
        developmentRootPath: kDebugMode ? _debugRepoRoot()?.path : null,
        wipeBrowserOnStart: true,
        onLog: _log.fine,
      ),
    );

    switch (started) {
      case SourceSuccess<SourceRuntimeHost>(value: final SourceRuntimeHost host):
        final runtimes = _LocalUnisourceRuntimes(host);
        final trustStore = _FileTrustStore(p.join(storageRoot.path, 'trusted_repos.json'));
        return <Override>[
          migrationServiceProvider.overrideWithValue(
            MigrationService(
              runtimes: runtimes.registry,
              trustStore: trustStore,
              redact: host.redactor.redact,
              onOwnerOpened: runtimes.attach,
            ),
          ),
          extensionArtifactStoreProvider.overrideWithValue(runtimes.artifactStore),
        ];
      case SourceFailed<SourceRuntimeHost>(:final SourceFailure failure):
        _log.warning('Local source runtimes unavailable: ${failure.message}');
        return const <Override>[];
    }
  } on Object catch (e, st) {
    _log.warning('Failed to start local source runtimes: $e', e, st);
    return const <Override>[];
  }
}

final class _DiskExtensionArtifactStore implements ExtensionArtifactStore {
  _DiskExtensionArtifactStore(this._caches);

  final Map<SourceEcosystem, FileArtifactByteCache> _caches;

  @override
  ArtifactByteCache? cacheFor(SourceEcosystem ecosystem) => _caches[ecosystem];

  @override
  int? sizeFor(SourceEcosystem ecosystem, String cacheKey) => _caches[ecosystem]?.get(cacheKey)?.length;

  @override
  void remove(SourceEcosystem ecosystem, String cacheKey) => _caches[ecosystem]?.remove(cacheKey);
}

final class _TrustGateAdapter implements UnisourceTrustGate {
  const _TrustGateAdapter(this._gate);

  final RepositoryTrustGate? _gate;

  @override
  Future<TrustFailure?> check(String ecosystem, Uri trustKey, String fingerprint) async {
    final RepositoryTrustGate? gate = _gate;
    if (gate == null) return null;
    final bool ok = await gate.admit(ecosystem, trustKey, fingerprint);
    return ok ? null : TrustFailure(TrustFailureReason.refused, 'Repository $trustKey was not admitted');
  }
}

final class _LocalUnisourceRuntimes implements TachiHostRuntime {
  _LocalUnisourceRuntimes(this.host);

  final SourceRuntimeHost host;
  ConversionOwner? _owner;
  TachiRuntimeScope? _tachiScope;

  late final Map<SourceEcosystem, FileArtifactByteCache> _caches = <SourceEcosystem, FileArtifactByteCache>{
    for (final SourceEcosystem eco in SourceEcosystem.values)
      eco: FileArtifactByteCache(Directory(p.join(host.config.storageDirectoryPath, 'extensions', eco.name))),
  };

  late final ExtensionArtifactStore artifactStore = _DiskExtensionArtifactStore(_caches);

  late final RuntimeRegistry registry = RuntimeRegistry(<DestinationRuntime>[
    DestinationRuntime.of(
      SourceEcosystem.aidoku,
      probe: () => host.aidoku.failureOrNull,
      createLoader: (RuntimeContext context) => AidokuUnisourceLoader(
        providerFactory: () => host.aidoku.valueOrNull!,
        client: host.client,
        cache: _caches[SourceEcosystem.aidoku],
        onSettings: _registerSecrets,
        settingsFor: context.settingsFor,
      ),
    ),
    DestinationRuntime.of(
      SourceEcosystem.paperback,
      probe: host.paperbackProbe,
      createLoader: (RuntimeContext context) => PaperbackUnisourceLoader(
        client: host.client,
        siteClient: host.config.paperbackSiteClient,
        artifacts: ArtifactCache(Directory(p.join(host.config.storageDirectoryPath, 'paperback_artifacts'))),
        cache: _caches[SourceEcosystem.paperback],
        browserPort: host.browserPort,
        interactionTimeout: host.config.interactionTimeout,
        limits: host.paperbackLimits,
        gate: host.backgroundGate,
        onLog: _logLine,
        trust: _TrustGateAdapter(context.trust),
        onSettings: _registerSecrets,
        settingsFor: context.settingsFor,
      ),
    ),
    DestinationRuntime.of(
      SourceEcosystem.tachi,
      probe: host.tachiProbe,
      createLoader: (RuntimeContext context) => TachiUnisourceLoader(
        host: this,
        cache: _caches[SourceEcosystem.tachi],
        trust: _TrustGateAdapter(context.trust),
        onSettings: _registerSecrets,
        settingsFor: context.settingsFor,
      ),
    ),
  ]);

  Future<void> attach(ConversionOwner owner) {
    _owner = owner;
    return owner.adopt(() async {
      final TachiRuntimeScope? scope = _tachiScope;
      _tachiScope = null;
      await scope?.close();
    });
  }

  void _registerSecrets(SettingsSnapshot s) => s.allSecretValues.forEach(host.redactor.addSecret);

  void _logLine(String line) => host.config.onLog?.call(host.redactor.redact(line));

  @override
  TachiFetch get fetch => host.tachiFetch;

  @override
  TachiArtifactPolicy get policy => host.tachiPolicy;

  @override
  SourceOutcome<TachiRuntime> runtime() {
    if (_owner == null || _owner!.isClosed) {
      return const SourceFailed<TachiRuntime>(
        RuntimeUnavailableFailure('No conversion owns the Tachi runtime'),
      );
    }
    final TachiRuntimeScope? existing = _tachiScope;
    if (existing != null) return SourceSuccess<TachiRuntime>(existing.runtime);
    final SourceOutcome<TachiRuntimeScope> opened = host.openTachiScope();
    return switch (opened) {
      SourceFailed<TachiRuntimeScope>(:final SourceFailure failure) => SourceFailed<TachiRuntime>(failure),
      SourceSuccess<TachiRuntimeScope>(value: final TachiRuntimeScope value) => () {
        _tachiScope = value;
        return SourceSuccess<TachiRuntime>(value.runtime);
      }(),
    };
  }
}

final class _FileTrustStore implements TrustStore {
  const _FileTrustStore(this.path);

  final String path;

  Future<Map<String, String>> _load() async {
    final file = File(path);
    if (!file.existsSync()) return <String, String>{};
    final Object? decoded = jsonDecode(await file.readAsString());
    return decoded is Map<String, Object?>
        ? <String, String>{
            for (final MapEntry<String, Object?> e in decoded.entries)
              if (e.value is String) e.key: e.value! as String,
          }
        : <String, String>{};
  }

  @override
  Future<String?> fingerprintFor(String ecosystem, Uri repository) async =>
      (await _load())[InMemoryTrustStore.keyOf(ecosystem, repository)];

  @override
  Future<void> remember(String ecosystem, Uri repository, String fingerprint) async {
    final Map<String, String> all = await _load();
    all[InMemoryTrustStore.keyOf(ecosystem, repository)] = fingerprint;
    final file = File(path);
    await file.parent.create(recursive: true);
    await file.writeAsString(jsonEncode(all), flush: true);
  }
}

Directory? _debugRepoRoot() {
  Directory dir = Directory.current.absolute;
  while (true) {
    if (File(p.join(dir.path, 'pubspec.yaml')).existsSync() &&
        Directory(p.join(dir.path, 'tools', 'tachi-source-runner')).existsSync()) {
      return dir;
    }
    final Directory parent = dir.parent;
    if (parent.path == dir.path) return null;
    dir = parent;
  }
}
