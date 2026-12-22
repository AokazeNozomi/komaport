import 'dart:io';
import 'dart:math';

import 'package:characters/characters.dart';
import 'package:komaport_cli/src/commands/terminal_ui.dart';
import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;

/// Renders a search input line with a visible block cursor at [cursorPos].
///
/// When [isFocused] is true, the character at [cursorPos] (or a trailing space
/// if the cursor is at the end) is rendered with ANSI inverse video to simulate
/// a block cursor. The result is truncated to [boxWidth] visible columns.
String renderSearchInput(String query, int cursorPos, {required bool isFocused, required int boxWidth}) {
  final focusIndicator = isFocused ? '❯ ' : '  ';
  const prefix = '⌕ ';
  final prefixStr = '$focusIndicator$prefix';
  final int prefixWidth = displayWidth(prefixStr);
  final int availableWidth = boxWidth - prefixWidth;

  if (!isFocused || availableWidth <= 0) {
    return truncate('$prefixStr$query', boxWidth);
  }

  final List<String> chars = query.characters.toList();
  final int clampedPos = cursorPos.clamp(0, chars.length);

  // Build the query with an inverse-video cursor character.
  final buf = StringBuffer(prefixStr);
  var col = 0;
  for (var i = 0; i < chars.length; i++) {
    final int gw = displayWidth(chars[i]);
    if (col + gw > availableWidth - (i == clampedPos ? 0 : 0)) {
      // Would exceed available width — truncate.
      if (i <= clampedPos) {
        // Cursor hasn't been rendered yet; show ellipsis.
        buf.write('…');
      }
      break;
    }
    if (i == clampedPos) {
      buf.write('\x1b[7m${chars[i]}\x1b[27m');
    } else {
      buf.write(chars[i]);
    }
    col += gw;
  }
  // If cursor is at the end, render an inverse space as the block cursor.
  if (clampedPos == chars.length && col < availableWidth) {
    buf.write('\x1b[7m \x1b[27m');
  }

  return buf.toString();
}

// ---------------------------------------------------------------------------
// Search input state — shared text-editing + rendering for search boxes
// ---------------------------------------------------------------------------

/// Result of [SearchInputState.tryHandleKey].
enum SearchKeyResult {
  /// Key consumed, query text changed (caller should debounce/re-filter).
  consumed,

  /// Key consumed, only cursor moved (caller should re-render).
  cursorMoved,

  /// Key not handled by search input (caller should handle it).
  ignored,
}

/// Encapsulates query text, cursor position, key handling, and search-box
/// rendering shared by the live search and extension select screens.
class SearchInputState {
  SearchInputState([String initialQuery = '']) : query = initialQuery, cursorPos = initialQuery.characters.length;

  String query;
  int cursorPos;

  /// Whether the search bar is focused. Updated automatically by
  /// [tryHandleKey] when a text-modifying key refocuses the input.
  bool focused = true;

  /// Processes a text-editing [KeyEvent] and mutates [query] / [cursorPos].
  ///
  /// Returns `true` if the query text changed (callers may want to trigger a
  /// search or re-filter), `false` if only the cursor moved or the key was
  /// not handled.
  bool handleKey(KeyEvent key) {
    switch (key) {
      case CharKey(:final char):
        final List<String> chars = query.characters.toList();
        chars.insert(cursorPos, char);
        query = chars.join();
        cursorPos++;
        return true;

      case Backspace():
        if (cursorPos > 0) {
          final List<String> chars = query.characters.toList();
          chars.removeAt(cursorPos - 1);
          query = chars.join();
          cursorPos--;
          return true;
        }
        return false;

      case Delete():
        if (cursorPos < query.characters.length) {
          final List<String> chars = query.characters.toList();
          chars.removeAt(cursorPos);
          query = chars.join();
          return true;
        }
        return false;

      case Space():
        final List<String> chars = query.characters.toList();
        chars.insert(cursorPos, ' ');
        query = chars.join();
        cursorPos++;
        return true;

      case ArrowLeft():
        if (cursorPos > 0) cursorPos--;
        return false;

      case ArrowRight():
        if (cursorPos < query.characters.length) cursorPos++;
        return false;

      case Home():
        cursorPos = 0;
        return false;

      case End():
        cursorPos = query.characters.length;
        return false;

      default:
        return false;
    }
  }

  /// Routes a key event through the search input, handling focus transitions.
  ///
  /// When [focused], all text-editing and cursor-movement keys are consumed.
  /// When unfocused, only text-modifying keys (CharKey, Backspace, Delete)
  /// trigger a refocus — Space is left to the caller for screen-specific use.
  SearchKeyResult tryHandleKey(KeyEvent key) {
    if (focused) {
      if (key is! CharKey &&
          key is! Backspace &&
          key is! Delete &&
          key is! Space &&
          key is! ArrowLeft &&
          key is! ArrowRight &&
          key is! Home &&
          key is! End) {
        return SearchKeyResult.ignored;
      }
      return handleKey(key) ? SearchKeyResult.consumed : SearchKeyResult.cursorMoved;
    }
    // Unfocused: only text-modifying keys trigger refocus.
    if (key is! CharKey && key is! Backspace && key is! Delete) {
      return SearchKeyResult.ignored;
    }
    focused = true;
    return handleKey(key) ? SearchKeyResult.consumed : SearchKeyResult.cursorMoved;
  }

  /// Renders the 3-line search box (╭─╮ │...│ ╰─╯).
  ///
  /// Uses the [focused] field to control whether the block cursor is drawn.
  /// [width] is the total available terminal width (the box occupies width-2
  /// for the outer border characters).
  List<String> renderBox({required int width}) {
    final int boxWidth = max(width - 2, 10);
    final String inputLine = renderSearchInput(
      query,
      cursorPos,
      isFocused: focused,
      boxWidth: boxWidth,
    );
    final int pad = max(0, boxWidth - displayWidth(inputLine));
    final inner = '$inputLine${' ' * pad}';
    return [
      '╭${'─' * boxWidth}╮',
      '│$inner│',
      '╰${'─' * boxWidth}╯',
    ];
  }
}

// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// Path input state — text editing + Tab file path completion
// ---------------------------------------------------------------------------

/// Result of [PathInputState.handleKey].
enum PathInputResult {
  /// Key consumed, text changed (caller should re-render).
  textChanged,

  /// Key consumed, only cursor moved (caller should re-render).
  cursorMoved,

  /// Tab pressed — completion resolved (caller should re-render).
  tabCompleted,

  /// Enter pressed — user submitted the path.
  submitted,

  /// Escape pressed — user cancelled.
  cancelled,

  /// Key not handled.
  ignored,
}

/// Manages path text editing, cursor position, and Tab file-path completion.
class PathInputState {
  PathInputState([String initialText = ''])
    : _chars = initialText.characters.toList(),
      cursorPos = initialText.characters.length;

  List<String> _chars;
  int cursorPos;

  // Tab completion state.
  List<String> _completions = [];
  int _completionIndex = -1;
  bool _tabActive = false;

  /// The current text.
  String get text => _chars.join();

  set text(String value) {
    _chars = value.characters.toList();
    cursorPos = _chars.length;
    _resetCompletions();
  }

  /// Current completion candidates (empty when no Tab cycle is active).
  List<String> get completions => _tabActive ? _completions : const [];

  /// Index of the highlighted completion, or -1 if none.
  int get completionIndex => _tabActive ? _completionIndex : -1;

  /// Processes a [KeyEvent] and returns what happened.
  PathInputResult handleKey(KeyEvent key) {
    switch (key) {
      case Tab():
        return _handleTab();

      case Enter():
        _resetCompletions();
        return PathInputResult.submitted;

      case Escape():
        if (_tabActive) {
          _resetCompletions();
          return PathInputResult.textChanged;
        }
        return PathInputResult.cancelled;

      case CharKey(:final char):
        _chars.insert(cursorPos, char);
        cursorPos++;
        _resetCompletions();
        return PathInputResult.textChanged;

      case Space():
        _chars.insert(cursorPos, ' ');
        cursorPos++;
        _resetCompletions();
        return PathInputResult.textChanged;

      case Backspace():
        if (cursorPos > 0) {
          _chars.removeAt(cursorPos - 1);
          cursorPos--;
          _resetCompletions();
          return PathInputResult.textChanged;
        }
        return PathInputResult.ignored;

      case Delete():
        if (cursorPos < _chars.length) {
          _chars.removeAt(cursorPos);
          _resetCompletions();
          return PathInputResult.textChanged;
        }
        return PathInputResult.ignored;

      case ArrowUp():
        if (_tabActive && _completions.isNotEmpty) {
          _completionIndex = (_completionIndex - 1) % _completions.length;
          _applyCompletion(_completions[_completionIndex]);
          return PathInputResult.tabCompleted;
        }
        return PathInputResult.ignored;

      case ArrowDown():
        if (_tabActive && _completions.isNotEmpty) {
          _completionIndex = (_completionIndex + 1) % _completions.length;
          _applyCompletion(_completions[_completionIndex]);
          return PathInputResult.tabCompleted;
        }
        return PathInputResult.ignored;

      case ArrowLeft():
        if (cursorPos > 0) {
          cursorPos--;
          _resetCompletions();
          return PathInputResult.cursorMoved;
        }
        return PathInputResult.ignored;

      case ArrowRight():
        if (_tabActive && _completions.isNotEmpty) {
          // Accept the current completion and dismiss the list.
          _resetCompletions();
          // If accepted path is a directory, auto-trigger new Tab cycle.
          if (text.endsWith(p.separator) || text.endsWith('/')) {
            return _handleTab();
          }
          return PathInputResult.tabCompleted;
        }
        if (cursorPos < _chars.length) {
          cursorPos++;
          return PathInputResult.cursorMoved;
        }
        return PathInputResult.ignored;

      case Home():
        cursorPos = 0;
        _resetCompletions();
        return PathInputResult.cursorMoved;

      case End():
        cursorPos = _chars.length;
        _resetCompletions();
        return PathInputResult.cursorMoved;

      case ScrollUp() || ScrollDown():
        return PathInputResult.ignored;
    }
  }

  PathInputResult _handleTab() {
    if (_tabActive && _completions.isNotEmpty) {
      // Cycle to next completion.
      _completionIndex = (_completionIndex + 1) % _completions.length;
      _applyCompletion(_completions[_completionIndex]);
      return PathInputResult.tabCompleted;
    }

    // First Tab press — resolve completions.
    _completions = resolveCompletions(text);
    if (_completions.isEmpty) {
      return PathInputResult.ignored;
    }

    _tabActive = true;

    if (_completions.length == 1) {
      // Single match — complete inline.
      _completionIndex = 0;
      _applyCompletion(_completions[0]);
      _tabActive = false;
      _completions = [];
      _completionIndex = -1;
      return PathInputResult.tabCompleted;
    }

    // Multiple matches — complete longest common prefix.
    final String prefix = _longestCommonPrefix(_completions);
    if (prefix.length > text.length) {
      _applyCompletion(prefix);
    }
    _completionIndex = 0;
    return PathInputResult.tabCompleted;
  }

  void _applyCompletion(String completed) {
    _chars = completed.characters.toList();
    cursorPos = _chars.length;
  }

  void _resetCompletions() {
    _tabActive = false;
    _completions = [];
    _completionIndex = -1;
  }

  /// Resolves file system completions for [path].
  ///
  /// Exposed as a static-like method so tests can exercise it directly.
  @visibleForTesting
  static List<String> resolveCompletions(String path) {
    if (path.isEmpty) return [];

    // Expand ~ to home directory.
    var expanded = path;
    final String home = Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'] ?? '';
    if (expanded.startsWith('~')) {
      expanded = home + expanded.substring(1);
    }

    // Split into directory + partial filename.
    String dirPath;
    String partial;
    if (expanded.endsWith(p.separator) || expanded.endsWith('/')) {
      dirPath = expanded;
      partial = '';
    } else {
      dirPath = p.dirname(expanded);
      partial = p.basename(expanded);
    }

    final dir = Directory(dirPath);
    if (!dir.existsSync()) return [];

    final String lowerPartial = partial.toLowerCase();
    final matches = <String>[];

    try {
      for (final FileSystemEntity entity in dir.listSync()) {
        final String name = p.basename(entity.path);
        if (!name.toLowerCase().startsWith(lowerPartial)) continue;

        String fullPath = p.join(dirPath, name);
        // Re-apply ~ prefix if the user typed it.
        if (path.startsWith('~') && home.isNotEmpty && fullPath.startsWith(home)) {
          fullPath = '~${fullPath.substring(home.length)}';
        }
        if (entity is Directory) {
          fullPath = '$fullPath${p.separator}';
        }
        matches.add(fullPath);
      }
    } on FileSystemException {
      return [];
    }

    matches.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return matches;
  }

  static String _longestCommonPrefix(List<String> strings) {
    if (strings.isEmpty) return '';
    String prefix = strings[0];
    for (var i = 1; i < strings.length; i++) {
      while (!strings[i].toLowerCase().startsWith(prefix.toLowerCase())) {
        prefix = prefix.substring(0, prefix.length - 1);
        if (prefix.isEmpty) return '';
      }
    }
    // Use the casing from the first match up to prefix length.
    return strings[0].substring(0, prefix.length);
  }
}
