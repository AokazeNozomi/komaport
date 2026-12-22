import 'dart:io';

import 'package:desktop_webview/desktop_webview.dart' show DesktopBrowserPort;
import 'package:komaport_cli/src/commands/conversion_composition.dart';
import 'package:komaport_cli/src/commands/desktop_runtime.dart';
import 'package:komaport_cli/src/commands/file_stores.dart';
import 'package:komaport_cli/src/commands/web_server_jobs.dart';
import 'package:komaport_cli/src/pipeline/desktop_tachi_runtime.dart';
import 'package:komaport_core/komaport_core.dart';
import 'package:path/path.dart' as p;
import 'package:source_runtime/source_runtime.dart';
import 'package:unisource/io.dart';
import 'package:unisource/tachi.dart';

/// Runs non-interactive desktop conversions on behalf of `ConversionWebServer`.
final class HeadlessConversionRunner {
  const HeadlessConversionRunner({
    required this.formats,
    required this.dataRoot,
    required this.developmentRoot,
    required this.browser,
    required this.tachiRuntimeManifest,
    required this.onLog,
  });

  final FormatRegistry formats;
  final Directory dataRoot;
  final Directory? developmentRoot;
  final DesktopBrowserPort? browser;
  final String? tachiRuntimeManifest;
  final void Function(String line)? onLog;

  SourceFailure? probeTachi() => probeTachiWorker(createTachiRuntime(Redactor()));

  DesktopTachiRuntime createTachiRuntime(Redactor redactor) => DesktopTachiRuntime(
    browserPort: browser,
    interactionTimeout: CliBrowserPolicy.interactionTimeout,
    locate: () => TachiWorkerLocation.resolve(
      manifestPath: tachiRuntimeManifest ?? packagedTachiManifest(),
      developmentRoot: developmentRoot,
    ),
    cacheDirectory: Directory(p.join(dataRoot.path, 'cache', 'tachi')),
    fetch: httpTachiFetch,
    onLog: (String line) => onLog?.call(redactor.redact(line)),
    redactor: redactor,
  );

  Future<void> run({
    required WebServerJob job,
    required ConversionRequest request,
    required Set<String> extensionIds,
    required Set<String> sourceIds,
    required bool acceptPartial,
    required Map<Uri, String> trustPins,
  }) async {
    final redactor = Redactor();
    final DesktopTachiRuntime tachi = createTachiRuntime(redactor);
    final RuntimeRegistry runtimes = cliRuntimeRegistry(
      cache: FileArtifactByteCache(Directory(p.join(dataRoot.path, 'cache', 'extensions'))),
      tachi: tachi,
      cacheRoot: dataRoot.path,
      interactionTimeout: CliBrowserPolicy.interactionTimeout,
      onSettings: (SettingsSnapshot s) => s.allSecretValues.forEach(redactor.addSecret),
      onLog: (String line) => onLog?.call(redactor.redact(line)),
      browserPort: browser,
      redactor: redactor,
    );

    final TrustStore baseTrust = FileTrustStore(p.join(dataRoot.path, 'trust.json'));
    final TrustStore trustStore = trustPins.isEmpty ? baseTrust : PinnedTrustStore(baseTrust, trustPins);

    final conversionJob = ConversionJob(
      formats: formats,
      runtimes: runtimes,
      trustStore: trustStore,
      redact: redactor.redact,
      onOwnerOpened: tachi.attach,
    );

    final output = MemoryConversionOutput();
    final selection = CallbackSelectionPort(
      onSelectSources: (SourceSelectionRequest req) async {
        final ExtensionResolution resolution = resolveExtensions(
          req,
          extensionIds: extensionIds,
          sourceIds: sourceIds,
          canAskUser: false,
        );
        return switch (resolution) {
          Picked(:final List<UnisourceCatalogEntry> extensions) => extensions,
          NeedsUser() => throw StateError(
            'Specify "extensions" or "sources" to run plugin migration via the web API',
          ),
          Fail(:final ExtensionResolutionFailure reason) => throw StateError(
            'Extension selection failed: ${reason.name}',
          ),
        };
      },
      onConfirmMatches: autoAcceptMatches,
      acceptPartial: acceptPartial,
    );

    try {
      final ConversionResult result = await conversionJob.run(
        request,
        output,
        ConversionSession(
          selection: selection,
          onProgress: job.updateProgress,
        ),
      );
      job.complete(
        outputBytes: output.bytes,
        reportJson: result.report.toJson(),
        partialAccepted: result.partialAccepted,
      );
    } on Object catch (e) {
      job.fail(redactor.redact('$e'));
    }
  }
}
