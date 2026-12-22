@TestOn('vm')
library;

import 'dart:typed_data';

import 'package:checks/checks.dart';
import 'package:komaport_cli/komaport_cli.dart';
import 'package:komaport_cli/src/commands/conversion_composition.dart';
import 'package:source_runtime/source_contracts.dart';
import 'package:test/scaffolding.dart';

const _aidokuId = SourceIdentity(
  ecosystem: 'aidoku',
  packageId: 'en.dest',
  sourceId: 'en.dest',
  artifact: ArtifactBinding(sha256: 'abc', kind: 'aix', version: '1'),
);

final class _StubSession implements UnisourceSession {
  @override
  SourceIdentity get identity => _aidokuId;
  @override
  String get displayName => 'Dest Source';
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
  String get settingsRevision => 'rev';
  @override
  String? get language => 'en';

  NativeMangaRef get _ref => const NativeMangaRef(
    source: _aidokuId,
    mangaId: 'dest-onimai',
    settingsRevision: 'rev',
  );

  @override
  Future<SourceOutcome<SearchPage>> search(SearchRequest request, {CancellationToken? cancel}) async =>
      SourceSuccess<SearchPage>(
        SearchPage(
          hits: <SearchHit>[SearchHit(ref: _ref, title: 'Onimai')],
        ),
      );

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
  Future<SourceOutcome<ItemSnapshot>> fetchItem(ItemRef ref, {CancellationToken? cancel}) async =>
      SourceSuccess<ItemSnapshot>(
        ItemSnapshot.fromMangaSnapshot(
          MangaSnapshot(
            ref: ref.toNativeMangaRef(),
            metadata: const MangaMetadata(title: 'Onimai', authors: <String>['Nekotofu']),
            chapters: const <NativeChapter>[
              NativeChapter(chapterId: 'ch-2', sourceOrder: 0, chapterNumber: 2, title: 'Chapter 2'),
              NativeChapter(chapterId: 'ch-1', sourceOrder: 1, chapterNumber: 1, title: 'Chapter 1'),
            ],
          ),
        ),
      );

  @override
  Future<SourceOutcome<UnitContent>> fetchUnitContent(
    ItemRef item,
    ContentUnit unit, {
    CancellationToken? cancel,
  }) async => SourceFailed<UnitContent>(capabilities.unavailable(SourceOperation.chapterPages));

  @override
  Future<void> close() async {}
}

final class _StubLoader extends UnisourceLoader {
  @override
  String get ecosystem => 'aidoku';

  @override
  Future<List<UnisourceCatalogEntry>> fetchCatalogs(
    List<String> repositoryUrls, {
    void Function(String warning)? onWarning,
    CancellationToken? cancel,
  }) async => <UnisourceCatalogEntry>[
    UnisourceCatalogEntry(
      id: 'en.dest',
      name: 'Dest Source',
      ecosystem: 'aidoku',
      version: 'v1',
      cacheKey: 'en.dest',
      languages: const <String>['en'],
      contentRating: ContentRatingLevel.safe,
    ),
  ];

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
  }) async => SourceSuccess<List<UnisourceSession>>(<UnisourceSession>[_StubSession()]);
}

void main() {
  test('MangayomiBackup flows through cliFormatRegistry() -> ConversionJob -> Aidoku output roundtrip', () async {
    final readAt = DateTime.utc(2024, 5, 10, 12);
    final Uint8List mangayomiBytes = await MangayomiBackup(
      db: MangayomiBackupDb(
        manga: <MangayomiBackupManga>[
          MangayomiBackupManga(
            id: 7,
            source: 'MangayomiSrc',
            author: 'Nekotofu',
            artist: 'Nekotofu',
            genre: const <String>['Comedy'],
            imageUrl: 'https://example.test/cover.jpg',
            lang: 'en',
            link: '/manga/onimai',
            name: 'Onimai',
            status: 0,
            description: 'Slice of life',
            favorite: true,
            dateAdded: readAt.millisecondsSinceEpoch,
            lastRead: readAt.millisecondsSinceEpoch,
            lastUpdate: readAt.millisecondsSinceEpoch,
          ),
        ],
        chapters: const <MangayomiBackupChapter>[
          MangayomiBackupChapter(
            id: 101,
            mangaId: 7,
            name: 'Chapter 1',
            url: '/ch/1',
            isRead: true,
            lastPageRead: '0',
          ),
          MangayomiBackupChapter(
            id: 102,
            mangaId: 7,
            name: 'Chapter 2',
            url: '/ch/2',
            isBookmarked: true,
            lastPageRead: '4',
          ),
        ],
        history: <MangayomiBackupHistory>[
          MangayomiBackupHistory(
            id: 1,
            mangaId: 7,
            chapterId: 101,
            itemType: ItemType.manga,
            date: readAt.millisecondsSinceEpoch.toString(),
          ),
        ],
      ),
    ).toData();

    final job = ConversionJob(
      formats: cliFormatRegistry(),
      runtimes: RuntimeRegistry(<DestinationRuntime>[
        DestinationRuntime.of(SourceEcosystem.aidoku, createLoader: (_) => _StubLoader()),
      ]),
    );
    final output = MemoryConversionOutput();
    final ConversionResult result = await job.run(
      ConversionRequest(
        input: mangayomiBytes,
        sourceFormat: const Mangayomi(),
        targetFormat: const Aidoku(),
        repoUrls: const <String>['https://repos.example.test/aidoku.json'],
      ),
      output,
      ConversionSession(
        selection: CallbackSelectionPort(
          onSelectSources: (SourceSelectionRequest req) async => req.available,
          onConfirmMatches: autoAcceptMatches,
          onAcceptPartial: (ConversionReport report) async => true,
        ),
      ),
    );

    check(
      result.report.entries.where((ReportEntry e) => e.disposition == RecordDisposition.transferred).length,
    ).equals(3);
    check(
      result.report.entries.where((ReportEntry e) => e.disposition == RecordDisposition.unresolved),
    ).isEmpty();
    check(
      result.report.entries.any(
        (ReportEntry e) =>
            e.kind == RecordKind.manga && e.disposition == RecordDisposition.transferred && e.manga == 'Onimai',
      ),
    ).isTrue();
    check(output.bytes).isNotNull();

    final AidokuBackup written = AidokuBackup.fromData(output.bytes!);
    check(written.manga!.single.title).equals('Onimai');
    check(written.manga!.single.author).equals('Nekotofu');
    check(written.library!.single.mangaId).equals('dest-onimai');
    final historyByChapter = <String, AidokuBackupHistory>{
      for (final AidokuBackupHistory h in written.history!) h.chapterId: h,
    };
    check(historyByChapter['ch-1']?.completed).equals(true);
    check(historyByChapter['ch-2']?.completed).equals(false);
    // Core 0-based page index 4 -> Aidoku 1-based progress 5.
    check(historyByChapter['ch-2']?.progress).equals(5);
  });
}
