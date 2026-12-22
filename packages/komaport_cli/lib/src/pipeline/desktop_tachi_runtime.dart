import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:komaport_core/komaport_core.dart';
import 'package:source_runtime/source_runtime.dart';
import 'package:unisource/tachi.dart';
import 'package:unisource/unisource.dart';

/// Downloads over HTTP(S); non-200 responses throw.
Future<Uint8List> httpTachiFetch(Uri url) async {
  final http.Response response = await http.get(url);
  if (response.statusCode != 200) throw HttpException('HTTP ${response.statusCode}', uri: url);
  return response.bodyBytes;
}

/// Adapts [RepositoryTrustGate] to Unisource's [UnisourceTrustGate].
final class RepositoryTrustAdapter implements UnisourceTrustGate {
  const RepositoryTrustAdapter(this.gate);

  final RepositoryTrustGate? gate;

  @override
  Future<TrustFailure?> check(String ecosystem, Uri trustKey, String fingerprint) async {
    final RepositoryTrustGate? active = gate;
    if (active == null) return null;
    final bool admitted = await active.admit(ecosystem, trustKey, fingerprint);
    if (admitted) return null;
    return TrustFailure(
      TrustFailureReason.refused,
      'Repository $trustKey ($ecosystem) was not admitted',
    );
  }
}

/// Desktop Tachi host runtime for one conversion run.
final class DesktopTachiRuntime implements TachiHostRuntime {
  DesktopTachiRuntime({
    required this.locate,
    required this.cacheDirectory,
    required this.fetch,
    this.policy = const TachiArtifactPolicy(),
    this.replay = const <String>[],
    this.stateDirectory,
    this.launcher,
    this.onLog,
    this.redactor,
    this.browserPort,
    this.interactionTimeout,
    this.interactiveChallenges = false,
  });

  final SourceOutcome<TachiWorkerLocation> Function() locate;
  final Directory cacheDirectory;
  @override
  final TachiFetch fetch;
  @override
  final TachiArtifactPolicy policy;
  final List<String> replay;
  final String? stateDirectory;
  final WorkerLauncher? launcher;
  final void Function(String line)? onLog;
  final Redactor? redactor;
  final BrowserPort? browserPort;
  final Duration? interactionTimeout;
  final bool interactiveChallenges;

  ConversionOwner? _owner;
  ConversionRuntimeScope? _scope;
  SourceOutcome<TachiRuntime>? _runtime;

  ConversionRuntimeScope? get scope => _scope;

  Future<void> attach(ConversionOwner owner) {
    _owner = owner;
    return owner.adopt(() => _scope?.close());
  }

  @override
  SourceOutcome<TachiRuntime> runtime() => _runtime ??= _create();

  SourceOutcome<TachiRuntime> _create() {
    if (_owner == null || _owner!.isClosed) {
      return const SourceFailed<TachiRuntime>(
        RuntimeUnavailableFailure('No conversion owns the Tachi runtime (attach it before loading)'),
      );
    }
    switch (locate()) {
      case SourceFailed<TachiWorkerLocation>(:final SourceFailure failure):
        return SourceFailed<TachiRuntime>(failure);
      case SourceSuccess<TachiWorkerLocation>(value: final TachiWorkerLocation location):
        final ({TachiRuntime runtime, ConversionRuntimeScope scope}) opened = location.openScope(
          cacheDirectory: cacheDirectory,
          fetch: fetch,
          policy: policy,
          stateDirectory: stateDirectory,
          replay: replay,
          launcher: launcher,
          onLog: onLog,
          redactor: redactor,
          browserPort: browserPort,
          interactionTimeout: interactionTimeout,
          interactiveChallenges: interactiveChallenges,
        );
        _scope = opened.scope;
        return SourceSuccess<TachiRuntime>(opened.runtime);
    }
  }
}

/// A [TrustStore] overlaid with explicitly pre-approved Tachi repository
/// fingerprints (`--trust-tachi-repo URL=SHA256`).
final class PinnedTrustStore implements TrustStore {
  PinnedTrustStore(this.inner, Map<Uri, String> tachiPins)
    : _pins = <String, String>{
        for (final MapEntry<Uri, String> pin in tachiPins.entries)
          InMemoryTrustStore.keyOf(tachiEcosystem, tachiRepositoryBase(pin.key)):
              ArtifactTrustAnchor.normalizeFingerprint(pin.value),
      };

  final TrustStore inner;
  final Map<String, String> _pins;

  static Map<Uri, String> parsePins(Iterable<String> values) {
    final pins = <Uri, String>{};
    for (final value in values) {
      final int i = value.lastIndexOf('=');
      final Uri? url = i > 0 ? Uri.tryParse(value.substring(0, i)) : null;
      if (url == null || (url.scheme != 'https' && url.scheme != 'http')) {
        throw FormatException('Expected URL=SHA256, got "$value"');
      }
      pins[url] = ArtifactTrustAnchor.normalizeFingerprint(value.substring(i + 1));
    }
    return pins;
  }

  @override
  Future<String?> fingerprintFor(String ecosystem, Uri repository) async =>
      _pins[InMemoryTrustStore.keyOf(ecosystem, repository)] ?? await inner.fingerprintFor(ecosystem, repository);

  @override
  Future<void> remember(String ecosystem, Uri repository, String fingerprint) =>
      inner.remember(ecosystem, repository, fingerprint);
}

/// Parses `--tachi-artifact` values: `jar|apk`, `REPO_URL=jar|apk`, or
/// `PACKAGE=jar|apk`.
TachiArtifactPolicy parseTachiArtifactOverrides(Iterable<String> values) {
  TachiArtifactKind kindOf(String value) => TachiArtifactKind.values.firstWhere(
    (TachiArtifactKind k) => k.name == value.toLowerCase(),
    orElse: () => throw FormatException('Tachi artifact kind must be jar or apk, got "$value"'),
  );
  TachiArtifactKind? all;
  final repositories = <Uri, TachiArtifactKind>{};
  final packages = <String, TachiArtifactKind>{};
  for (final value in values) {
    final int i = value.lastIndexOf('=');
    if (i < 0) {
      all = kindOf(value);
      continue;
    }
    final String target = value.substring(0, i);
    final TachiArtifactKind kind = kindOf(value.substring(i + 1));
    final Uri? uri = Uri.tryParse(target);
    if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http')) {
      repositories[tachiRepositoryBase(uri)] = kind;
    } else if (target.isNotEmpty) {
      packages[target] = kind;
    } else {
      throw FormatException('Expected [REPO_URL|PACKAGE=]jar|apk, got "$value"');
    }
  }
  return TachiArtifactPolicy(all: all, repositories: repositories, packages: packages);
}
