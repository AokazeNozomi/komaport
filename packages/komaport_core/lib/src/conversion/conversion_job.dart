import 'dart:async';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:komaport_core/src/common/convertable.dart';
import 'package:komaport_core/src/conversion/backup_format.dart';
import 'package:komaport_core/src/conversion/conversion_owner.dart';
import 'package:komaport_core/src/conversion/conversion_report.dart';
import 'package:komaport_core/src/conversion/conversion_session.dart';
import 'package:komaport_core/src/conversion/conversion_strategy.dart';
import 'package:komaport_core/src/conversion/format_registry.dart';
import 'package:komaport_core/src/conversion/migration_pipeline.dart';
import 'package:komaport_core/src/conversion/repository_trust.dart';
import 'package:komaport_core/src/conversion/runtime_registry.dart';
import 'package:source_runtime/source_contracts.dart';

/// Where a finished conversion is published (a platform I/O adapter).
abstract interface class ConversionOutput {
  Future<void> publish(Uint8List bytes);
}

SourceFailure? conversionUnavailable(
  FormatRegistry formats,
  RuntimeRegistry runtimes,
  BackupFormat source,
  BackupFormat target, {
  bool forceMigration = false,
}) {
  if (formats.codecFor(source) == null) {
    return CapabilityUnavailableFailure('codec.${source.alias}', 'No codec is registered to read $source');
  }
  if (determineStrategy(source, target) is DirectConversion && !forceMigration) {
    return formats.directTarget(target)
        ? null
        : CapabilityUnavailableFailure('direct.${target.alias}', 'No verified direct conversion to $target');
  }
  if (formats.writerFor(target) == null) {
    return CapabilityUnavailableFailure('writer.${target.alias}', 'No backup writer is registered for $target');
  }
  return runtimes.unavailable(target);
}

final class ConversionRequest {
  const ConversionRequest({
    required this.input,
    required this.sourceFormat,
    required this.targetFormat,
    this.inputName,
    this.repoUrls = const <String>[],
    this.sources = const <String>{},
    this.forceMigration = false,
  });

  final Uint8List input;
  final String? inputName;
  final BackupFormat sourceFormat;
  final BackupFormat targetFormat;
  final List<String> repoUrls;
  final Set<String> sources;
  final bool forceMigration;
}

final class ConversionResult {
  const ConversionResult({required this.draft, required this.input});

  final ConversionDraft draft;
  final ConvertableBackup input;

  ConversionReport get report => draft.report;
  bool get partialAccepted => draft.partialAccepted;
}

final class ConversionJob {
  ConversionJob({
    required this.formats,
    required this.runtimes,
    this.trustStore,
    this.redact = _identity,
    this.onOwnerOpened,
  });

  final FormatRegistry formats;
  final RuntimeRegistry runtimes;
  final TrustStore? trustStore;
  final String Function(String text) redact;
  final FutureOr<void> Function(ConversionOwner owner)? onOwnerOpened;

  static String _identity(String s) => s;

  SourceFailure? unavailable(BackupFormat source, BackupFormat target, {bool forceMigration = false}) =>
      conversionUnavailable(formats, runtimes, source, target, forceMigration: forceMigration);

  bool enabled(BackupFormat source, BackupFormat target, {bool forceMigration = false}) =>
      unavailable(source, target, forceMigration: forceMigration) == null;

  Future<ConversionResult> run(ConversionRequest request, ConversionOutput output, ConversionSession s) async {
    final ConversionRoute route = _route(request, s);

    final ConvertableBackup input = await formats.codecFor(request.sourceFormat)!(
      Uint8List.fromList(request.input),
      name: request.inputName,
    );
    s.onDecoded?.call(input);

    final ConversionDraft draft =
        await MigrationPipeline(
          session: s,
          repoUrls: request.repoUrls,
          explicitSources: request.sources,
          formats: formats,
          trustStore: trustStore,
          redact: redact,
          onOwnerOpened: onOwnerOpened,
        ).execute(
          route,
          sourceBackup: input,
          sourceFormat: request.sourceFormat,
          targetFormat: request.targetFormat,
          inputIdentity: sha256.convert(request.input).toString(),
        );
    await output.publish(draft.bytes);
    await s.journalStore?.clear();
    return ConversionResult(draft: draft, input: input);
  }

  ConversionRoute _route(ConversionRequest request, ConversionSession session) {
    final SourceFailure? missing = unavailable(
      request.sourceFormat,
      request.targetFormat,
      forceMigration: request.forceMigration,
    );
    if (missing != null) throw DestinationUnavailable(missing);
    if (determineStrategy(request.sourceFormat, request.targetFormat) is DirectConversion && !request.forceMigration) {
      return DirectRoute(formats.directConverter!);
    }
    final DestinationRuntime runtime = runtimes.runtimeFor(request.targetFormat)!;
    return MigrationRoute(
      writer: formats.writerFor(request.targetFormat)!,
      createLoader: (RepositoryTrustGate gate) => runtime.createLoader(
        RuntimeContext(settingsFor: session.settingsFor, trust: gate),
      ),
    );
  }
}
