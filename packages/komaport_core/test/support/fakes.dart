import 'dart:async';
import 'dart:typed_data';

import 'package:komaport_core/komaport_core.dart';
import 'package:source_runtime/source_contracts.dart';

import 'test_refs.dart';

class FakeBackup implements ConvertableBackup {
  FakeBackup(this.entries, {this.losses = const <ExtractionLoss>[]});

  final List<SourceMangaData> entries;
  final List<ExtractionLoss> losses;

  @override
  List<SourceMangaData> get sourceMangaDataEntries => entries;

  @override
  List<ExtractionLoss> get extractionLosses => losses;

  @override
  List<MangaSearchEntry> get mangaSearchEntries => const <MangaSearchEntry>[];

  @override
  List<String> get diagnostics => const <String>[];

  @override
  Future<Uint8List> toData() async => Uint8List(0);
}

class FakeManga {
  FakeManga(
    this.key,
    this.title, {
    this.chapters = const <NativeChapter>[],
    this.failure,
    this.coverUrl,
    this.authors = const <String>[],
  });

  final String key;
  final String title;
  final String? coverUrl;
  final List<String> authors;
  final List<NativeChapter> chapters;
  final SourceFailure? failure;
}

UnisourceCatalogEntry fakeCatalogEntry({
  String id = 'ext',
  String name = 'Ext',
  String ecosystem = 'test',
  String version = 'v1',
  String? cacheKey,
  List<String> languages = const <String>[],
  ContentRatingLevel contentRating = ContentRatingLevel.safe,
  List<String> sourceIds = const <String>[],
}) => UnisourceCatalogEntry(
  id: id,
  name: name,
  ecosystem: ecosystem,
  version: version,
  cacheKey: cacheKey ?? id,
  languages: languages,
  contentRating: contentRating,
  sourceIds: sourceIds,
);

/// A fake [UnisourceSession] with a fixed identity and settings snapshot.
class FakePluginSource implements UnisourceSession {
  FakePluginSource(
    this.sourceId, {
    SettingsSnapshot? settings,
    this.manga = const <FakeManga>[],
    this.searchFailure,
    String digest = 'digest',
    this.language,
    String? packageId,
  }) : settings = settings ?? SettingsSnapshot(),
       identity = testIdentity(sourceId, digest: digest, packageId: packageId);

  final String sourceId;

  @override
  final String? language;

  @override
  final SourceIdentity identity;

  final SettingsSnapshot settings;
  final List<FakeManga> manga;
  final SourceFailure? searchFailure;

  int fetches = 0;
  int disposed = 0;

  @override
  String get displayName => 'Fake $sourceId';

  String get sourceName => displayName;

  @override
  Set<ContentKind> get contentKinds => const <ContentKind>{ContentKind.manga};

  @override
  SourceCapabilities get capabilities => SourceCapabilities(
    operations: const <SourceOperation>{
      SourceOperation.search,
      SourceOperation.mangaDetails,
      SourceOperation.chapterList,
    },
  );

  @override
  String get settingsRevision => settings.revision;

  NativeMangaRef refFor(String key) =>
      NativeMangaRef(source: identity, mangaId: key, settingsRevision: settingsRevision);

  @override
  Future<SourceOutcome<SearchPage>> search(SearchRequest request, {CancellationToken? cancel}) async {
    final SourceFailure? failure = searchFailure;
    if (failure != null) return SourceFailed<SearchPage>(failure);
    return SourceSuccess<SearchPage>(
      SearchPage(
        hits: <SearchHit>[
          for (final FakeManga m in manga)
            if (m.title.toLowerCase() == request.query.toLowerCase())
              SearchHit(
                ref: refFor(m.key),
                title: m.title,
                coverUrl: m.coverUrl,
                authors: m.authors,
              ),
        ],
      ),
    );
  }

  @override
  Future<SourceOutcome<SearchPage>> browse(BrowseRequest request, {CancellationToken? cancel}) async =>
      SourceFailed<SearchPage>(capabilities.unavailable(SourceOperation.browse));

  @override
  Future<SourceOutcome<List<CatalogListing>>> fetchListings({CancellationToken? cancel}) async =>
      SourceFailed<List<CatalogListing>>(capabilities.unavailable(SourceOperation.browse));

  @override
  Future<SourceOutcome<List<SourceFilterDescriptor>>> fetchFilters({CancellationToken? cancel}) async =>
      SourceFailed<List<SourceFilterDescriptor>>(capabilities.unavailable(SourceOperation.filters));

  @override
  Future<SourceOutcome<ItemSnapshot>> fetchItem(ItemRef ref, {CancellationToken? cancel}) async {
    fetches++;
    final FakeManga? m = manga.where((FakeManga x) => x.key == ref.itemId).firstOrNull;
    if (m == null) return const SourceFailed<ItemSnapshot>(SourceErrorFailure('unknown manga'));
    final SourceFailure? failure = m.failure;
    if (failure != null) return SourceFailed<ItemSnapshot>(failure);
    return SourceSuccess<ItemSnapshot>(
      ItemSnapshot.fromMangaSnapshot(
        MangaSnapshot(
          ref: ref.toNativeMangaRef(),
          metadata: MangaMetadata(title: m.title),
          chapters: m.chapters,
        ),
      ),
    );
  }

  @override
  Future<SourceOutcome<UnitContent>> fetchUnitContent(
    ItemRef item,
    ContentUnit unit, {
    CancellationToken? cancel,
  }) async => SourceFailed<UnitContent>(capabilities.unavailable(SourceOperation.chapterPages));

  @override
  Future<void> close() async => disposed++;
}

/// A fake [UnisourceLoader] that serves [extensions] and opens [sources].
class FakePluginLoader extends UnisourceLoader {
  FakePluginLoader({
    List<UnisourceCatalogEntry>? extensions,
    this.sources = const <UnisourceSession>[],
    this.openEntry,
    this.signedRepository,
    this.trustGate,
  }) : extensions = extensions ?? <UnisourceCatalogEntry>[fakeCatalogEntry()];

  final List<UnisourceCatalogEntry> extensions;
  final List<UnisourceSession> sources;
  final Future<SourceOutcome<List<UnisourceSession>>> Function(UnisourceCatalogEntry entry)? openEntry;
  final String? signedRepository;
  final RepositoryTrustGate? trustGate;

  @override
  String get ecosystem => 'test';

  @override
  Future<List<UnisourceCatalogEntry>> fetchCatalogs(
    List<String> repositoryUrls, {
    void Function(String warning)? onWarning,
    CancellationToken? cancel,
  }) async {
    final String? fingerprint = signedRepository;
    if (fingerprint != null && trustGate != null) {
      final bool admitted = await trustGate!.admit('test', Uri.parse(repositoryUrls.first), fingerprint);
      if (!admitted) return const <UnisourceCatalogEntry>[];
    }
    return extensions;
  }

  @override
  Future<SourceOutcome<Uint8List>> downloadArtifact(
    UnisourceCatalogEntry entry, {
    CancellationToken? cancel,
  }) async => SourceSuccess<Uint8List>(Uint8List(0));

  @override
  Future<SourceOutcome<List<UnisourceSession>>> openArtifact(
    UnisourceCatalogEntry entry,
    Uint8List bytes,
    SettingsSnapshot settings, {
    CancellationToken? cancel,
  }) async {
    if (openEntry != null) return openEntry!(entry);
    return SourceSuccess<List<UnisourceSession>>(sources);
  }
}

SourceMangaData sourceManga(
  String title, {
  String? key,
  List<SourceChapter> chapters = const <SourceChapter>[],
  List<SourceTrackingEntry> tracking = const <SourceTrackingEntry>[],
}) => SourceMangaData(
  details: MangaSearchDetails(title: title),
  sourceId: 'origin',
  sourceMangaKey: key ?? title,
  chapters: chapters,
  tracking: tracking,
);

NativeChapter nativeChapter(String id, double number, {int order = 0, List<String> scanlators = const <String>[]}) =>
    NativeChapter(
      chapterId: id,
      sourceOrder: order,
      chapterNumber: number,
      title: 'Chapter $id',
      scanlators: scanlators,
    );

Future<List<MangaMatchConfirmation>> confirmExactTitle(
  List<String> pluginNames,
  List<SourceMangaData> manga,
  Stream<PluginSearchEvent> Function(String query) onSearch,
  FetchDetails onFetchDetails,
) async => <MangaMatchConfirmation>[
  for (final SourceMangaData m in manga) await _confirm(m, onSearch),
];

Future<MangaMatchConfirmation> _confirm(SourceMangaData m, Stream<PluginSearchEvent> Function(String) onSearch) async {
  final results = <PluginSearchResult>[];
  final failures = <PluginSearchFailure>[];
  await for (final PluginSearchEvent e in onSearch(m.details.title)) {
    switch (e) {
      case PluginSearchResults(results: final r):
        results.addAll(r);
      case PluginSearchError(:final failure):
        failures.add(failure);
      case PluginSearchStarted():
        break;
    }
  }
  return MangaMatchConfirmation(sourceManga: m, confirmedMatch: results.firstOrNull, searchFailures: failures);
}
