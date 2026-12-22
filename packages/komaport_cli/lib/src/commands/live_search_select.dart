import 'dart:async';
import 'dart:math';

import 'package:komaport_cli/src/commands/live_search_renderer.dart';
import 'package:komaport_cli/src/commands/manga_details_screen.dart';
import 'package:komaport_cli/src/commands/terminal_ui.dart';
import 'package:komaport_core/komaport_core.dart';

// ---------------------------------------------------------------------------
// Internal events
// ---------------------------------------------------------------------------

sealed class _SearchEvent {}

class _KeyEvent extends _SearchEvent {
  _KeyEvent(this.key);
  final KeyEvent key;
}

class _PluginResultEvent extends _SearchEvent {
  _PluginResultEvent(this.generation, this.event);
  final int generation;
  final PluginSearchEvent event;
}

class _PluginStreamDoneEvent extends _SearchEvent {
  _PluginStreamDoneEvent(this.generation);
  final int generation;
}

class _SpinnerTickEvent extends _SearchEvent {}

class _DebounceFireEvent extends _SearchEvent {}

// ---------------------------------------------------------------------------
// Live search select
// ---------------------------------------------------------------------------

class LiveSearchSelect {
  Future<PluginSearchResult?> run({
    required TerminalContext context,
    required String initialQuery,
    required Stream<PluginSearchEvent> Function(String query) onSearch,
    required FetchDetails onFetchDetails,

    /// Receives every search failure seen while the screen was open, so the
    /// caller can carry it into final accounting (U1 step 6).
    void Function(PluginSearchFailure failure)? onFailure,
  }) async {
    final searchInput = SearchInputState(initialQuery);
    var cursorIndex = -1; // -1 = search bar, >= 0 = result index
    var scrollOffset = 0;
    var searchGeneration = 0;
    final pluginStatuses = <String, PluginSearchStatus>{};
    var cachedResults = <PluginSearchResult>[];
    var searchActive = false;
    StreamSubscription<PluginSearchEvent>? currentSearchSub;
    Timer? debounceTimer;

    final events = StreamController<_SearchEvent>();
    final spinner = Spinner();
    final screen = ScreenRegion(context);

    // Listen for key events on shared KeyInput (broadcast stream).
    StreamSubscription<KeyEvent> keySub = context.keyInput.stream.listen((KeyEvent key) => events.add(_KeyEvent(key)));
    spinner.start(() => events.add(_SpinnerTickEvent()));

    List<PluginSearchResult> allResults() {
      final String lowerQuery = searchInput.query.toLowerCase();
      final results = <PluginSearchResult>[];
      for (final PluginSearchStatus status in pluginStatuses.values) {
        final List<PluginSearchResult> sorted = [...status.results]
          ..sort((a, b) {
            final double sa = diceCoefficient(lowerQuery, a.title.toLowerCase());
            final double sb = diceCoefficient(lowerQuery, b.title.toLowerCase());
            return sb.compareTo(sa);
          });
        results.addAll(sorted);
      }
      return results;
    }

    bool anySearching() => pluginStatuses.values.any((PluginSearchStatus s) => s.state == PluginSearchState.searching);

    void startSearch(String q) {
      currentSearchSub?.cancel();
      cachedResults = allResults();
      pluginStatuses.clear();
      searchActive = true;
      cursorIndex = -1;
      searchInput.focused = true;
      scrollOffset = 0;
      searchGeneration++;
      final gen = searchGeneration;

      final Stream<PluginSearchEvent> stream = onSearch(q);
      currentSearchSub = stream.listen(
        (PluginSearchEvent event) => events.add(_PluginResultEvent(gen, event)),
        onDone: () => events.add(_PluginStreamDoneEvent(gen)),
      );
    }

    context.hideCursor();

    void render() {
      List<PluginSearchResult> results = allResults();
      final bool searching = searchActive || anySearching();
      final bool usingCached = searching && results.isEmpty && cachedResults.isNotEmpty;
      if (usingCached) results = cachedResults;

      final ({int cursorIndex, List<String> lines, int scrollOffset}) frame = LiveSearchRenderer.renderFrame(
        searchInput: searchInput,
        results: results,
        pluginStatuses: pluginStatuses,
        searching: searching,
        usingCached: usingCached,
        cursorIndex: cursorIndex,
        scrollOffset: scrollOffset,
        spinnerFrame: spinner.frame,
        width: context.width,
        height: context.height,
      );
      cursorIndex = frame.cursorIndex;
      scrollOffset = frame.scrollOffset;
      screen.render(frame.lines);
    }

    // Initial search.
    startSearch(searchInput.query);
    render();

    PluginSearchResult? selected;

    try {
      await for (final _SearchEvent event in events.stream) {
        switch (event) {
          case _KeyEvent(key: Escape()):
            unawaited(events.close());

          case _KeyEvent(key: Enter()):
            final List<PluginSearchResult> results = allResults();
            if (cursorIndex >= 0 && cursorIndex < results.length) {
              selected = results[cursorIndex];
            }
            unawaited(events.close());

          case _KeyEvent(key: ArrowUp() || ScrollUp()):
            cursorIndex = max(-1, cursorIndex - 1);
            searchInput.focused = cursorIndex < 0;
            render();

          case _KeyEvent(key: ArrowDown() || ScrollDown()):
            final List<PluginSearchResult> results = allResults();
            cursorIndex = min(max(0, results.length) - 1, cursorIndex + 1);
            searchInput.focused = cursorIndex < 0;
            render();

          case _KeyEvent(key: Tab()) when cursorIndex >= 0:
            // Show details for highlighted result.
            final List<PluginSearchResult> results = allResults();
            if (results.isNotEmpty && cursorIndex < results.length) {
              final PluginSearchResult result = results[cursorIndex];
              await keySub.cancel();
              screen.clear();

              DetailsOutcome? outcome;
              final detailsScreen = MangaDetailsScreen();
              final bool confirmed = await detailsScreen.run(
                context: context,
                result: result,
                fetchDetails: () async => outcome = result.fetchedOutcome ?? await onFetchDetails(result.ref),
              );
              // Keep what was fetched: selecting the enriched result hands its
              // snapshot to the pipeline, which then does not fetch it again.
              final PluginSearchResult enriched = _enriched(result, outcome);
              if (!identical(enriched, result)) {
                for (final PluginSearchStatus status in pluginStatuses.values) {
                  final int at = status.results.indexOf(result);
                  if (at >= 0) status.results[at] = enriched;
                }
              }

              if (confirmed) {
                selected = enriched;
                unawaited(events.close());
                break;
              }

              keySub = context.keyInput.stream.listen(
                (KeyEvent key) => events.add(_KeyEvent(key)),
              );
              context.hideCursor();
              render();
            }

          case _KeyEvent(key: final k):
            final SearchKeyResult r = searchInput.tryHandleKey(k);
            if (r == SearchKeyResult.ignored) break;
            if (searchInput.focused && cursorIndex >= 0) cursorIndex = -1;
            if (r == SearchKeyResult.consumed) {
              debounceTimer?.cancel();
              debounceTimer = Timer(
                const Duration(milliseconds: 300),
                () => events.add(_DebounceFireEvent()),
              );
            }
            render();

          case _DebounceFireEvent():
            startSearch(searchInput.query);
            render();

          case _PluginResultEvent(:final generation, event: PluginSearchStarted(:final pluginId, :final pluginName)):
            if (generation != searchGeneration) break;
            pluginStatuses.putIfAbsent(pluginId, () => PluginSearchStatus(name: pluginName));
            render();

          case _PluginResultEvent(
            :final generation,
            event: PluginSearchResults(:final pluginId, :final pluginName, :final results),
          ):
            if (generation != searchGeneration) break; // Discard stale results.
            cachedResults = [];
            pluginStatuses.putIfAbsent(pluginId, () => PluginSearchStatus(name: pluginName)).results.addAll(results);
            pluginStatuses[pluginId]!.state = PluginSearchState.done;
            render();

          case _PluginResultEvent(:final generation, event: PluginSearchError(:final failure)):
            onFailure?.call(failure);
            if (generation != searchGeneration) break;
            pluginStatuses.putIfAbsent(failure.pluginId, PluginSearchStatus.new)
              ..state = PluginSearchState.failed
              ..failure = failure.failure;
            render();

          case _PluginStreamDoneEvent(:final generation):
            if (generation != searchGeneration) break;
            searchActive = false;
            // Mark any remaining as done.
            for (final PluginSearchStatus status in pluginStatuses.values) {
              if (status.state == PluginSearchState.searching) {
                status.state = PluginSearchState.done;
              }
            }
            render();

          case _SpinnerTickEvent():
            if (searchActive || anySearching()) render();
        }

        if (events.isClosed) break;
      }
    } finally {
      // Cleanup -- always restore terminal state.
      debounceTimer?.cancel();
      await currentSearchSub?.cancel();
      spinner.stop();
      await keySub.cancel();
      screen.clear();
      context.showCursor();
    }

    return selected;
  }
}

/// [result] enriched with a successful [outcome], or [result] itself.
PluginSearchResult _enriched(PluginSearchResult result, DetailsOutcome? outcome) {
  final FetchedManga? fetched = outcome?.fetchedOrNull;
  return fetched == null || result.fetched != null ? result : result.enrichedWith(fetched);
}
