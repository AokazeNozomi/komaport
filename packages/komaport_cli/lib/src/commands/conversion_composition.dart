import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:komaport_cli/src/formats/mangayomi/mangayomi_backup.dart';
import 'package:komaport_cli/src/formats/tachimanga/tachi_to_tachimanga.dart';
import 'package:komaport_cli/src/formats/tachimanga/tachimanga_backup.dart';
import 'package:komaport_cli/src/pipeline/desktop_tachi_runtime.dart';
import 'package:komaport_core/komaport_core.dart';
import 'package:path/path.dart' as p;
import 'package:source_runtime/source_runtime.dart';
import 'package:unisource/unisource.dart';

/// The CLI composition root: portable codecs and writers plus Tachimanga
/// (SQLite) and Mangayomi codecs and the Tachimanga <-> Tachi direct converter.
FormatRegistry cliFormatRegistry() => FormatRegistry.portable()
  ..registerCodec(
    const Tachimanga(),
    (Uint8List bytes, {String? name}) => TachimangaBackup.fromData(bytes),
  )
  ..registerCodec(
    const Mangayomi(),
    (Uint8List bytes, {String? name}) async => MangayomiBackup.fromData(bytes),
  )
  ..registerDirectConverter(legacyDirectConvert, targets: const <BackupFormat>[Tachimanga(), Mihon()]);

/// Whether the desktop Tachi worker can be located (no worker is started).
SourceFailure? probeTachiWorker(DesktopTachiRuntime tachi) => tachi.locate().failureOrNull;

/// Desktop source runtimes built directly on `package:unisource/unisource.dart`.
RuntimeRegistry cliRuntimeRegistry({
  required ArtifactByteCache cache,
  required DesktopTachiRuntime tachi,
  required String cacheRoot,
  required Duration interactionTimeout,
  void Function(SettingsSnapshot settings)? onSettings,
  void Function(String line)? onLog,
  SourceFailure? Function()? paperbackProbe,
  SourceFailure? Function()? tachiProbe,
  BrowserPort? browserPort,
  http.Client? paperbackClient,
  http.Client? paperbackSiteClient,
  Redactor? redactor,
}) => RuntimeRegistry(<DestinationRuntime>[
  DestinationRuntime.of(
    SourceEcosystem.aidoku,
    createLoader: (RuntimeContext context) => AidokuUnisourceLoader(
      onSettings: onSettings,
      settingsFor: context.settingsFor,
      cache: cache,
    ),
  ),
  DestinationRuntime.of(
    SourceEcosystem.paperback,
    createLoader: (RuntimeContext context) => PaperbackUnisourceLoader(
      client: paperbackClient ?? http.Client(),
      siteClient: paperbackSiteClient,
      artifacts: ArtifactCache(Directory(p.join(cacheRoot, 'paperback_artifacts'))),
      browserPort: browserPort,
      interactionTimeout: interactionTimeout,
      onLog: onLog == null ? null : (String l) => onLog(redactor?.redact(l) ?? l),
      trust: RepositoryTrustAdapter(context.trust),
      cache: cache,
      onSettings: onSettings,
      settingsFor: context.settingsFor,
    ),
    probe: paperbackProbe ?? () => null,
  ),
  DestinationRuntime.of(
    SourceEcosystem.tachi,
    createLoader: (RuntimeContext context) => TachiUnisourceLoader(
      host: tachi,
      trust: RepositoryTrustAdapter(context.trust),
      onSettings: onSettings,
      settingsFor: context.settingsFor,
      cache: cache,
    ),
    probe: tachiProbe ?? () => probeTachiWorker(tachi),
  ),
]);
