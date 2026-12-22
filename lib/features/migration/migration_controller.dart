import 'dart:async';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:komaport/features/extensions/extension_library_store.dart';
import 'package:komaport/features/extensions/extensions_controller.dart';
import 'package:komaport/features/migration/migration_service.dart';
import 'package:komaport/features/settings/settings_controller.dart';
import 'package:komaport_core/komaport_core.dart';
import 'package:source_runtime/source_contracts.dart';

enum MigrationStage {
  empty,
  loaded,
  selectingExtensions,
  reviewingMatches,
  completed,
}

/// One source title paired with its auto-picked or user-overridden destination
/// match during review.
@immutable
final class ReviewMatchItem {
  const ReviewMatchItem({
    required this.sourceManga,
    this.selectedMatch,
    this.candidates = const <PluginSearchResult>[],
    this.searchFailures = const <PluginSearchFailure>[],
    this.skipped = false,
  });

  final SourceMangaData sourceManga;
  final PluginSearchResult? selectedMatch;
  final List<PluginSearchResult> candidates;
  final List<PluginSearchFailure> searchFailures;
  final bool skipped;

  ReviewMatchItem copyWith({
    PluginSearchResult? selectedMatch,
    bool clearMatch = false,
    List<PluginSearchResult>? candidates,
    List<PluginSearchFailure>? searchFailures,
    bool? skipped,
  }) => ReviewMatchItem(
    sourceManga: sourceManga,
    selectedMatch: clearMatch ? null : (selectedMatch ?? this.selectedMatch),
    candidates: candidates ?? this.candidates,
    searchFailures: searchFailures ?? this.searchFailures,
    skipped: skipped ?? this.skipped,
  );
}

@immutable
final class MigrationState {
  const MigrationState({
    this.stage = MigrationStage.empty,
    this.fileName,
    this.sourceBytes,
    this.sourceFormat,
    this.sourceBackup,
    this.targetFormat = const Aidoku(),
    this.availableCatalog = const <UnisourceCatalogEntry>[],
    this.reviewItems = const <ReviewMatchItem>[],
    this.activeSourceNames = const <String>[],
    this.outputBytes,
    this.report,
    this.progressMessage,
    this.progressFraction,
    this.errorMessage,
  });

  final MigrationStage stage;
  final String? fileName;
  final Uint8List? sourceBytes;
  final BackupFormat? sourceFormat;
  final ConvertableBackup? sourceBackup;
  final BackupFormat targetFormat;
  final List<UnisourceCatalogEntry> availableCatalog;
  final List<ReviewMatchItem> reviewItems;
  final List<String> activeSourceNames;
  final Uint8List? outputBytes;
  final ConversionReport? report;
  final String? progressMessage;
  final double? progressFraction;
  final String? errorMessage;

  List<SourceMangaData> get libraryEntries => sourceBackup?.sourceMangaDataEntries ?? const <SourceMangaData>[];

  Set<String> get backupSourceIds => <String>{
    for (final SourceMangaData m in libraryEntries)
      if (m.sourceId != null && m.sourceId!.isNotEmpty) m.sourceId!,
  };

  SourceEcosystem get targetEcosystem => switch (targetFormat) {
    Aidoku() => SourceEcosystem.aidoku,
    Paperback() => SourceEcosystem.paperback,
    _ => SourceEcosystem.tachi,
  };

  bool get isBusy => progressMessage != null;

  int get matchedCount => reviewItems.where((ReviewMatchItem i) => !i.skipped && i.selectedMatch != null).length;

  int get skippedCount => reviewItems.where((ReviewMatchItem i) => i.skipped).length;

  int get unmatchedCount => reviewItems.where((ReviewMatchItem i) => !i.skipped && i.selectedMatch == null).length;

  MigrationState copyWith({
    MigrationStage? stage,
    String? fileName,
    Uint8List? sourceBytes,
    BackupFormat? sourceFormat,
    ConvertableBackup? sourceBackup,
    BackupFormat? targetFormat,
    List<UnisourceCatalogEntry>? availableCatalog,
    List<ReviewMatchItem>? reviewItems,
    List<String>? activeSourceNames,
    Uint8List? outputBytes,
    ConversionReport? report,
    String? progressMessage,
    bool clearProgress = false,
    double? progressFraction,
    String? errorMessage,
    bool clearError = false,
  }) => MigrationState(
    stage: stage ?? this.stage,
    fileName: fileName ?? this.fileName,
    sourceBytes: sourceBytes ?? this.sourceBytes,
    sourceFormat: sourceFormat ?? this.sourceFormat,
    sourceBackup: sourceBackup ?? this.sourceBackup,
    targetFormat: targetFormat ?? this.targetFormat,
    availableCatalog: availableCatalog ?? this.availableCatalog,
    reviewItems: reviewItems ?? this.reviewItems,
    activeSourceNames: activeSourceNames ?? this.activeSourceNames,
    outputBytes: outputBytes ?? this.outputBytes,
    report: report ?? this.report,
    progressMessage: clearProgress ? null : (progressMessage ?? this.progressMessage),
    progressFraction: clearProgress ? null : (progressFraction ?? this.progressFraction),
    errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
  );
}

final NotifierProvider<MigrationController, MigrationState> migrationControllerProvider =
    NotifierProvider<MigrationController, MigrationState>(MigrationController.new);

final class MigrationController extends Notifier<MigrationState> {
  Completer<List<UnisourceCatalogEntry>>? _extensionPickCompleter;
  Completer<List<MangaMatchConfirmation>>? _matchConfirmCompleter;
  Stream<PluginSearchEvent> Function(String query)? _liveSearch;

  @override
  MigrationState build() => const MigrationState();

  /// Opens a backup file using the native system file picker.
  Future<void> pickBackupFile() async {
    const typeGroup = XTypeGroup(
      label: 'Manga Backups',
      extensions: <String>['aib', 'pas4', 'tachibk', 'proto.gz', 'tmb', 'backup', 'zip'],
    );
    final XFile? file = await openFile(acceptedTypeGroups: const <XTypeGroup>[typeGroup]);
    if (file == null) return;
    final Uint8List bytes = await file.readAsBytes();
    await loadBackupBytes(fileName: file.name, bytes: bytes);
  }

  /// Loads and decodes backup [bytes] directly (also used by widget tests).
  Future<void> loadBackupBytes({
    required String fileName,
    required Uint8List bytes,
    BackupFormat? formatOverride,
  }) async {
    final MigrationService service = ref.read(migrationServiceProvider);
    final BackupFormat? detected = formatOverride ?? service.detectFormat(fileName);
    if (detected == null) {
      state = state.copyWith(errorMessage: 'Unrecognized backup extension for "$fileName".');
      return;
    }
    state = state.copyWith(progressMessage: 'Reading $fileName…', clearError: true);
    try {
      final ConvertableBackup decoded = await service.decode(detected, bytes, name: fileName);
      final BackupFormat defaultTarget = switch (detected) {
        Aidoku() => const Mihon(),
        Paperback() => const Aidoku(),
        _ => const Aidoku(),
      };
      state = MigrationState(
        stage: MigrationStage.loaded,
        fileName: fileName,
        sourceBytes: bytes,
        sourceFormat: detected,
        sourceBackup: decoded,
        targetFormat: defaultTarget,
      );
    } on Object catch (e) {
      state = state.copyWith(clearProgress: true, errorMessage: 'Could not read backup: $e');
    }
  }

  void setTargetFormat(BackupFormat target) {
    state = state.copyWith(targetFormat: target, clearError: true);
  }

  /// Starts a conversion: runs direct conversion immediately if supported, or
  /// opens the interactive extension selection + match review flow.
  Future<void> beginMigration() async {
    final Uint8List? bytes = state.sourceBytes;
    final BackupFormat? sourceFormat = state.sourceFormat;
    if (bytes == null || sourceFormat == null) return;

    final MigrationService service = ref.read(migrationServiceProvider);
    final ExtensionLibraryState library = ref.read(extensionsControllerProvider);
    final AppSettings settings = ref.read(settingsControllerProvider);
    final SourceEcosystem targetEco = state.targetEcosystem;

    final SourceFailure? unavailable = service.unavailable(sourceFormat, state.targetFormat);
    if (unavailable != null) {
      state = state.copyWith(errorMessage: unavailable.message);
      return;
    }

    final List<String> repoUrls = library.repositoriesFor(targetEco);
    final needsSources = determineStrategy(sourceFormat, state.targetFormat) is! DirectConversion;
    if (needsSources && repoUrls.isEmpty) {
      state = state.copyWith(
        errorMessage: 'Add at least one ${targetEco.name} repository in Repositories before migrating.',
      );
      return;
    }

    state = state.copyWith(progressMessage: 'Starting migration…', clearError: true);
    final output = _MemoryOutput();
    final ConversionJob job = service.createJob();

    final selection = CallbackSelectionPort(
      onSelectSources: (SourceSelectionRequest request) async {
        final completer = Completer<List<UnisourceCatalogEntry>>();
        _extensionPickCompleter = completer;
        state = state.copyWith(
          stage: MigrationStage.selectingExtensions,
          availableCatalog: request.available,
          clearProgress: true,
        );
        return completer.future;
      },
      onRepositoryTrust: (RepositoryTrustRequest request) async => TrustDecision.trustAndRemember,
      onConfirmMatches:
          (
            List<String> pluginNames,
            List<SourceMangaData> manga,
            Stream<PluginSearchEvent> Function(String query) onSearch,
            FetchDetails onFetchDetails,
          ) async {
            _liveSearch = onSearch;
            state = state.copyWith(
              progressMessage: 'Searching ${pluginNames.length} extension(s) for ${manga.length} title(s)…',
              progressFraction: 0,
            );
            final items = <ReviewMatchItem>[];
            for (final (int idx, SourceMangaData m) in manga.indexed) {
              state = state.copyWith(
                progressMessage: 'Matching ${idx + 1} of ${manga.length}: ${m.details.title}',
                progressFraction: (idx + 1) / manga.length,
              );
              final candidates = <PluginSearchResult>[];
              final failures = <PluginSearchFailure>[];
              await for (final PluginSearchEvent event in onSearch(m.details.title)) {
                switch (event) {
                  case PluginSearchResults(:final List<PluginSearchResult> results):
                    candidates.addAll(results);
                  case PluginSearchError(:final PluginSearchFailure failure):
                    failures.add(failure);
                  case PluginSearchStarted():
                    break;
                }
              }
              final PluginSearchResult? best = _pickBestCandidate(m.details.title, candidates);
              items.add(
                ReviewMatchItem(
                  sourceManga: m,
                  selectedMatch: best,
                  candidates: candidates,
                  searchFailures: failures,
                ),
              );
            }

            final completer = Completer<List<MangaMatchConfirmation>>();
            _matchConfirmCompleter = completer;
            state = state.copyWith(
              stage: MigrationStage.reviewingMatches,
              activeSourceNames: pluginNames,
              reviewItems: items,
              clearProgress: true,
            );
            return completer.future;
          },
      acceptPartial: true,
    );

    try {
      final ConversionResult result = await job.run(
        ConversionRequest(
          input: bytes,
          inputName: state.fileName,
          sourceFormat: sourceFormat,
          targetFormat: state.targetFormat,
          repoUrls: repoUrls,
        ),
        output,
        ConversionSession(
          selection: selection,
          ratingPolicy: SourceRatingPolicy(adultContentConfirmed: settings.adultContentConfirmed),
          onProgress: (int current, int total, String message) {
            state = state.copyWith(
              progressMessage: message,
              progressFraction: total > 0 ? current / total : null,
            );
          },
        ),
      );
      _liveSearch = null;
      state = state.copyWith(
        stage: MigrationStage.completed,
        outputBytes: output.bytes,
        report: result.report,
        clearProgress: true,
      );
    } on Object catch (e) {
      _liveSearch = null;
      _extensionPickCompleter = null;
      _matchConfirmCompleter = null;
      state = state.copyWith(
        stage: MigrationStage.loaded,
        clearProgress: true,
        errorMessage: '$e',
      );
    }
  }

  /// Submits the user's selected installed extensions for this migration.
  void confirmSelectedExtensions(List<UnisourceCatalogEntry> entries) {
    final Completer<List<UnisourceCatalogEntry>>? completer = _extensionPickCompleter;
    if (completer == null || completer.isCompleted) return;
    _extensionPickCompleter = null;
    state = state.copyWith(progressMessage: 'Loading ${entries.length} extension(s)…');
    completer.complete(entries);
  }

  /// Live-searches across the active destination extensions for match overrides.
  Future<List<PluginSearchResult>> searchOverride(String query) async {
    final Stream<PluginSearchEvent> Function(String query)? search = _liveSearch;
    if (search == null || query.trim().isEmpty) return const <PluginSearchResult>[];
    final hits = <PluginSearchResult>[];
    await for (final PluginSearchEvent event in search(query.trim())) {
      if (event is PluginSearchResults) hits.addAll(event.results);
    }
    return hits;
  }

  void overrideMatch(int index, PluginSearchResult chosen) {
    if (index < 0 || index >= state.reviewItems.length) return;
    final next = List<ReviewMatchItem>.of(state.reviewItems);
    next[index] = next[index].copyWith(selectedMatch: chosen, skipped: false);
    state = state.copyWith(reviewItems: next);
  }

  void toggleSkip(int index) {
    if (index < 0 || index >= state.reviewItems.length) return;
    final next = List<ReviewMatchItem>.of(state.reviewItems);
    next[index] = next[index].copyWith(skipped: !next[index].skipped);
    state = state.copyWith(reviewItems: next);
  }

  /// Finalizes reviewed matches and builds the validated output backup.
  void confirmMatches() {
    final Completer<List<MangaMatchConfirmation>>? completer = _matchConfirmCompleter;
    if (completer == null || completer.isCompleted) return;
    _matchConfirmCompleter = null;
    state = state.copyWith(progressMessage: 'Fetching chapters and building backup…');
    completer.complete(<MangaMatchConfirmation>[
      for (final ReviewMatchItem item in state.reviewItems)
        MangaMatchConfirmation(
          sourceManga: item.sourceManga,
          confirmedMatch: item.skipped ? null : item.selectedMatch,
          excluded: item.skipped,
          searchFailures: item.searchFailures,
        ),
    ]);
  }

  /// Cancels any pending interactive stage and returns cleanly to the loaded backup.
  void cancelActiveStage() {
    if (_extensionPickCompleter != null && !_extensionPickCompleter!.isCompleted) {
      _extensionPickCompleter!.completeError(const MigrationException('Migration cancelled'));
    }
    if (_matchConfirmCompleter != null && !_matchConfirmCompleter!.isCompleted) {
      _matchConfirmCompleter!.completeError(const MigrationException('Migration cancelled'));
    }
    _extensionPickCompleter = null;
    _matchConfirmCompleter = null;
    _liveSearch = null;
    state = state.copyWith(
      stage: state.sourceBackup != null ? MigrationStage.loaded : MigrationStage.empty,
      clearProgress: true,
      clearError: true,
    );
  }

  /// Saves the generated backup bytes to disk via the native Save dialog.
  Future<bool> saveOutputBackup() async {
    final Uint8List? bytes = state.outputBytes;
    if (bytes == null) return false;
    final String ext = switch (state.targetFormat) {
      Aidoku() => 'aib',
      Paperback() => 'pas4',
      Tachimanga() => 'tmb',
      _ => 'tachibk',
    };
    final FileSaveLocation? location = await getSaveLocation(suggestedName: 'komaport_converted.$ext');
    if (location == null) return false;
    final xfile = XFile.fromData(bytes, mimeType: 'application/octet-stream', name: 'komaport_converted.$ext');
    await xfile.saveTo(location.path);
    return true;
  }

  void reset() {
    cancelActiveStage();
    state = const MigrationState();
  }

  static PluginSearchResult? _pickBestCandidate(String title, List<PluginSearchResult> candidates) {
    if (candidates.isEmpty) return null;
    final String needle = title.trim().toLowerCase();
    for (final hit in candidates) {
      if (hit.title.trim().toLowerCase() == needle) return hit;
    }
    return candidates.first;
  }
}

final class _MemoryOutput implements ConversionOutput {
  Uint8List? bytes;

  @override
  Future<void> publish(Uint8List data) async {
    bytes = Uint8List.fromList(data);
  }
}
