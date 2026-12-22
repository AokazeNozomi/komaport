// ignore_for_file: avoid_print

import 'dart:async';
import 'dart:io' as io;
import 'dart:typed_data';

import 'package:args/args.dart';
import 'package:args/command_runner.dart';
import 'package:desktop_webview/desktop_webview.dart' show DesktopBrowserPort;
import 'package:komaport_cli/komaport_cli.dart';
import 'package:komaport_cli/src/commands/chapter_resolve_screen.dart';
import 'package:komaport_cli/src/commands/conversion_composition.dart';
import 'package:komaport_cli/src/commands/convert_command_prompts.dart';
import 'package:komaport_cli/src/commands/convert_options.dart';
import 'package:komaport_cli/src/commands/desktop_runtime.dart';
import 'package:komaport_cli/src/commands/extension_select_screen.dart';
import 'package:komaport_cli/src/commands/format_select_screen.dart';
import 'package:komaport_cli/src/commands/migration_dashboard.dart';
import 'package:komaport_cli/src/commands/redacting_log.dart';
import 'package:komaport_cli/src/commands/terminal_ui.dart';
import 'package:path/path.dart' as p;
import 'package:unisource/io.dart';
import 'package:unisource/tachi.dart' show TachiWorkerLocation;

export 'convert_command_prompts.dart' show autoAcceptMatches, registerUserSettingSecrets;

class ConvertCommand extends Command<void> {
  /// Set by the migration pipeline; printed once the terminal is restored.
  ConversionReport? _conversionReport;

  @override
  final String name = 'convert';
  @override
  final String description = 'Convert a manga backup to another format.';

  static final List<String> _aliases = BackupFormat.values.map((BackupFormat f) => f.alias).toList();

  /// Formats with a registered writer or direct converter; whether a pair
  /// is enabled on this host is checked once the input format is known.
  static final List<BackupFormat> _outputFormats = cliFormatRegistry().outputFormats;

  ConvertCommand() {
    argParser
      ..addFlag('verbose', abbr: 'v', negatable: false, help: 'Show additional command output.')
      ..addOption(
        'backup',
        abbr: 'b',
        help: 'A backup file to convert to the output format.',
      )
      ..addOption(
        'output-format',
        abbr: 'f',
        help: 'The output backup format.',
        allowed: _outputFormats.map((BackupFormat f) => f.alias).toList(),
      )
      ..addOption(
        'input-format',
        abbr: 'i',
        help: 'Specify the input backup format if not detected automatically.',
        allowed: _aliases,
      )
      ..addMultiOption(
        'repos',
        abbr: 'r',
        valueHelp: 'URL',
        help:
            'Extension repository URL for the destination ecosystem (repeatable). There is no built-in '
            'repository: migration needs at least one (asked for interactively, required unattended).',
      )
      ..addMultiOption(
        'extensions',
        abbr: 'e',
        valueHelp: 'EXTENSION_ID',
        help:
            'Extension (package) ID from your repositories to use (repeatable). Skips interactive selection; '
            'unattended migration needs --extensions or --sources. Their sources are narrowed to the '
            "backup's languages (see --languages).",
      )
      ..addMultiOption(
        'sources',
        valueHelp: 'SOURCE_ID',
        help:
            'Runtime source ID to search (repeatable), for example one source of a multi-language package. '
            'Exactly these sources are used, with no language narrowing; the extensions hosting them are '
            'selected unless --extensions names them.',
      )
      ..addOption(
        'settings',
        valueHelp: 'settings.json',
        help:
            'Extension settings file: {"extensions": {"<extension id>": {"values": {...}, "secrets": {...}, '
            '"sources": {"<source id>": {"values": {...}, "secrets": {...}}}}}}. Secrets stay in memory only.',
      )
      ..addMultiOption(
        'setting',
        valueHelp: 'EXTENSION_ID=KEY=VALUE',
        help:
            'One non-secret extension setting (repeatable; true/false and integers are typed), applied over '
            '--settings. Put secrets in the settings file, not on the command line.',
      )
      ..addOption(
        'max-rating',
        help:
            'Maximum extension content rating (safe, suggestive, nsfw). Defaults to suggestive, or nsfw '
            'with --confirm-adult; nsfw requires --confirm-adult.',
        allowed: <String>['safe', 'suggestive', 'nsfw'],
      )
      ..addFlag(
        'confirm-adult',
        negatable: false,
        help:
            'Confirm you are of legal age to view adult content. Adult (NSFW) and unrated sources '
            'are hidden from source selection without it.',
      )
      ..addOption(
        'languages',
        valueHelp: 'en,ja|all',
        help:
            'Search only sources in these languages (plus multi-language sources). Defaults to the '
            "languages found in the backup; 'all' searches every language.",
      )
      ..addFlag(
        'accept-partial',
        negatable: false,
        help:
            'Accept a partial conversion (unresolved or unrepresentable records) without asking. '
            'Without it, an unattended partial conversion writes nothing.',
      )
      ..addFlag(
        'fresh',
        negatable: false,
        help: 'Discard any conversion journal for this output and start over.',
      )
      ..addOption(
        'journal',
        help:
            'Conversion journal path, used to resume an interrupted conversion. '
            'Defaults to <output-basename>.journal.json; deleted after the output is written.',
      )
      ..addOption(
        'output',
        abbr: 'o',
        help: 'Output file path. Defaults to <input>_converted.<ext> next to the backup file.',
      )
      ..addMultiOption(
        'trust-tachi-repo',
        valueHelp: 'URL=SHA256',
        help:
            'Pre-approve a Tachi repository signing fingerprint (certificate SHA-256). Unattended runs '
            'refuse first-seen or changed fingerprints without it.',
      )
      ..addMultiOption(
        'tachi-artifact',
        valueHelp: 'jar|apk|REPO_URL=jar|apk|PACKAGE=jar|apk',
        help:
            'Force the Tachi artifact kind for every repository, one repository, or one package. '
            'Defaults to the JAR when a repository publishes one, otherwise the APK.',
      )
      ..addOption(
        'tachi-runtime',
        valueHelp: 'tachi-runtime.json',
        help:
            'Tachi worker runtime manifest. Defaults to the packaged runtime beside the executable, '
            'else the development install (./gradlew installDist).',
      )
      ..addOption(
        'webview-helper',
        valueHelp: 'runtime-artifacts.json',
        help:
            'Desktop WebView helper manifest (browser access for sources that need it). Defaults to the '
            'packaged runtime beside the executable, else the development build.',
      )
      ..addOption(
        'tachi-handshake-deadline-ms',
        help:
            'Deadline for the Tachi worker handshake, in milliseconds. Required unless the runtime manifest '
            'sets handshakeDeadlineMs; the worker reports every other limit itself.',
      )
      ..addOption(
        'log-file',
        abbr: 'l',
        help:
            'Log file path for verbose output in interactive mode. '
            'Defaults to <output-basename>.log next to the output file.',
      );
  }

  @override
  Future<void> run() async {
    final ArgResults results = argResults!;
    final ConvertOptions options;
    try {
      options = ConvertOptions.parse(results);
    } on FormatException catch (e) {
      throw UsageException(e.message, usage);
    }
    final bool interactive = hasTerminal;

    // Single TerminalContext for the entire interactive session — stdin's
    // broadcast subscription is killed on dispose(), so we must not create
    // multiple short-lived contexts.
    final TerminalContext? context = interactive ? TerminalContext() : null;

    // --- Backup file path ---
    String? backupPath = options.backup;
    if (backupPath == null) {
      if (!interactive) {
        context?.showCursor();
        context?.dispose();
        throw UsageException('--backup is required in non-interactive mode.', usage);
      }
      backupPath = await readPathInput(context!, prompt: 'Backup file path: ');
      if (backupPath == null || backupPath.isEmpty) {
        context.showCursor();
        context.dispose();
        throw UsageException('No backup file path provided.', usage);
      }
    }

    final backupFile = io.File(backupPath);
    if (!backupFile.existsSync()) {
      context?.showCursor();
      context?.dispose();
      throw UsageException('Backup file does not exist: ${backupFile.path}', usage);
    }

    try {
      await _runWithContext(options, results.arguments, interactive, backupFile, context);
    } finally {
      context?.showCursor();
      context?.dispose();
    }
    // Printed after the terminal leaves raw mode and the loading region is
    // cleared, so multi-line output is neither erased nor stair-stepped.
    _conversionReport?.describe().forEach(print);
  }

  Future<void> _runWithContext(
    ConvertOptions options,
    List<String> arguments,
    bool interactive,
    io.File backupFile,
    TerminalContext? context,
  ) async {
    final bool verbose = options.verbose;
    // --- Output format ---
    final BackupFormat outputFormat;
    final BackupFormat? namedOutputFormat = options.outputFormat;
    if (namedOutputFormat == null) {
      if (!interactive) {
        throw UsageException('--output-format is required in non-interactive mode.', usage);
      }
      final BackupFormat? picked = await FormatSelectScreen().run(
        context: context!,
        formats: _outputFormats,
        title: 'Select output format',
      );
      if (picked == null) {
        throw UsageException('No output format selected.', usage);
      }
      outputFormat = picked;
    } else {
      outputFormat = namedOutputFormat;
    }

    // --- Input format ---
    final String backupFileExtension = p.extension(backupFile.uri.toString());

    BackupFormat? inputFormat = options.inputFormat ?? BackupFormat.byExtension(backupFileExtension);

    if (inputFormat == null) {
      if (!interactive) {
        throw UsageException(
          'Unsupported file extension: "$backupFileExtension". Use --input-format to specify.',
          usage,
        );
      }
      context!.write('Could not detect format from extension "$backupFileExtension".\r\n');
      final BackupFormat? picked = await FormatSelectScreen().run(
        context: context,
        formats: BackupFormat.values,
        title: 'Select input format',
      );
      if (picked == null) {
        throw UsageException('No input format selected.', usage);
      }
      inputFormat = picked;
    }
    final BackupFormat resolvedInputFormat = inputFormat;

    List<String> repoUrls = options.repos;
    final SourceRatingPolicy ratingPolicy = options.ratingPolicy;
    final SourceLanguagePolicy? languagePolicy = options.languagePolicy;
    // Extension picks and settings are the user's (no built-in defaults).
    final List<String> extensionIds = options.extensionIds;
    final Set<String> sourceIds = options.sourceIds;
    final UserExtensionSettings userSettings = readUserSettings(options.settingsFile, options.settingFlags);

    final ConversionStrategy strategy = determineStrategy(resolvedInputFormat, outputFormat);
    var forceMigration = false;

    if (interactive) {
      if (strategy is DirectConversion) {
        context!.write(
          '${resolvedInputFormat.alias} can be converted directly to '
          '${outputFormat.alias} without plugins.\r\n'
          'Use plugin migration instead? [y/N] ',
        );
        forceMigration = await readYesNo(context);
        context.write('\r\n');
      } else if (isSameBackupFormat(resolvedInputFormat, outputFormat)) {
        context!.write(
          'Source (${resolvedInputFormat.alias}) and target (${outputFormat.alias}) '
          'use the same backup format. '
          'This will re-migrate all manga through plugins.\r\n'
          'Continue? [y/N] ',
        );
        if (!await readYesNo(context)) {
          throw UsageException('Aborted.', usage);
        }
        context.write('\r\n');
      }
    }

    // --- Composition root (KTD15): formats, desktop runtimes, enablement ---
    final FormatRegistry formats = cliFormatRegistry();
    // One session redactor for every log line and user-visible error (KTD9).
    final redactor = Redactor();
    // Every secret the user supplied (settings file and --setting flags,
    // including values under secret-like keys) is registered now, before any
    // worker, helper or plugin can log, not only when a loader opens it.
    registerUserSettingSecrets(userSettings, redactor);
    RedactingLog? activeLog;
    // One desktop WebView helper per conversion serves both workers' browser
    // requests (KTD20). Interactive runs may show its window for a challenge;
    // unattended runs never open a window (interaction-required).
    // Development build outputs only when running from source or with an
    // explicit development root; a compiled CLI never searches for them.
    final io.Directory? developmentRoot = developmentRepositoryRoot();
    final (DesktopBrowserPort? browser, String? browserUnavailable) = createCliBrowserPort(
      interactive: interactive,
      dataRoot: io.Directory(p.join(userConfigDirectory(), 'cache', 'webview')),
      manifest: locateWebViewHelperManifest(
        explicit: options.webviewHelper,
        developmentRoot: developmentRoot,
      ),
      onLog: (String line) => activeLog?.writeln(line),
    );
    if (browserUnavailable != null && verbose) {
      print('[VERBOSE] Browser-backed source features are unavailable: $browserUnavailable');
    }
    final tachi = DesktopTachiRuntime(
      browserPort: browser,
      interactionTimeout: CliBrowserPolicy.interactionTimeout,
      interactiveChallenges: interactive,
      locate: () => TachiWorkerLocation.resolve(
        manifestPath: options.tachiRuntime ?? packagedTachiManifest(),
        handshakeDeadline: options.tachiHandshakeDeadline,
        developmentRoot: developmentRoot,
      ),
      cacheDirectory: io.Directory(p.join(userConfigDirectory(), 'cache', 'tachi')),
      fetch: httpTachiFetch,
      policy: options.tachiPolicy,
      onLog: (String line) => activeLog?.writeln(line),
      redactor: redactor,
    );
    final RuntimeRegistry runtimes = cliRuntimeRegistry(
      cache: FileArtifactByteCache(io.Directory(p.join(userConfigDirectory(), 'cache', 'extensions'))),
      tachi: tachi,
      cacheRoot: userConfigDirectory(),
      onSettings: (SettingsSnapshot settings) => activeLog?.addSecrets(settings),
      onLog: (String line) => activeLog?.writeln(line),
      browserPort: browser,
      interactionTimeout: CliBrowserPolicy.interactionTimeout,
      redactor: redactor,
    );
    final SourceFailure? unavailable = conversionUnavailable(
      formats,
      runtimes,
      resolvedInputFormat,
      outputFormat,
      forceMigration: forceMigration,
    );
    if (unavailable != null) {
      throw UsageException(
        '${resolvedInputFormat.alias} → ${outputFormat.alias} is not available on this host: ${unavailable.message}',
        usage,
      );
    }

    // --- Repo URL prompt ---
    final bool willMigrate = strategy is Migration || forceMigration;
    if (interactive && willMigrate && repoUrls.isEmpty) {
      final required = strategy is Migration;
      final promptLabel = required ? 'Extension repo URL: ' : 'Extension repo URL (Enter to skip): ';
      String? repoInput;
      do {
        repoInput = await readLineInput(context!, prompt: promptLabel);
        if (repoInput == null) {
          throw UsageException('Cancelled.', usage);
        }
        if (repoInput.isEmpty && required) {
          context.write('A repo URL is required for migration.\r\n');
        }
      } while (repoInput.isEmpty && required);
      if (repoInput.isNotEmpty) {
        repoUrls = [repoInput];
      }
    }
    if (!interactive && willMigrate) {
      if (repoUrls.isEmpty) {
        throw UsageException('--repos is required for unattended migration: there is no built-in repository.', usage);
      }
      if (extensionIds.isEmpty && sourceIds.isEmpty) {
        throw UsageException(
          'Unattended migration needs --extensions or --sources: extensions are never picked automatically.',
          usage,
        );
      }
    }

    // --- Output path ---
    final String defaultOutputPath = p.join(
      p.dirname(backupFile.path),
      '${p.basenameWithoutExtension(backupFile.uri.toString())}_converted'
      '${outputFormat.extensions.first}',
    );

    String outputPath;
    final String? namedOutput = options.output;
    if (namedOutput != null) {
      outputPath = namedOutput;
    } else if (interactive) {
      final String? customPath = await readPathInput(
        context!,
        prompt: 'Output path: ',
        defaultValue: defaultOutputPath,
      );
      if (customPath == null) {
        throw UsageException('Cancelled.', usage);
      }
      outputPath = customPath;
    } else {
      outputPath = defaultOutputPath;
    }

    // If -o points to a directory, append default filename inside it.
    if (io.FileSystemEntity.isDirectorySync(outputPath) ||
        outputPath.endsWith(p.separator) ||
        outputPath.endsWith('/')) {
      outputPath = p.join(
        outputPath,
        '${p.basenameWithoutExtension(backupFile.uri.toString())}_converted${outputFormat.extensions.first}',
      );
    }

    final String logPath = options.logFile ?? (interactive ? '${p.withoutExtension(outputPath)}.log' : '');
    final io.IOSink? logSink = logPath.isNotEmpty ? io.File(logPath).openWrite() : null;
    final log = RedactingLog(logSink, redactor: redactor);
    activeLog = log;
    final String journalPath = options.journal ?? '${p.withoutExtension(outputPath)}.journal.json';
    final bool acceptPartial = options.acceptPartial;

    // Loading indicator for interactive startup.
    final Spinner? spinner = interactive ? Spinner() : null;
    final ScreenRegion? loadingRegion = context != null ? ScreenRegion(context) : null;
    var loadingMessage = '';
    void updateLoading(String message) {
      loadingMessage = message;
      loadingRegion?.render(['${spinner!.frame} $loadingMessage']);
    }

    /// Pauses the loading spinner around an interactive screen.
    Future<T> paused<T>(Future<T> Function(TerminalContext context) body) async {
      spinner!.stop();
      loadingRegion!.clear();
      context!.showCursor();
      try {
        return await body(context);
      } finally {
        context.hideCursor();
        spinner.start(() => loadingRegion.render(['${spinner.frame} $loadingMessage']));
      }
    }

    if (interactive) {
      context!.hideCursor();
      spinner!.start(() => loadingRegion!.render(['${spinner.frame} $loadingMessage']));
    }

    final selection = CallbackSelectionPort(
      onSelectSources: (SourceSelectionRequest request) async {
        final ExtensionResolution resolution = resolveExtensions(
          request,
          extensionIds: extensionIds.toSet(),
          sourceIds: sourceIds,
          canAskUser: interactive,
        );
        for (final String id in resolution.unmatched) {
          Zone.root.print('Warning: extension "$id" not found in repos (or hidden by the content rating).');
        }
        switch (resolution) {
          case Picked(:final List<UnisourceCatalogEntry> extensions):
            return extensions;
          case NeedsUser():
            final List<UnisourceCatalogEntry>? result = await paused(
              (TerminalContext c) => ExtensionSelectScreen().run(
                context: c,
                extensions: request.available,
                hiddenByRating: request.hiddenByRating,
              ),
            );
            if (result == null || result.isEmpty) {
              throw const MigrationException('No extensions selected.');
            }
            return result;
          case Fail(reason: ExtensionResolutionFailure.nothingOffered):
            throw MigrationException(
              'No extensions available in the given repositories at the selected content rating'
              '${request.hiddenByRating > 0 ? ' (${request.hiddenByRating} hidden by rating; see --confirm-adult)' : ''}.',
            );
          case Fail(reason: ExtensionResolutionFailure.sourcesNotHosted):
            throw UsageException(
              'No extension in the given repositories hosts the named sources (or they are hidden by the '
              'content rating).',
              usage,
            );
          case Fail(reason: ExtensionResolutionFailure.extensionsNotFound):
            throw UsageException('None of the specified extensions were found.', usage);
          case Fail(reason: ExtensionResolutionFailure.nothingNamed):
            // Never auto-picked: unattended runs were required to name them.
            throw UsageException('No extensions named: pass --extensions or --sources.', usage);
        }
      },
      onConfirmMatches: interactive
          ? (pluginNames, manga, onSearch, onFetchDetails) => paused(
              (TerminalContext c) => MigrationDashboard().run(
                context: c,
                pluginNames: pluginNames,
                manga: manga,
                onSearch: onSearch,
                onFetchDetails: onFetchDetails,
              ),
            )
          : autoAcceptMatches,
      onRepositoryTrust: interactive
          ? (RepositoryTrustRequest request) => paused((TerminalContext c) => readTrustDecision(c, request))
          : null,
      onResolveChapters: interactive
          ? (ChapterAmbiguityRequest request) =>
                paused((TerminalContext c) => ChapterResolveScreen().run(context: c, request: request))
          : null,
      onAcceptPartial: interactive
          ? (ConversionReport report) => paused((TerminalContext c) => readAcceptPartial(c, report))
          : null,
      // Unattended runs accept a partial conversion only with --accept-partial.
      acceptPartial: acceptPartial,
    );

    try {
      await runZoned(
        () async {
          updateLoading('Reading backup file...');
          final Uint8List bytes = backupFile.readAsBytesSync();
          updateLoading('Importing ${resolvedInputFormat.alias} backup...');

          final journalStore = FileJournalStore(journalPath);
          if (options.fresh) await journalStore.clear();
          final job = ConversionJob(
            formats: formats,
            runtimes: runtimes,
            trustStore: PinnedTrustStore(
              FileTrustStore(p.join(userConfigDirectory(), 'trusted_repositories.json')),
              options.tachiPins,
            ),
            redact: redactor.redact,
            // The Tachi worker scope is closed with every plugin, in the
            // pipeline's finally; it starts only if a Tachi package loads.
            // Adopted first, so it closes last: after the workers and their
            // browser bridges (the owner closes in reverse order).
            onOwnerOpened: (ConversionOwner owner) async {
              if (browser != null) await owner.adopt(browser.dispose);
              await tachi.attach(owner);
            },
          );
          final session = ConversionSession(
            selection: selection,
            journalStore: journalStore,
            ratingPolicy: ratingPolicy,
            languagePolicy: languagePolicy,
            settingsFor: userSettings.provider,
            onResume: (int decisions) => Zone.root.print(
              'Resuming from journal $journalPath ($decisions manga decision(s)); use --fresh to start over.',
            ),
            onDecoded: (ConvertableBackup imported) {
              if (!verbose) return;
              print('[VERBOSE] All arguments: $arguments');
              print('Imported Backup Extension: $backupFileExtension');
              print('============ Imported Backup Data ============ ');
              imported.diagnostics.forEach(print);
              if (!interactive) print('[VERBOSE] Non-interactive mode: auto-accepting best matches');
            },
            onProgress: (int current, int total, String message) {
              if (verbose) print('[$current/$total] $message');
              if (interactive) {
                final progress = total > 0 ? ' [$current/$total]' : '';
                updateLoading('${redactor.redact(message)}$progress');
              }
            },
          );

          final outputFile = io.File(outputPath);
          final bool replacing = outputFile.existsSync();
          // The job validates the output and publishes it atomically (a
          // temporary sibling renamed into place); on any failure the input
          // and an existing destination file are left unchanged.
          final ConversionResult result = await job.run(
            ConversionRequest(
              input: bytes,
              inputName: p.basenameWithoutExtension(backupFile.uri.toString()),
              sourceFormat: resolvedInputFormat,
              targetFormat: outputFormat,
              repoUrls: repoUrls,
              sources: sourceIds,
              forceMigration: forceMigration,
            ),
            FileConversionOutput(outputPath),
            session,
          );
          _conversionReport = result.report;

          if (verbose) {
            print('============ Converted Backup Data ============ ');
            result.draft.backup.diagnostics.forEach(print);
            print('Converted Backup Size: ${result.draft.bytes.length}');
          }
          // Write outside zone — user-facing status messages
          if (replacing) Zone.root.print('Output file already existed; it was replaced.');
          Zone.root.print(
            'Converted backup written to ${outputFile.path}'
            '${result.partialAccepted ? ' (partial conversion accepted)' : ''}',
          );
        },
        zoneSpecification: ZoneSpecification(
          print: (self, parent, zone, line) {
            if (log.isMounted) {
              log.writeln(line);
            } else {
              parent.print(zone, redactor.redact(line));
            }
          },
        ),
      );
    } on InvalidConversionOutput catch (e) {
      _conversionReport = e.report;
      io.stderr.writeln(redactor.redact('Migration failed: $e'));
      io.exitCode = 1;
    } on PartialConversionDeclined catch (e) {
      _conversionReport = e.report;
      io.stderr.writeln(
        interactive
            ? 'Migration stopped: the partial conversion was declined; nothing was written.'
            : 'Migration stopped: the conversion is partial and nothing was written. '
                  'Review the report below; re-run with --accept-partial to accept it.',
      );
      io.exitCode = 1;
    } on MigrationException catch (e) {
      io.stderr.writeln(redactor.redact('Migration failed: $e'));
      io.exitCode = 1;
    } finally {
      spinner?.stop();
      loadingRegion?.clear();
      log.unmount();
      await logSink?.flush();
      await logSink?.close();
      if (logSink != null) {
        print('Logs written to $logPath');
      }
    }
  }
}
