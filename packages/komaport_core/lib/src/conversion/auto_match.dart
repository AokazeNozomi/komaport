import 'dart:typed_data';

import 'package:komaport_core/src/conversion/conversion_job.dart';
import 'package:komaport_core/src/conversion/match_confirmation.dart';
import 'package:komaport_core/src/conversion/search_events.dart';
import 'package:komaport_core/src/conversion/selection_port.dart';
import 'package:komaport_core/src/conversion/source_manga_data.dart';
import 'package:komaport_core/src/conversion/source_models.dart';
import 'package:komaport_core/src/reconciliation/chapter_reconciler.dart';

/// Returns the single candidate whose normalized title matches [title], or
/// `null` when zero or multiple candidates match.
PluginSearchResult? uniqueExactTitleMatch(
  String title,
  Iterable<PluginSearchResult> candidates,
) {
  final String? wanted = normalizedChapterTitle(title);
  if (wanted == null) return null;
  final List<PluginSearchResult> exact = candidates
      .where((PluginSearchResult r) => normalizedChapterTitle(r.title) == wanted)
      .take(2)
      .toList();
  return exact.length == 1 ? exact.single : null;
}

/// Non-interactive match confirmation: searches for each manga and accepts a
/// match only when exactly one result across all plugins has the exact title
/// (R8). Search failures are kept on each confirmation for the final report.
Future<List<MangaMatchConfirmation>> autoAcceptMatches(
  List<String> pluginNames,
  List<SourceMangaData> manga,
  Stream<PluginSearchEvent> Function(String query) onSearch,
  FetchDetails onFetchDetails,
) async {
  final confirmations = <MangaMatchConfirmation>[];
  for (final entry in manga) {
    final allResults = <PluginSearchResult>[];
    final failures = <PluginSearchFailure>[];
    await for (final PluginSearchEvent event in onSearch(entry.details.title)) {
      switch (event) {
        case PluginSearchResults(:final List<PluginSearchResult> results):
          allResults.addAll(results);
        case PluginSearchError(:final PluginSearchFailure failure):
          failures.add(failure);
        case PluginSearchStarted():
          break;
      }
    }
    confirmations.add(
      MangaMatchConfirmation(
        sourceManga: entry,
        confirmedMatch: uniqueExactTitleMatch(entry.details.title, allResults),
        searchFailures: failures,
      ),
    );
  }
  return confirmations;
}

/// In-memory [ConversionOutput] that retains a copy of the published bytes.
final class MemoryConversionOutput implements ConversionOutput {
  Uint8List? bytes;

  @override
  Future<void> publish(Uint8List data) async {
    bytes = Uint8List.fromList(data);
  }
}
