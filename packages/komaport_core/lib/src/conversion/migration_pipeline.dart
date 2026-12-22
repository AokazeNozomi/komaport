import 'dart:async';
import 'dart:typed_data';

import 'package:komaport_core/src/common/convertable.dart';
import 'package:komaport_core/src/conversion/backup_format.dart';
import 'package:komaport_core/src/conversion/conversion_owner.dart';
import 'package:komaport_core/src/conversion/conversion_plan.dart';
import 'package:komaport_core/src/conversion/conversion_report.dart';
import 'package:komaport_core/src/conversion/conversion_session.dart';
import 'package:komaport_core/src/conversion/details_outcome.dart';
import 'package:komaport_core/src/conversion/format_registry.dart';
import 'package:komaport_core/src/conversion/match_confirmation.dart';
import 'package:komaport_core/src/conversion/migration_journal_session.dart';
import 'package:komaport_core/src/conversion/repository_trust.dart';
import 'package:komaport_core/src/conversion/search_events.dart';
import 'package:komaport_core/src/conversion/selection_port.dart';
import 'package:komaport_core/src/conversion/source_language_policy.dart';
import 'package:komaport_core/src/conversion/source_manga_data.dart';
import 'package:komaport_core/src/conversion/source_models.dart';
import 'package:komaport_core/src/conversion/source_rating_policy.dart';
import 'package:komaport_core/src/conversion/stable_keys.dart';
import 'package:komaport_core/src/conversion/target_backup_builder.dart';
import 'package:komaport_core/src/exceptions/migration_exception.dart';
import 'package:komaport_core/src/reconciliation/chapter_decisions.dart';
import 'package:source_runtime/source_contracts.dart';

/// A built and structurally validated destination document, its exact
/// serialized [bytes], and its complete accounting.
final class ConversionDraft {
  const ConversionDraft({
    required this.backup,
    required this.bytes,
    required this.report,
    this.plans = const <MangaConversionPlan>[],
    this.partialAccepted = false,
  });

  final ConvertableBackup backup;
  final Uint8List bytes;
  final ConversionReport report;
  final List<MangaConversionPlan> plans;
  final bool partialAccepted;
}

class InvalidConversionOutput extends MigrationException {
  InvalidConversionOutput(this.format, this.problems, this.report)
    : super(
        'The $format output failed structural validation; nothing was written: '
        '${problems.take(5).join('; ')}${problems.length > 5 ? ' (+${problems.length - 5} more)' : ''}',
      );

  final BackupFormat format;
  final List<String> problems;
  final ConversionReport report;
}

class DestinationUnavailable extends MigrationException {
  DestinationUnavailable(this.failure) : super(failure.message);

  final SourceFailure failure;
}

class PartialConversionDeclined extends MigrationException {
  PartialConversionDeclined(this.report) : super('The conversion is partial and was not accepted; nothing was written');

  final ConversionReport report;
}

sealed class ConversionRoute {
  const ConversionRoute();
}

final class DirectRoute extends ConversionRoute {
  const DirectRoute(this.convert);

  final DirectConverter convert;
}

final class MigrationRoute extends ConversionRoute {
  const MigrationRoute({required this.writer, required this.createLoader});

  final TargetBackupBuilder writer;
  final UnisourceLoader Function(RepositoryTrustGate gate) createLoader;
}

/// Runs one decided [ConversionRoute]: direct conversion for formats that
/// need no sources, or migration through [UnisourceLoader] / [UnisourceSession]
/// with complete loss accounting.
class MigrationPipeline {
  MigrationPipeline({
    required this.session,
    this.repoUrls = const <String>[],
    this.explicitSources = const <String>{},
    FormatRegistry? formats,
    TrustStore? trustStore,
    this.redact = _identity,
    this.onOwnerOpened,
  }) : trustStore = trustStore ?? InMemoryTrustStore(),
       formats = formats ?? FormatRegistry.portable();

  final ConversionSession session;
  final List<String> repoUrls;
  final Set<String> explicitSources;
  final FormatRegistry formats;
  final FutureOr<void> Function(ConversionOwner owner)? onOwnerOpened;
  final TrustStore trustStore;
  final String Function(String text) redact;

  SelectionPort get _selection => session.selection;

  static String _identity(String s) => s;

  Future<ConversionDraft> execute(
    ConversionRoute route, {
    required ConvertableBackup sourceBackup,
    required BackupFormat sourceFormat,
    required BackupFormat targetFormat,
    String? inputIdentity,
  }) => switch (route) {
    DirectRoute(:final DirectConverter convert) => _directConvert(convert, sourceBackup, targetFormat),
    MigrationRoute(
      :final TargetBackupBuilder writer,
      :final UnisourceLoader Function(RepositoryTrustGate) createLoader,
    ) =>
      _runMigration(writer, createLoader, sourceBackup, sourceFormat, targetFormat, inputIdentity),
  };

  Future<ConversionDraft> _directConvert(
    DirectConverter convert,
    ConvertableBackup sourceBackup,
    BackupFormat targetFormat,
  ) async {
    final report = ConversionReport();
    final List<SourceMangaData> manga = sourceBackup.sourceMangaDataEntries;
    for (final m in manga) {
      final String title = m.details.title;
      report.add(RecordKind.manga, RecordDisposition.transferred, title, title);
      for (final SourceChapter c in m.chapters.where((SourceChapter c) => c.hasReadingState)) {
        report.add(RecordKind.chapterState, RecordDisposition.transferred, title, chapterLabel(c));
      }
      for (final SourceTrackingEntry t in m.tracking) {
        report.add(RecordKind.tracking, RecordDisposition.transferred, title, trackingLabel(t));
      }
    }
    for (final ExtractionLoss loss in sourceBackup.extractionLosses) {
      report.add(RecordKind.manga, RecordDisposition.unresolved, loss.subject, loss.subject, reason: loss.reason);
    }
    final ConvertableBackup backup = convert(sourceBackup, targetFormat, report);
    final Uint8List bytes = await backup.toData();
    final BackupDecoder? decode = formats.codecFor(targetFormat);
    final problems = <String>[];
    if (decode == null) {
      problems.add('no codec is registered to re-read $targetFormat');
    } else {
      try {
        final int written = (await decode(bytes)).sourceMangaDataEntries.length;
        if (written != manga.length) problems.add('$written of ${manga.length} manga were written');
      } on Object catch (e) {
        problems.add('the written backup does not decode: $e');
      }
    }
    if (problems.isNotEmpty) throw InvalidConversionOutput(targetFormat, problems, report);
    if (report.isPartial && !await _selection.acceptPartialConversion(report)) throw PartialConversionDeclined(report);
    return ConversionDraft(backup: backup, bytes: bytes, report: report, partialAccepted: report.isPartial);
  }

  Future<ConversionDraft> _runMigration(
    TargetBackupBuilder writer,
    UnisourceLoader Function(RepositoryTrustGate gate) createLoader,
    ConvertableBackup sourceBackup,
    BackupFormat sourceFormat,
    BackupFormat targetFormat,
    String? inputIdentity,
  ) async {
    final owner = ConversionOwner();
    try {
      await onOwnerOpened?.call(owner);
      final MigrationJournalSession journal = await MigrationJournalSession.open(
        session.journalStore,
        inputIdentity: inputIdentity,
        sourceFormat: sourceFormat.alias,
        targetFormat: targetFormat.alias,
      );
      if (journal.resumedDecisions > 0) session.onResume?.call(journal.resumedDecisions);
      return await _migrate(writer, createLoader, owner, journal, sourceBackup, sourceFormat, targetFormat);
    } finally {
      await owner.close();
    }
  }

  Future<ConversionDraft> _migrate(
    TargetBackupBuilder writer,
    UnisourceLoader Function(RepositoryTrustGate gate) createLoader,
    ConversionOwner owner,
    MigrationJournalSession journal,
    ConvertableBackup sourceBackup,
    BackupFormat sourceFormat,
    BackupFormat targetFormat,
  ) async {
    final report = ConversionReport();
    final SelectionPort selection = _selection;
    final void Function(int current, int total, String message) onProgress = session.onProgress;
    final SourceRatingPolicy ratingPolicy = session.ratingPolicy;
    final gate = RepositoryTrustGate(store: trustStore, decide: selection.decideRepositoryTrust);
    final UnisourceLoader loader = createLoader(gate);

    onProgress(0, 0, 'Fetching extension catalogs...');
    final List<UnisourceCatalogEntry> availableExtensions = await loader.fetchCatalogs(
      repoUrls,
      onWarning: (String msg) => onProgress(0, 0, 'Warning: ${redact(msg)}'),
    );
    report.decisions.addAll(gate.decisions);
    if (availableExtensions.isEmpty && repoUrls.isNotEmpty) {
      throw MigrationException(
        'No extensions found from provided repos'
        '${gate.decisions.isEmpty ? '' : ' (${gate.decisions.map(redact).join('; ')})'}',
      );
    }

    final ({int hidden, List<UnisourceCatalogEntry> visible}) rated = ratingPolicy.apply(availableExtensions);
    final List<SourceMangaData> mangaList = sourceBackup.sourceMangaDataEntries;
    final SourceLanguagePolicy languages = explicitSources.isNotEmpty
        ? const SourceLanguagePolicy.any()
        : session.languagePolicy ?? SourceLanguagePolicy.inferredFrom(mangaList);
    report.notes.add(
      explicitSources.isNotEmpty
          ? 'Exactly the named sources were searched (${(explicitSources.toList()..sort()).join(', ')}); '
                'no language narrowing'
          : languages.describe(),
    );

    final List<UnisourceCatalogEntry> selected = (await selection.selectSources(
      SourceSelectionRequest(
        available: rated.visible,
        hiddenByRating: rated.hidden,
        languages: languages.languages,
        explicitSources: explicitSources,
        previousSelection: journal.previousSelection(rated.visible),
      ),
    )).where((UnisourceCatalogEntry e) => ratingPolicy.allows(e.contentRating)).toList();
    if (selected.isEmpty) throw const MigrationException('No extensions selected');
    await journal.recordSelection(selected);

    onProgress(0, selected.length, 'Loading extensions...');
    final loadFailures = <ExtensionLoadFailure>[];
    final List<UnisourceSession> loaded = await loader.loadExtensions(
      selected,
      onProgress: onProgress,
      onFailure: loadFailures.add,
    );
    for (final sessionItem in loaded) {
      await owner.adopt(sessionItem.close);
    }
    final List<UnisourceSession> sessions = _sourcesToSearch(loaded, languages, report);
    for (final f in loadFailures) {
      report.failures.add(SourceFailureRecord.fromFailure(FailureStage.load, f.extensionId, f.failure, redact: redact));
    }
    if (explicitSources.isNotEmpty) {
      final Set<String> missing = explicitSources.difference(<String>{for (final s in sessions) s.identity.sourceId});
      if (missing.isNotEmpty) {
        throw MigrationException(
          'Named source(s) ${(missing.toList()..sort()).join(', ')} did not load from the selected extensions',
        );
      }
    }
    if (sessions.isEmpty) {
      throw MigrationException(
        'No extensions loaded successfully'
        '${loadFailures.isEmpty ? '' : ': ${loadFailures.map((ExtensionLoadFailure f) => '${f.extensionId} ${redact(f.failure.toString())}').join('; ')}'}',
      );
    }
    await journal.recordSessions(sessions);

    final List<String> keys = stableMangaKeys(mangaList);
    for (final ExtractionLoss loss in sourceBackup.extractionLosses) {
      report.add(RecordKind.manga, RecordDisposition.unresolved, loss.subject, loss.subject, reason: loss.reason);
    }

    UnisourceSession? sessionFor(NativeMangaRef ref) => sessions
        .where((UnisourceSession s) => s.identity == ref.source && s.settingsRevision == ref.settingsRevision)
        .firstOrNull;

    Future<DetailsOutcome> fetchDetails(NativeMangaRef ref) async {
      final UnisourceSession? active = sessionFor(ref);
      if (active == null) {
        return DetailsFailed(StaleReferenceFailure('No loaded source matches ${ref.source} at this settings revision'));
      }
      try {
        return DetailsOutcome.fromItemSnapshot(await active.fetchItem(ItemRef.fromNativeMangaRef(ref)));
      } on Object catch (e) {
        return DetailsFailed(SourceErrorFailure('$e'));
      }
    }

    final confirmations = List<MangaMatchConfirmation?>.filled(mangaList.length, null);
    for (final (int i, SourceMangaData m) in mangaList.indexed) {
      confirmations[i] = await journal.rehydrate(keys[i], m, (NativeMangaRef ref) => sessionFor(ref) != null);
    }

    final pending = <int>[
      for (final (int i, MangaMatchConfirmation? c) in confirmations.indexed)
        if (c == null) i,
    ];
    if (pending.isNotEmpty) {
      final pendingManga = <SourceMangaData>[for (final i in pending) mangaList[i]];
      final List<MangaMatchConfirmation> decided = await selection.confirmMatches(
        sessions.map((UnisourceSession s) => s.displayName).toList(),
        pendingManga,
        (String query) => _streamSearch(query, sessions),
        fetchDetails,
      );
      for (final (int n, int i) in pending.indexed) {
        final MangaMatchConfirmation c =
            decided.where((MangaMatchConfirmation d) => identical(d.sourceManga, mangaList[i])).firstOrNull ??
            (n < decided.length && decided.length == pending.length
                ? decided[n]
                : MangaMatchConfirmation(sourceManga: mangaList[i]));
        confirmations[i] = c;
        await journal.recordConfirmation(keys[i], c, redact);
      }
    }

    await Future.wait(<Future<void>>[
      for (final (int i, MangaMatchConfirmation? c) in confirmations.indexed)
        if (c != null && !c.excluded && c.confirmedMatch != null && c.destination == null)
          () async {
            final DetailsOutcome outcome =
                c.confirmedMatch!.fetchedOutcome ?? await fetchDetails(c.confirmedMatch!.ref);
            switch (outcome) {
              case DetailsFailed(:final SourceFailure failure):
                final SourceFailure redacted = redactFailure(failure, redact);
                confirmations[i] = c.withDetailsFailure(redacted);
                report.failures.add(
                  SourceFailureRecord.fromFailure(
                    FailureStage.details,
                    c.confirmedMatch!.pluginSourceId,
                    redacted,
                    manga: c.sourceManga.details.title,
                  ),
                );
              case DetailsFetched(:final FetchedManga manga) || DetailsEmpty(:final FetchedManga manga):
                confirmations[i] = c.withDestination(manga);
                await journal.recordSnapshot(keys[i], manga);
            }
          }(),
    ]);

    for (final c in confirmations) {
      for (final PluginSearchFailure f in c?.searchFailures ?? const <PluginSearchFailure>[]) {
        report.failures.add(
          SourceFailureRecord.fromFailure(
            FailureStage.search,
            f.pluginName ?? f.pluginId,
            f.failure,
            manga: c!.sourceManga.details.title,
            redact: redact,
          ),
        );
      }
    }

    final plans = <MangaConversionPlan>[];
    for (final (int i, MangaMatchConfirmation? c) in confirmations.indexed) {
      final String key = keys[i];
      List<ChapterDecision> decisions = journal.chapterDecisions(key);
      MangaConversionPlan plan = planConversion(c!, decisions: decisions);
      if (plan.isBuildable && plan.reconciliation.unresolved.isNotEmpty) {
        final List<ChapterDecision> added = await selection.resolveChapters(
          ChapterAmbiguityRequest(
            mangaKey: key,
            mangaTitle: c.sourceManga.details.title,
            unresolved: plan.reconciliation.unresolved,
            destinationChapters: c.targetChapters,
          ),
        );
        if (added.isNotEmpty) {
          decisions = <ChapterDecision>[...decisions, ...added];
          plan = planConversion(c, decisions: decisions);
          await journal.recordChapterDecisions(key, decisions);
        }
      }
      for (final ChapterDecision d in plan.decisions) {
        report.decisions.add(_describeDecision(c, d));
      }
      plans.add(plan);
    }

    final ConvertableBackup backup = writer.build(plans, sourceFormatAlias: sourceFormat.alias, report: report);
    final Uint8List bytes = await backup.toData();
    final List<String> problems = writer.validate(bytes, plans);
    if (problems.isNotEmpty) throw InvalidConversionOutput(targetFormat, problems, report);

    var partialAccepted = false;
    if (report.isPartial) {
      if (journal.acceptedDigest == report.digest) {
        partialAccepted = true;
      } else {
        partialAccepted = await selection.acceptPartialConversion(report);
        if (!partialAccepted) throw PartialConversionDeclined(report);
        await journal.recordAcceptance(report.digest);
      }
      report.decisions.add('Partial conversion accepted');
    }
    return ConversionDraft(
      backup: backup,
      bytes: bytes,
      report: report,
      plans: plans,
      partialAccepted: partialAccepted,
    );
  }

  List<UnisourceSession> _sourcesToSearch(
    List<UnisourceSession> loaded,
    SourceLanguagePolicy languages,
    ConversionReport report,
  ) {
    if (explicitSources.isNotEmpty) {
      return loaded.where((UnisourceSession s) => explicitSources.contains(s.identity.sourceId)).toList();
    }
    final byPackage = <String, List<UnisourceSession>>{};
    for (final s in loaded) {
      (byPackage['${s.identity.ecosystem}|${s.identity.packageId}'] ??= <UnisourceSession>[]).add(s);
    }
    final kept = <UnisourceSession>[];
    final skipped = <UnisourceSession>[];
    for (final List<UnisourceSession> package in byPackage.values) {
      final List<UnisourceSession> matching = package
          .where((UnisourceSession s) => languages.allowsLanguage(s.language))
          .toList();
      if (matching.isEmpty) {
        kept.addAll(package);
        report.notes.add(
          '${package.first.identity.packageId} has no source in the searched languages; all of its '
          '${package.length} source(s) were searched because it was picked',
        );
      } else {
        kept.addAll(matching);
        skipped.addAll(package.where((UnisourceSession s) => !matching.contains(s)));
      }
    }
    if (skipped.isNotEmpty) {
      report.notes.add(
        '${skipped.length} source(s) of other languages in the picked extensions were not searched '
        '(${skipped.map((UnisourceSession s) => s.displayName).take(8).join(', ')}${skipped.length > 8 ? ', …' : ''})',
      );
    }
    return loaded.where(kept.contains).toList();
  }

  static String _describeDecision(MangaMatchConfirmation c, ChapterDecision d) {
    final String title = c.sourceManga.details.title;
    if (d.isExclusion) return '$title: excluded source chapter ${d.sourceChapterKey}';
    final PluginChapter? dest = c.targetChapters
        .where((PluginChapter p) => p.chapterId == d.destinationChapterId)
        .firstOrNull;
    return '$title: source chapter ${d.sourceChapterKey} → destination "${dest?.title ?? d.destinationChapterId}"';
  }

  Stream<PluginSearchEvent> _streamSearch(String query, List<UnisourceSession> sessions) {
    final controller = StreamController<PluginSearchEvent>();
    var cancelled = false;
    controller.onCancel = () {
      cancelled = true;
    };
    int remaining = sessions.length;
    if (remaining == 0) {
      controller.close();
      return controller.stream;
    }
    void emit(PluginSearchEvent event) {
      if (!cancelled && !controller.isClosed) controller.add(event);
    }

    PluginSearchError failed(UnisourceSession s, SourceFailure failure) => PluginSearchError(
      failure: PluginSearchFailure(
        pluginId: s.identity.sourceId,
        pluginName: s.displayName,
        failure: redactFailure(failure, redact),
      ),
    );

    for (final s in sessions) {
      controller.add(PluginSearchStarted(pluginId: s.identity.sourceId, pluginName: s.displayName));
      Future<SourceOutcome<SearchPage>>(() => s.search(SearchRequest(query: query)))
          .then(
            (SourceOutcome<SearchPage> outcome) {
              switch (outcome) {
                case SourceSuccess<SearchPage>(:final SearchPage value):
                  emit(
                    PluginSearchResults(
                      pluginId: s.identity.sourceId,
                      pluginName: s.displayName,
                      results: <PluginSearchResult>[
                        for (final SearchHit hit in value.hits)
                          PluginSearchResult(
                            ref: hit.ref,
                            pluginSourceName: s.displayName,
                            title: hit.title,
                            coverUrl: hit.coverUrl,
                            authors: hit.authors,
                          ),
                      ],
                    ),
                  );
                  if (value.warnings.isNotEmpty) {
                    emit(
                      failed(
                        s,
                        SourceErrorFailure('${value.warnings.length} host error(s): ${value.warnings.join('; ')}'),
                      ),
                    );
                  }
                case SourceFailed<SearchPage>(:final SourceFailure failure):
                  emit(failed(s, failure));
              }
            },
            onError: (Object e) => emit(failed(s, SourceErrorFailure('$e'))),
          )
          .whenComplete(() {
            remaining--;
            if (remaining == 0 && !controller.isClosed) controller.close();
          });
    }
    return controller.stream;
  }
}
