import 'package:komaport_core/src/conversion/conversion_report.dart';
import 'package:komaport_core/src/conversion/details_outcome.dart';
import 'package:komaport_core/src/conversion/match_confirmation.dart';
import 'package:komaport_core/src/conversion/repository_trust.dart';
import 'package:komaport_core/src/conversion/search_events.dart';
import 'package:komaport_core/src/conversion/source_manga_data.dart';
import 'package:komaport_core/src/conversion/source_models.dart';
import 'package:komaport_core/src/reconciliation/chapter_decisions.dart';
import 'package:komaport_core/src/reconciliation/chapter_reconciler.dart';
import 'package:source_runtime/source_contracts.dart';

/// Fetches a confirmed or candidate manga by its native reference.
typedef FetchDetails = Future<DetailsOutcome> Function(NativeMangaRef ref);

/// Batch match confirmation: receives all source manga still needing a
/// decision, a streaming search function, and a details function; returns
/// one confirmation per manga.
typedef OnConfirmMatches = Future<List<MangaMatchConfirmation>> Function(
  List<String> pluginNames,
  List<SourceMangaData> manga,
  Stream<PluginSearchEvent> Function(String query) onSearch,
  FetchDetails onFetchDetails,
);

/// Sources the user may choose from, after the content-rating policy.
final class SourceSelectionRequest {
  const SourceSelectionRequest({
    required this.available,
    required this.hiddenByRating,
    this.previousSelection = const <UnisourceCatalogEntry>[],
    this.languages,
    this.explicitSources = const <String>{},
  });

  final List<UnisourceCatalogEntry> available;
  final List<UnisourceCatalogEntry> previousSelection;
  final int hiddenByRating;
  final Set<String>? languages;
  final Set<String> explicitSources;
}

/// Unresolved chapters of one manga, for the user to resolve.
final class ChapterAmbiguityRequest {
  const ChapterAmbiguityRequest({
    required this.mangaKey,
    required this.mangaTitle,
    required this.unresolved,
    required this.destinationChapters,
  });

  final String mangaKey;
  final String mangaTitle;
  final List<UnresolvedChapter> unresolved;
  final List<PluginChapter> destinationChapters;
}

/// Every decision the conversion asks of a user (CLI or app adapter).
abstract interface class SelectionPort {
  Future<List<UnisourceCatalogEntry>> selectSources(SourceSelectionRequest request);

  Future<TrustDecision> decideRepositoryTrust(RepositoryTrustRequest request);

  Future<List<MangaMatchConfirmation>> confirmMatches(
    List<String> pluginNames,
    List<SourceMangaData> manga,
    Stream<PluginSearchEvent> Function(String query) onSearch,
    FetchDetails onFetchDetails,
  );

  Future<List<ChapterDecision>> resolveChapters(ChapterAmbiguityRequest request);

  Future<bool> acceptPartialConversion(ConversionReport report);
}

final class CallbackSelectionPort implements SelectionPort {
  CallbackSelectionPort({
    required this.onConfirmMatches,
    this.onSelectExtensions,
    this.onSelectSources,
    this.onRepositoryTrust,
    this.onResolveChapters,
    this.onAcceptPartial,
    this.acceptPartial = false,
  }) : assert(
         (onSelectExtensions == null) != (onSelectSources == null),
         'Pass exactly one of onSelectExtensions and onSelectSources',
       );

  final Future<List<UnisourceCatalogEntry>> Function(List<UnisourceCatalogEntry> extensions)? onSelectExtensions;
  final OnConfirmMatches onConfirmMatches;
  final Future<List<UnisourceCatalogEntry>> Function(SourceSelectionRequest request)? onSelectSources;
  final Future<TrustDecision> Function(RepositoryTrustRequest request)? onRepositoryTrust;
  final Future<List<ChapterDecision>> Function(ChapterAmbiguityRequest request)? onResolveChapters;
  final Future<bool> Function(ConversionReport report)? onAcceptPartial;
  final bool acceptPartial;

  @override
  Future<List<UnisourceCatalogEntry>> selectSources(SourceSelectionRequest request) =>
      onSelectSources?.call(request) ?? onSelectExtensions!(request.available);

  @override
  Future<TrustDecision> decideRepositoryTrust(RepositoryTrustRequest request) async =>
      await onRepositoryTrust?.call(request) ?? TrustDecision.unanswered;

  @override
  Future<List<MangaMatchConfirmation>> confirmMatches(
    List<String> pluginNames,
    List<SourceMangaData> manga,
    Stream<PluginSearchEvent> Function(String query) onSearch,
    FetchDetails onFetchDetails,
  ) => onConfirmMatches(pluginNames, manga, onSearch, onFetchDetails);

  @override
  Future<List<ChapterDecision>> resolveChapters(ChapterAmbiguityRequest request) async =>
      await onResolveChapters?.call(request) ?? const <ChapterDecision>[];

  @override
  Future<bool> acceptPartialConversion(ConversionReport report) async =>
      await onAcceptPartial?.call(report) ?? acceptPartial;
}
