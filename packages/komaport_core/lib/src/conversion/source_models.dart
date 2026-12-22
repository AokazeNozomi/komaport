import 'package:komaport_core/src/common/normalize_chapter_number.dart';
import 'package:komaport_core/src/conversion/chapter_data.dart';
import 'package:komaport_core/src/conversion/details_outcome.dart';
import 'package:source_runtime/source_contracts.dart';

/// One search hit returned by a [UnisourceSession]. Carries the source's
/// durable [NativeMangaRef] — never only a handle-like key string.
class PluginSearchResult {
  const PluginSearchResult({
    required this.ref,
    required this.title,
    this.pluginSourceName,
    this.coverUrl,
    this.authors = const <String>[],
    this.details,
    this.chapters = const <PluginChapter>[],
    this.fetched,
  });

  final NativeMangaRef ref;
  final String? pluginSourceName;
  final String title;
  final String? coverUrl;
  final List<String> authors;
  final PluginMangaDetails? details;
  final List<PluginChapter> chapters;

  /// The destination snapshot [details] and [chapters] came from, when this
  /// result was enriched; views reuse it instead of fetching again.
  final FetchedManga? fetched;

  /// The enriched snapshot as a [DetailsOutcome], or `null` when not fetched.
  DetailsOutcome? get fetchedOutcome {
    final FetchedManga? f = fetched;
    if (f == null) return null;
    return f.chapters.isEmpty ? DetailsEmpty(f) : DetailsFetched(f);
  }

  /// Runtime source ID of [ref].
  String get pluginSourceId => ref.source.sourceId;

  /// Source-native manga ID of [ref].
  String get mangaKey => ref.mangaId;

  /// A copy carrying fetched details (search fields are kept; detail-level
  /// authors win when present).
  PluginSearchResult enrichedWith(FetchedManga fetched) => PluginSearchResult(
    ref: ref,
    pluginSourceName: pluginSourceName,
    title: title,
    coverUrl: coverUrl,
    authors: fetched.details.authors.isNotEmpty ? fetched.details.authors : authors,
    details: fetched.details,
    chapters: fetched.chapters,
    fetched: fetched,
  );
}

class PluginSearchPageResult {
  const PluginSearchPageResult({
    required this.results,
    this.nextCursor,
    this.warnings = const <String>[],
  });

  final List<PluginSearchResult> results;
  final String? nextCursor;
  bool get hasNextPage => nextCursor != null;
  final List<String> warnings;
}

enum MangaPublishingStatus { unknown, ongoing, completed, cancelled, hiatus }

enum MangaContentRating { safe, suggestive, nsfw }

class PluginMangaDetails {
  const PluginMangaDetails({
    required this.key,
    required this.title,
    this.coverUrl,
    this.authors = const <String>[],
    this.artists = const <String>[],
    this.description,
    this.tags = const <String>[],
    this.tagGroups = const <MangaTagGroup>[],
    this.status = MangaPublishingStatus.unknown,
    this.contentRating = MangaContentRating.safe,
    this.url,
  });

  final String key;
  final String title;
  final String? coverUrl;
  final List<String> authors;
  final List<String> artists;
  final String? description;
  final List<String> tags;
  final List<MangaTagGroup> tagGroups;
  final MangaPublishingStatus status;
  final MangaContentRating contentRating;
  final String? url;
}

/// Maps contract metadata to [PluginMangaDetails].
PluginMangaDetails pluginDetailsFromMetadata(String key, MangaMetadata m) => PluginMangaDetails(
  key: key,
  title: m.title,
  coverUrl: m.coverUrl,
  authors: m.authors,
  artists: m.artists,
  description: m.description,
  tags: m.tags,
  tagGroups: m.tagGroups,
  status: switch (m.status) {
    PublishingStatus.unknown => MangaPublishingStatus.unknown,
    PublishingStatus.ongoing => MangaPublishingStatus.ongoing,
    PublishingStatus.completed => MangaPublishingStatus.completed,
    PublishingStatus.cancelled => MangaPublishingStatus.cancelled,
    PublishingStatus.hiatus => MangaPublishingStatus.hiatus,
  },
  contentRating: switch (m.contentRating) {
    ContentRatingLevel.safe || ContentRatingLevel.unknown => MangaContentRating.safe,
    ContentRatingLevel.suggestive => MangaContentRating.suggestive,
    ContentRatingLevel.nsfw => MangaContentRating.nsfw,
  },
  url: m.url,
);

/// A destination chapter. Keeps every scanlator the source reported
/// ([scanlators]); [scanlator] joins them for single-field formats.
class PluginChapter implements ChapterData {
  PluginChapter({
    required this.chapterId,
    this.title,
    double? chapterNumber,
    double? volumeNumber,
    String? scanlator,
    List<String>? scanlators,
    this.language,
    this.dateUploaded,
    this.url,
    this.sourceOrder = 0,
    this.context = const <String, Object?>{},
  }) : chapterNumber = chapterNumber == null ? null : normalizeChapterNumber(chapterNumber),
       volumeNumber = volumeNumber == null ? null : normalizeChapterNumber(volumeNumber),
       scanlators = List<String>.unmodifiable(
         scanlators ?? (scanlator == null || scanlator.isEmpty ? const <String>[] : <String>[scanlator]),
       );

  factory PluginChapter.fromNative(NativeChapter c) => PluginChapter(
    chapterId: c.chapterId,
    title: c.title,
    chapterNumber: c.chapterNumber,
    volumeNumber: c.volumeNumber,
    scanlators: c.scanlators.where((String s) => s.trim().isNotEmpty).toList(),
    language: c.language,
    dateUploaded: c.dateUploaded,
    url: c.url,
    sourceOrder: c.sourceOrder,
    context: c.context,
  );

  @override
  final String chapterId;

  @override
  final String? title;

  @override
  final double? chapterNumber;

  @override
  final double? volumeNumber;

  final List<String> scanlators;

  @override
  String? get scanlator => scanlators.isEmpty ? null : scanlators.join(', ');

  @override
  final String? language;

  @override
  final DateTime? dateUploaded;

  @override
  final String? url;

  @override
  final int sourceOrder;

  final Map<String, Object?> context;
}
