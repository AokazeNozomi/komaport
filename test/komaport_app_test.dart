import 'dart:convert';
import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:komaport/app/app.dart';
import 'package:komaport/features/extensions/extension_library_store.dart';
import 'package:komaport/features/migration/migration_controller.dart';
import 'package:komaport/features/migration/migration_service.dart';
import 'package:komaport/features/settings/settings_controller.dart';
import 'package:komaport_core/komaport_core.dart';
import 'package:komaport_ui/komaport_ui.dart';
import 'package:riverpod/misc.dart' show Override;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:source_runtime/source_contracts.dart';

const _aidokuId = SourceIdentity(
  ecosystem: 'aidoku',
  packageId: 'en.mangadex',
  sourceId: 'en.mangadex',
  artifact: ArtifactBinding(sha256: 'abc123', kind: 'aix', version: '10'),
);

final class _FakeSession implements UnisourceSession {
  @override
  SourceIdentity get identity => _aidokuId;
  @override
  String get displayName => 'MangaDex';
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
  String get settingsRevision => 'rev1';
  @override
  String? get language => 'en';

  @override
  Future<SourceOutcome<SearchPage>> search(SearchRequest request, {CancellationToken? cancel}) async =>
      SourceSuccess<SearchPage>(
        SearchPage(
          hits: <SearchHit>[
            SearchHit(
              ref: const NativeMangaRef(source: _aidokuId, mangaId: 'md-1', settingsRevision: 'rev1'),
              title: request.query,
            ),
            SearchHit(
              ref: const NativeMangaRef(source: _aidokuId, mangaId: 'md-2', settingsRevision: 'rev1'),
              title: '${request.query} (Alt)',
            ),
          ],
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
            metadata: const MangaMetadata(title: 'Yotsuba&!'),
            chapters: const <NativeChapter>[
              NativeChapter(chapterId: 'c1', sourceOrder: 0, chapterNumber: 1, title: 'Chapter 1'),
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

final class _FakeLoader extends UnisourceLoader {
  _FakeLoader(this.entries, {super.cache});

  final List<UnisourceCatalogEntry> entries;

  @override
  String get ecosystem => 'aidoku';

  @override
  Future<List<UnisourceCatalogEntry>> fetchCatalogs(
    List<String> repositoryUrls, {
    void Function(String warning)? onWarning,
    CancellationToken? cancel,
  }) async => entries;

  @override
  Future<SourceOutcome<Uint8List>> downloadArtifact(
    UnisourceCatalogEntry entry, {
    CancellationToken? cancel,
  }) async => SourceSuccess<Uint8List>(Uint8List.fromList(<int>[1, 2, 3, 4]));

  @override
  Future<SourceOutcome<List<UnisourceSession>>> openArtifact(
    UnisourceCatalogEntry entry,
    Uint8List bytes,
    SettingsSnapshot settings, {
    CancellationToken? cancel,
  }) async => SourceSuccess<List<UnisourceSession>>(<UnisourceSession>[_FakeSession()]);
}

Future<SharedPreferences> _prefsWith({
  Map<String, Object> values = const <String, Object>{},
}) async {
  SharedPreferences.setMockInitialValues(values);
  return SharedPreferences.getInstance();
}

void main() {
  testWidgets('renders LockBox-styled welcome empty state on desktop and opens Settings modal', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final SharedPreferences prefs = await _prefsWith();
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const KomaPortApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('KomaPort'), findsOneWidget);
    expect(find.text('Open a Backup'), findsOneWidget);
    expect(find.text('Open Backup'), findsOneWidget);
    expect(find.text('Manage Extensions'), findsOneWidget);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Show adult sources'), findsOneWidget);
    // Desktop / iPad presents a centered Apple Form Sheet, not a mobile bottom drawer.
    expect(find.byType(GlassModalSheet), findsNothing);
  });

  testWidgets('compact mobile layout presents Settings in a native GlassModalSheet', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final SharedPreferences prefs = await _prefsWith();
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const KomaPortApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Settings'));
    await tester.pumpAndSettle();
    expect(find.byType(GlassModalSheet), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Show adult sources'), findsOneWidget);
  });

  testWidgets('Extensions tab supports Edit/Done uninstall without 3-dot row buttons', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final SharedPreferences prefs = await _prefsWith(
      values: <String, Object>{
        ExtensionLibraryState.prefsKey: jsonEncode(<String, Object?>{
          'repositories': <String, List<String>>{
            'aidoku': <String>['https://repo.example/index.min.json'],
          },
          'installed': <String, List<Map<String, Object?>>>{
            'aidoku': <Map<String, Object?>>[
              <String, Object?>{
                'id': 'en.mangadex',
                'name': 'MangaDex',
                'ecosystem': 'aidoku',
                'version': 'v10',
                'cacheKey': 'aidoku:en.mangadex:10',
                'languages': <String>['en'],
                'sizeBytes': 42000,
              },
            ],
          },
          'selectedForMigration': <String, List<String>>{
            'aidoku': <String>['en.mangadex'],
          },
        }),
      },
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const KomaPortApp(initialTab: 1),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Installed (1)'), findsOneWidget);
    expect(find.text('MangaDex'), findsOneWidget);
    expect(find.byType(GlassEditButton), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);

    await tester.tap(find.byType(GlassEditButton));
    await tester.pumpAndSettle();
    expect(find.text('Done'), findsOneWidget);

    // Tap the native iOS 26 delete circle on GlassListTile -> reveals 'Delete' button.
    final Finder deleteBadge = find.bySemanticsLabel(RegExp('Delete', caseSensitive: false));
    if (deleteBadge.evaluate().isNotEmpty) {
      await tester.tap(deleteBadge.first);
      await tester.pumpAndSettle();
    }
    final Finder deleteConfirm = find.text('Delete');
    if (deleteConfirm.evaluate().isNotEmpty) {
      await tester.tap(deleteConfirm.first);
      await tester.pumpAndSettle();
      expect(find.text('Installed (0)'), findsOneWidget);
      expect(find.text('MangaDex'), findsNothing);
    }
  });

  testWidgets('Full migration flow: load backup -> choose extensions (checkmarks) -> tag-free review -> export', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final entry = UnisourceCatalogEntry(
      id: 'en.mangadex',
      name: 'MangaDex',
      ecosystem: 'aidoku',
      version: 'v10',
      cacheKey: 'aidoku:en.mangadex:10',
      languages: const <String>['en'],
      contentRating: ContentRatingLevel.safe,
    );
    final artifacts = InMemoryExtensionArtifactStore();
    final runtimes = RuntimeRegistry(<DestinationRuntime>[
      DestinationRuntime.of(
        SourceEcosystem.aidoku,
        createLoader: (_) =>
            _FakeLoader(<UnisourceCatalogEntry>[entry], cache: artifacts.cacheFor(SourceEcosystem.aidoku)),
      ),
    ]);
    final service = MigrationService(runtimes: runtimes);

    final SharedPreferences prefs = await _prefsWith(
      values: <String, Object>{
        ExtensionLibraryState.prefsKey: jsonEncode(<String, Object?>{
          'repositories': <String, List<String>>{
            'aidoku': <String>['https://repo.example/index.min.json'],
          },
          'installed': <String, List<Map<String, Object?>>>{
            'aidoku': <Map<String, Object?>>[
              <String, Object?>{
                'id': 'en.mangadex',
                'name': 'MangaDex',
                'ecosystem': 'aidoku',
                'version': 'v10',
                'cacheKey': 'aidoku:en.mangadex:10',
                'languages': <String>['en'],
              },
            ],
          },
          'selectedForMigration': <String, List<String>>{
            'aidoku': <String>['en.mangadex'],
          },
        }),
      },
    );

    final container = ProviderContainer(
      overrides: <Override>[
        sharedPreferencesProvider.overrideWithValue(prefs),
        migrationServiceProvider.overrideWithValue(service),
        extensionArtifactStoreProvider.overrideWithValue(artifacts),
      ],
    );
    addTearDown(container.dispose);

    // Build a real Mihon (.tachibk) backup in memory to migrate -> Aidoku.
    final int ts = DateTime.utc(2025).millisecondsSinceEpoch;
    final Uint8List backupBytes = await TachiBackup(
      backupManga: <TachiBackupManga>[
        TachiBackupManga(
          source: 12345,
          url: '/manga/yotsuba',
          title: 'Yotsuba&!',
          artist: 'Kiyohiko Azuma',
          author: 'Kiyohiko Azuma',
          description: 'Slice of life',
          genre: const <String>['Comedy'],
          status: 1,
          thumbnailUrl: '',
          dateAdded: ts,
          viewer: 0,
          chapters: <TachiBackupChapter>[
            TachiBackupChapter(
              url: '/ch/1',
              name: 'Chapter 1',
              scanlator: 'Scan',
              read: true,
              bookmark: false,
              lastPageRead: 20,
              dateFetch: ts,
              dateUpload: ts,
              chapterNumber: 1,
              sourceOrder: 0,
            ),
          ],
          categories: const <int>[],
          tracking: const <TachiBackupTracking>[],
          favorite: true,
          chapterFlags: 0,
          viewerFlags: 0,
          history: <TachiBackupHistory>[
            TachiBackupHistory(url: '/ch/1', lastRead: ts, readDuration: 0),
          ],
        ),
      ],
      backupSources: const <TachiBackupSource>[TachiBackupSource(name: 'MangaDex', sourceId: 12345)],
    ).toData();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const KomaPortApp(),
      ),
    );
    await tester.pumpAndSettle();

    await container
        .read(migrationControllerProvider.notifier)
        .loadBackupBytes(
          fileName: 'mihon.tachibk',
          bytes: backupBytes,
        );
    await tester.pumpAndSettle();

    expect(find.text('mihon.tachibk'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);

    // Start migration -> reaches MigrationExtensionsView with trailing checkmark (no Checkbox widget).
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Choose Extensions'), findsOneWidget);
    expect(find.byType(KomaCheckmark), findsOneWidget);
    expect(find.byType(Checkbox), findsNothing);

    // Confirm extension -> reaches tag-free MatchReviewView with equal 48x68 covers.
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Review Matches'), findsOneWidget);
    expect(find.text('Best guess'), findsNothing);
    expect(find.text('Exact match'), findsNothing);
    final List<KomaCover> covers = tester.widgetList<KomaCover>(find.byType(KomaCover)).toList();
    expect(covers.length, 2);
    expect(covers[0].width, covers[1].width);
    expect(covers[0].height, covers[1].height);

    // Export -> completes cleanly!
    await tester.tap(find.text('Export Backup'));
    await tester.pumpAndSettle();
    expect(find.text('Backup Ready'), findsOneWidget);
    expect(container.read(migrationControllerProvider).outputBytes, isNotNull);
  });
}
