import 'dart:math';

import 'package:komaport_cli/src/commands/migration_dashboard.dart';
import 'package:komaport_cli/src/commands/terminal_ui.dart';
import 'package:komaport_core/komaport_core.dart';

/// Pure terminal renderer for [MigrationDashboard].
abstract final class MigrationDashboardRenderer {
  static const int entryHeight = 5;

  /// Computes the rendered terminal lines and updated scroll offset for one frame.
  static ({List<String> lines, int scrollOffset}) renderFrame({
    required List<MigrationEntry> entries,
    required List<String> pluginNames,
    required int cursorIndex,
    required int scrollOffset,
    required String spinnerFrame,
    required int width,
    required int height,
  }) {
    final int budget = max(4, height - 6);

    var nextScroll = scrollOffset;
    if (cursorIndex < nextScroll) nextScroll = cursorIndex;
    while (cursorIndex >= nextScroll + visibleCount(entries, nextScroll, budget)) {
      nextScroll++;
    }

    final int visibleEnd = min(
      entries.length,
      nextScroll + visibleCount(entries, nextScroll, budget),
    );

    final lines = <String>[
      '${bold('Migration')} ${dim(pluginNames.join(', '))}',
      '',
      if (nextScroll > 0) dim('↑ more above'),
    ];

    for (var i = nextScroll; i < visibleEnd; i++) {
      lines.addAll(renderEntry(entries[i], isCursor: i == cursorIndex, spinnerFrame: spinnerFrame, width: width));
    }

    if (visibleEnd < entries.length) {
      lines.add(dim('↓ more below'));
    }

    lines.add('');
    final bool allDone = !entries.any((MigrationEntry e) => e.busy);
    final acceptHint = allDone ? 'y to accept selections' : 'searching... $spinnerFrame';
    lines.add(
      dim(acceptHint) +
          dim(' · ') +
          dim('Space to toggle') +
          dim(' · ') +
          dim('Tab details') +
          dim(' · ') +
          dim('Enter to choose manually'),
    );

    return (lines: lines, scrollOffset: nextScroll);
  }

  /// How many entries fit within [budget] lines starting from [scrollOffset].
  static int visibleCount(List<MigrationEntry> entries, int scrollOffset, int budget) {
    var used = 0;
    var count = 0;
    for (var i = scrollOffset; i < entries.length; i++) {
      if (used + entryHeight > budget) break;
      used += entryHeight;
      count++;
    }
    return max(1, count);
  }

  /// Renders the 5-line block for one [MigrationEntry].
  static List<String> renderEntry(
    MigrationEntry entry, {
    required bool isCursor,
    required String spinnerFrame,
    required int width,
  }) {
    final checkbox = entry.selected ? '◉' : '◯';
    const indent = '  ';

    final String sourceTitle = entry.source.details.title;
    final String sourceAuthors = <String>{
      ...entry.source.details.authors,
      ...entry.source.details.artists,
    }.join(', ');
    final int sourceChapters = entry.source.chapters.length;
    final String? sourceId = entry.source.sourceId;
    final String sourceInfo = <String>[
      if (sourceId != null && sourceId.isNotEmpty) sourceId,
      if (sourceAuthors.isNotEmpty) sourceAuthors,
      '$sourceChapters chapters',
    ].join(' · ');

    final lines = <String>[
      truncate('${isCursor ? '❯ ' : '  '}$checkbox ${bold(sourceTitle)}', width),
      truncate('$indent  ${dim(sourceInfo)}', width),
    ];

    if (!entry.selected) {
      lines.add('$indent  ${dim('⏭ skipped')}');
      lines.add(indent);
      lines.add(indent);
      return lines;
    }

    lines.add('$indent  ${dim('↓')}');

    if (entry.searching && entry.match == null) {
      lines.add('$indent  $spinnerFrame');
      lines.add(indent);
    } else if (entry.match != null) {
      final PluginSearchResult m = entry.match!;
      final PluginMangaDetails? d = m.details;
      final String matchText = green(m.title);
      final String? linkUrl = d?.url;
      final String linkedMatch = linkUrl != null ? hyperlink(matchText, linkUrl) : matchText;
      lines.add(truncate('$indent  $linkedMatch', width));

      final String matchAuthors = <String>{
        ...m.authors,
        if (d != null) ...d.artists,
      }.join(', ');
      final String? chapterCount = d != null ? '${m.chapters.length} chapters' : null;
      final String errorHint = entry.failures.isNotEmpty ? yellow('\u26A0 ${entry.failures.length} error(s)') : '';
      final String infoLine = <String>[
        m.pluginSourceName ?? m.pluginSourceId,
        if (matchAuthors.isNotEmpty) matchAuthors,
        if (chapterCount != null) chapterCount,
        if (errorHint.isNotEmpty) errorHint,
      ].join(' \u00B7 ');
      lines.add(infoLine.isNotEmpty ? truncate('$indent  ${dim(infoLine)}', width) : indent);
    } else if (entry.candidates.isNotEmpty) {
      final int n = entry.candidates.length;
      lines.add('$indent  ${yellow('$n candidate${n == 1 ? '' : 's'}, none confirmed automatically')}');
      lines.add('$indent  ${dim('Enter to choose')}');
    } else if (entry.failures.isNotEmpty) {
      lines.add('$indent  ${yellow('\u26A0 ${entry.failures.length} plugin error(s) (see log)')}');
      lines.add(indent);
    } else {
      lines.add('$indent  ${dim('No match found')}');
      lines.add(indent);
    }

    return lines;
  }
}
