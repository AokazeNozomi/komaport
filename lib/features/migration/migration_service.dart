import 'dart:async';
import 'dart:typed_data';

import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:komaport_core/komaport_core.dart';
import 'package:source_runtime/source_contracts.dart';

/// Host-level backup conversion service pairing [FormatRegistry] and
/// [RuntimeRegistry] (provided by the IO runtime bootstrap or portable web
/// defaults).
final class MigrationService {
  MigrationService({
    FormatRegistry? formats,
    RuntimeRegistry? runtimes,
    this.trustStore,
    this.redact = _identity,
    this.onOwnerOpened,
  }) : formats = formats ?? FormatRegistry.portable(),
       runtimes = runtimes ?? RuntimeRegistry();

  final FormatRegistry formats;
  final RuntimeRegistry runtimes;
  final TrustStore? trustStore;
  final String Function(String) redact;
  final FutureOr<void> Function(ConversionOwner owner)? onOwnerOpened;

  static String _identity(String s) => s;

  ConversionJob createJob() => ConversionJob(
    formats: formats,
    runtimes: runtimes,
    trustStore: trustStore,
    redact: redact,
    onOwnerOpened: onOwnerOpened,
  );

  /// Decodes raw backup [bytes] for [format].
  Future<ConvertableBackup> decode(BackupFormat format, Uint8List bytes, {String? name}) async {
    final BackupDecoder? decoder = formats.codecFor(format);
    if (decoder == null) {
      throw MigrationException('No backup reader is available for ${format.alias}');
    }
    return decoder(bytes, name: name);
  }

  /// Detects a backup format from its filename extension.
  BackupFormat? detectFormat(String fileName) {
    final String lower = fileName.toLowerCase();
    if (lower.endsWith('.aib')) return const Aidoku();
    if (lower.endsWith('.pas4') || lower.endsWith('.zip')) return const Paperback();
    if (lower.endsWith('.tachibk') || lower.endsWith('.proto.gz')) return const Mihon();
    if (lower.endsWith('.tmb')) return const Tachimanga();
    if (lower.endsWith('.backup')) return const Mangayomi();
    return null;
  }

  SourceFailure? unavailable(BackupFormat source, BackupFormat target) =>
      conversionUnavailable(formats, runtimes, source, target);
}

final Provider<MigrationService> migrationServiceProvider = Provider<MigrationService>(
  (Ref ref) => MigrationService(),
);
