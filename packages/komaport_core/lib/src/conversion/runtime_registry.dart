import 'package:komaport_core/src/conversion/backup_format.dart';
import 'package:komaport_core/src/conversion/repository_trust.dart';
import 'package:source_runtime/source_contracts.dart';

/// Context handed to a [DestinationRuntime] when it constructs its
/// [UnisourceLoader].
final class RuntimeContext {
  const RuntimeContext({
    this.settingsFor = defaultExtensionSettings,
    this.trust,
  });

  final ExtensionSettingsResolver settingsFor;
  final RepositoryTrustGate? trust;
}

/// Source ecosystems supported as conversion destinations.
enum SourceEcosystem {
  aidoku('aidoku'),
  paperback('paperback'),
  tachi('tachi');

  const SourceEcosystem(this.id);

  final String id;

  bool serves(BackupFormat format) => switch (this) {
    aidoku => format is Aidoku,
    paperback => format is Paperback,
    tachi => format is Tachiyomi,
  };
}

/// One [UnisourceLoader] runtime registered by a host for a destination
/// ecosystem.
final class DestinationRuntime {
  const DestinationRuntime({
    required this.ecosystem,
    required this.serves,
    required this.createLoader,
    this.probe = _available,
  });

  DestinationRuntime.of(
    SourceEcosystem ecosystem, {
    required UnisourceLoader Function(RuntimeContext context) createLoader,
    SourceFailure? Function() probe = _available,
  }) : this(ecosystem: ecosystem.id, serves: ecosystem.serves, createLoader: createLoader, probe: probe);

  final String ecosystem;
  final bool Function(BackupFormat format) serves;
  final UnisourceLoader Function(RuntimeContext context) createLoader;
  final SourceFailure? Function() probe;

  static SourceFailure? _available() => null;
}

/// Source runtimes registered by a host, resolved per destination format.
final class RuntimeRegistry {
  RuntimeRegistry([Iterable<DestinationRuntime> runtimes = const <DestinationRuntime>[]]) {
    runtimes.forEach(register);
  }

  final List<DestinationRuntime> _runtimes = <DestinationRuntime>[];

  void register(DestinationRuntime runtime) => _runtimes.add(runtime);

  List<DestinationRuntime> get runtimes => List<DestinationRuntime>.unmodifiable(_runtimes);

  DestinationRuntime? runtimeFor(BackupFormat format) =>
      _runtimes.where((DestinationRuntime r) => r.serves(format)).firstOrNull;

  SourceFailure? unavailable(BackupFormat format) {
    final DestinationRuntime? runtime = runtimeFor(format);
    if (runtime == null) {
      return CapabilityUnavailableFailure('runtime.${format.alias}', 'No source runtime is registered for $format');
    }
    return runtime.probe();
  }

  SourceOutcome<UnisourceLoader> loaderFor(
    BackupFormat format, [
    RuntimeContext context = const RuntimeContext(),
  ]) {
    final SourceFailure? missing = unavailable(format);
    if (missing != null) return SourceFailed<UnisourceLoader>(missing);
    return SourceSuccess<UnisourceLoader>(runtimeFor(format)!.createLoader(context));
  }
}
