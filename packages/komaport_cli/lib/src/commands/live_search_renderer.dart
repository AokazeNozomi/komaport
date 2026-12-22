import 'dart:math';

import 'package:komaport_cli/src/commands/terminal_ui.dart';
import 'package:komaport_core/komaport_core.dart';
import 'package:source_runtime/source_contracts.dart';

/// Lifecycle state of a single plugin during a live search.
enum PluginSearchState { searching, done, failed }

/// Accumulated search results and status for one plugin in `LiveSearchSelect`.
class PluginSearchStatus {
  PluginSearchStatus({this.name});

  PluginSearchState state = PluginSearchState.searching;
  final String? name;
  final List<PluginSearchResult> results = <PluginSearchResult>[];

  /// Why the search failed, when it did.
  SourceFailure? failure;
}

/// Pure terminal renderer for `LiveSearchSelect`.
abstract final class LiveSearchRenderer {
  /// Renders one frame of the live search screen and returns the clamped cursor
  /// and scroll offset alongside the terminal lines.
  static ({List<String> lines, int cursorIndex, int scrollOffset}) renderFrame({
    required SearchInputState searchInput,
    required List<PluginSearchResult> results,
    required Map<String, PluginSearchStatus> pluginStatuses,
    required bool searching,
    required bool usingCached,
    required int cursorIndex,
    required int scrollOffset,
    required String spinnerFrame,
    required int width,
    required int height,
  }) {
    // Reserve ~8 lines for header, footer, input box.
    final int maxVisible = max(1, height - 8);

    final int nextCursor = cursorIndex >= 0 && results.isNotEmpty
        ? cursorIndex.clamp(0, results.length - 1)
        : cursorIndex;

    final lines = <String>[
      ...searchInput.renderBox(width: width),
      if (searching && !usingCached)
        '┌ ${bold('Searching...')} $spinnerFrame'
      else
        '┌ ${bold('${results.length} results')}',
      '│',
    ];

    final List<(int, String)> displayRows = buildDisplayRows(results);

    var displayScroll = scrollOffset;
    if (nextCursor < 0) {
      displayScroll = 0;
    } else if (displayRows.isNotEmpty) {
      final int cdr = displayRowForCursor(displayRows, nextCursor);
      if (cdr < displayScroll) displayScroll = cdr;
      if (cdr >= displayScroll + maxVisible) {
        displayScroll = cdr - maxVisible + 1;
      }
    }

    if (displayScroll > 0) lines.add(dim('↑ more above'));

    final int visibleEnd = min(displayRows.length, displayScroll + maxVisible);
    for (var d = displayScroll; d < visibleEnd; d++) {
      final (int resultIdx, String text) = displayRows[d];
      if (resultIdx < 0) {
        lines.add('  $text');
      } else {
        final prefix = resultIdx == nextCursor ? '❯ ' : '  ';
        lines.add(truncate('$prefix$text', width));
      }
    }

    if (visibleEnd < displayRows.length) lines.add(dim('↓ more below'));

    if (!usingCached) {
      for (final MapEntry<String, PluginSearchStatus> entry in pluginStatuses.entries) {
        final String label = entry.value.name ?? entry.key;
        if (entry.value.state == PluginSearchState.searching) {
          lines.add('  [$label] $spinnerFrame');
        } else if (entry.value.state == PluginSearchState.failed) {
          final SourceFailure? failure = entry.value.failure;
          lines.add(
            truncate('  ${yellow('[$label] ⚠ search failed${failure == null ? '' : ' (${failure.code})'}')}', width),
          );
        } else if (entry.value.state == PluginSearchState.done && entry.value.results.isEmpty) {
          lines.add('  ${dim('[$label] no results')}');
        }
      }
    }

    lines.add('');
    lines.add(
      dim('type to search · ←→ move cursor · ↑↓ navigate · Tab details · Enter select · Esc back'),
    );

    return (lines: lines, cursorIndex: nextCursor, scrollOffset: displayScroll);
  }

  /// Builds group headers (`-1`) interleaved with selectable result rows.
  static List<(int, String)> buildDisplayRows(List<PluginSearchResult> results) {
    final displayRows = <(int, String)>[];
    String? lastPlugin;
    for (var i = 0; i < results.length; i++) {
      final PluginSearchResult r = results[i];
      if (r.pluginSourceId != lastPlugin) {
        lastPlugin = r.pluginSourceId;
        final String displayName = r.pluginSourceName ?? r.pluginSourceId;
        displayRows.add((-1, dim('── $displayName ──')));
      }
      final String detailAuthors = <String>{
        ...r.authors,
        if (r.details != null) ...r.details!.artists,
      }.join(', ');
      final authorStr = detailAuthors.isNotEmpty ? ' · $detailAuthors' : '';
      final String? url = r.details?.url;
      final String titleText = url != null ? hyperlink(green(r.title), url) : r.title;
      displayRows.add((i, '$titleText$authorStr'));
    }
    return displayRows;
  }

  static int displayRowForCursor(List<(int, String)> displayRows, int cursorIndex) {
    for (var d = 0; d < displayRows.length; d++) {
      if (displayRows[d].$1 == cursorIndex) return d;
    }
    return 0;
  }
}
