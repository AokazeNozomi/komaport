import 'dart:async';

import 'package:komaport_core/src/conversion/conversion_journal.dart';
import 'package:komaport_core/src/conversion/conversion_report.dart';
import 'package:komaport_core/src/conversion/details_outcome.dart';
import 'package:komaport_core/src/conversion/match_confirmation.dart';
import 'package:komaport_core/src/conversion/source_manga_data.dart';
import 'package:komaport_core/src/conversion/source_models.dart';
import 'package:komaport_core/src/reconciliation/chapter_decisions.dart';
import 'package:source_runtime/source_contracts.dart';

/// Serialized journal persistence for one migration run.
final class MigrationJournalSession {
  MigrationJournalSession._(this._store, this._journal);

  static Future<MigrationJournalSession> open(
    JournalStore? store, {
    required String? inputIdentity,
    required String sourceFormat,
    required String targetFormat,
  }) async {
    if (store == null || inputIdentity == null) return MigrationJournalSession._(null, null);
    ConversionJournal? existing;
    try {
      final Map<String, Object?>? json = await store.read();
      if (json != null) existing = ConversionJournal.fromJson(json);
    } on Object {
      existing = null;
    }
    final bool resumable =
        existing != null &&
        existing.matches(inputIdentity: inputIdentity, sourceFormat: sourceFormat, targetFormat: targetFormat);
    return MigrationJournalSession._(
      store,
      resumable
          ? existing
          : ConversionJournal(inputIdentity: inputIdentity, sourceFormat: sourceFormat, targetFormat: targetFormat),
    ).._resumed = resumable ? existing.confirmations.length : 0;
  }

  final JournalStore? _store;
  final ConversionJournal? _journal;
  Future<void> _writes = Future<void>.value();

  String? get acceptedDigest => _journal?.acceptedReportDigest;
  int get resumedDecisions => _resumed;
  int _resumed = 0;

  Future<void> _persist() {
    final JournalStore? store = _store;
    final ConversionJournal? journal = _journal;
    if (store == null || journal == null) return Future<void>.value();
    return _writes = _writes.then((_) => store.write(journal.toJson()));
  }

  List<UnisourceCatalogEntry> previousSelection(List<UnisourceCatalogEntry> visible) => <UnisourceCatalogEntry>[
    for (final JournaledSource s in _journal?.sources ?? const <JournaledSource>[])
      ?visible.where((UnisourceCatalogEntry v) => v.id == s.extensionId && v.cacheKey == s.cacheKey).firstOrNull,
  ];

  Future<void> recordSelection(List<UnisourceCatalogEntry> selected) {
    final ConversionJournal? j = _journal;
    if (j == null) return Future<void>.value();
    j.sources
      ..clear()
      ..addAll(<JournaledSource>[
        for (final UnisourceCatalogEntry e in selected) JournaledSource(extensionId: e.id, cacheKey: e.cacheKey),
      ]);
    return _persist();
  }

  Future<void> recordSessions(List<UnisourceSession> sessions) {
    final ConversionJournal? j = _journal;
    if (j == null) return Future<void>.value();
    j.sessions
      ..clear()
      ..addAll(<JournaledSession>[
        for (final UnisourceSession s in sessions)
          JournaledSession(identity: s.identity, settingsRevision: s.settingsRevision),
      ]);
    return _persist();
  }

  Future<MangaMatchConfirmation?> rehydrate(
    String key,
    SourceMangaData manga,
    bool Function(NativeMangaRef ref) isLoaded,
  ) async {
    final ConversionJournal? j = _journal;
    final JournaledConfirmation? c = j?.confirmations[key];
    if (j == null || c == null) return null;
    final List<PluginSearchFailure> failures = c.searchFailures;
    switch (c.decision) {
      case MangaDecisionKind.excluded:
        return MangaMatchConfirmation(sourceManga: manga, excluded: true, searchFailures: failures);
      case MangaDecisionKind.matched:
        final NativeMangaRef? ref = c.ref;
        if (ref == null || !isLoaded(ref)) {
          j.confirmations.remove(key);
          j.chapterDecisions.remove(key);
          j.acceptedReportDigest = null;
          await _persist();
          return null;
        }
        final confirmation = MangaMatchConfirmation(
          sourceManga: manga,
          confirmedMatch: PluginSearchResult(
            ref: ref,
            title: c.title ?? ref.mangaId,
            pluginSourceName: c.pluginSourceName,
            coverUrl: c.coverUrl,
            authors: c.authors,
          ),
          searchFailures: failures,
        );
        final FetchedManga? snapshot = c.snapshot;
        return snapshot == null ? confirmation : confirmation.withDestination(snapshot);
    }
  }

  Future<void> recordConfirmation(String key, MangaMatchConfirmation c, String Function(String) redact) {
    final ConversionJournal? j = _journal;
    if (j == null) return Future<void>.value();
    final PluginSearchResult? match = c.confirmedMatch;
    if (!c.excluded && match == null) {
      if (j.confirmations.remove(key) == null) return Future<void>.value();
      return _persist();
    }
    j.confirmations[key] = JournaledConfirmation(
      decision: c.excluded ? MangaDecisionKind.excluded : MangaDecisionKind.matched,
      ref: c.excluded ? null : match?.ref,
      title: match?.title,
      pluginSourceName: match?.pluginSourceName,
      coverUrl: match?.coverUrl,
      authors: match?.authors ?? const <String>[],
      searchFailures: <PluginSearchFailure>[
        for (final PluginSearchFailure f in c.searchFailures)
          PluginSearchFailure(
            pluginId: f.pluginId,
            pluginName: f.pluginName,
            failure: redactFailure(f.failure, redact),
          ),
      ],
    );
    return _persist();
  }

  Future<void> recordSnapshot(String key, FetchedManga snapshot) {
    final ConversionJournal? j = _journal;
    final JournaledConfirmation? c = j?.confirmations[key];
    if (j == null || c == null) return Future<void>.value();
    j.confirmations[key] = c.withSnapshot(snapshot);
    return _persist();
  }

  List<ChapterDecision> chapterDecisions(String key) => _journal?.chapterDecisions[key] ?? const <ChapterDecision>[];

  Future<void> recordChapterDecisions(String key, List<ChapterDecision> decisions) {
    final ConversionJournal? j = _journal;
    if (j == null) return Future<void>.value();
    j.chapterDecisions[key] = decisions;
    return _persist();
  }

  Future<void> recordAcceptance(String digest) {
    final ConversionJournal? j = _journal;
    if (j == null) return Future<void>.value();
    j.acceptedReportDigest = digest;
    return _persist();
  }
}
