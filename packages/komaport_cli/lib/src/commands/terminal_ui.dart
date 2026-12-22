import 'dart:async';

import 'package:characters/characters.dart';

export 'terminal_inputs.dart';
export 'terminal_key_input.dart';

// ---------------------------------------------------------------------------
// ANSI helpers (pure functions — no I/O dependency)
// ---------------------------------------------------------------------------

String bold(String text) => '\x1b[1m$text\x1b[22m';
String dim(String text) => '\x1b[2m$text\x1b[22m';
String italic(String text) => '\x1b[3m$text\x1b[23m';
String yellow(String text) => '\x1b[33m$text\x1b[39m';
String green(String text) => '\x1b[32m$text\x1b[39m';
String cyan(String text) => '\x1b[36m$text\x1b[39m';

/// OSC 8 terminal hyperlink.
String hyperlink(String text, String url) => '\x1b]8;;$url\x1b\\$text\x1b]8;;\x1b\\';

final _ansiRe = RegExp(r'\x1b\][^\x1b]*\x1b\\|\x1b\[[0-9;]*[a-zA-Z]');

final _linkRe = RegExp(r'\[([^\]]+)\]\(([^)]+)\)');
final _boldRe = RegExp(r'\*\*(.+?)\*\*');
final _italicRe = RegExp(r'(?<!\*)\*(?!\*)(.+?)(?<!\*)\*(?!\*)');

/// Converts common markdown syntax in a single [line] to ANSI terminal escapes.
///
/// Handles `[text](url)` → clickable green hyperlink, `**text**` → bold,
/// `*text*` → italic. Processed in that order to avoid double-processing.
String renderMarkdown(String line) {
  String result = line.replaceAllMapped(_linkRe, (Match m) {
    return hyperlink(green(m[1]!), m[2]!);
  });
  result = result.replaceAllMapped(_boldRe, (Match m) => bold(m[1]!));
  result = result.replaceAllMapped(_italicRe, (Match m) => italic(m[1]!));
  return result;
}

/// Whether a Unicode code point occupies two terminal columns.
bool _isDoubleWidth(int rune) {
  return (rune >= 0x1100 && rune <= 0x115F) ||
      (rune >= 0x2E80 && rune <= 0x303E) ||
      (rune >= 0x3040 && rune <= 0x33BF) ||
      (rune >= 0x3400 && rune <= 0x4DBF) ||
      (rune >= 0x4E00 && rune <= 0x9FFF) ||
      (rune >= 0xA000 && rune <= 0xA4CF) ||
      (rune >= 0xAC00 && rune <= 0xD7AF) ||
      (rune >= 0xF900 && rune <= 0xFAFF) ||
      (rune >= 0xFE30 && rune <= 0xFE6F) ||
      (rune >= 0xFF01 && rune <= 0xFF60) ||
      (rune >= 0xFFE0 && rune <= 0xFFE6) ||
      (rune >= 0x1F300 && rune <= 0x1F9FF) ||
      (rune >= 0x20000 && rune <= 0x2FA1F);
}

/// Computes the terminal display width of [text], accounting for double-width
/// CJK / fullwidth characters and stripping ANSI escapes.
int displayWidth(String text) {
  final String plain = text.replaceAll(_ansiRe, '');
  var w = 0;
  for (final String g in plain.characters) {
    w += _isDoubleWidth(g.runes.first) ? 2 : 1;
  }
  return w;
}

/// Visible column count of [text] (ANSI-stripped, CJK-aware).
int visibleLength(String text) => displayWidth(text);

/// Word-wraps [text] to [width] columns, respecting existing newlines.
List<String> wordWrap(String text, int width) {
  final lines = <String>[];
  for (final String paragraph in text.split('\n')) {
    if (paragraph.isEmpty) {
      lines.add('');
      continue;
    }
    final List<String> words = paragraph.split(' ');
    var currentLine = StringBuffer();
    for (final word in words) {
      if (currentLine.isEmpty) {
        currentLine.write(word);
      } else if (displayWidth(currentLine.toString()) + 1 + displayWidth(word) <= width) {
        currentLine.write(' $word');
      } else {
        lines.add(currentLine.toString());
        currentLine = StringBuffer(word);
      }
    }
    if (currentLine.isNotEmpty) lines.add(currentLine.toString());
  }
  return lines;
}

/// Returns the number of lines [text] would occupy after word wrapping to
/// [width] columns.
int wrappedLineCount(String text, int width) => wordWrap(text, width).length;

/// Truncates [text] to [maxWidth] visible columns, appending "…" if needed.
String truncate(String text, int maxWidth) {
  if (maxWidth <= 0) return '';
  if (displayWidth(text) <= maxWidth) return text;
  final String plain = text.replaceAll(_ansiRe, '');
  final buf = StringBuffer();
  var w = 0;
  for (final String g in plain.characters) {
    final gw = _isDoubleWidth(g.runes.first) ? 2 : 1;
    if (w + gw > maxWidth - 1) break;
    buf.write(g);
    w += gw;
  }
  buf.write('…');
  return buf.toString();
}
// String similarity (Dice coefficient on character bigrams)
// ---------------------------------------------------------------------------

/// Computes a normalized similarity score (0.0–1.0) between [a] and [b] using
/// the Sørensen–Dice coefficient on character bigrams. Uses grapheme clusters
/// for correct CJK / emoji handling.
double diceCoefficient(String a, String b) {
  if (a == b) return 1.0;
  final List<String> aChars = a.characters.toList();
  final List<String> bChars = b.characters.toList();
  if (aChars.length < 2 || bChars.length < 2) return 0.0;
  final aBigrams = <String>{};
  for (var i = 0; i < aChars.length - 1; i++) {
    aBigrams.add('${aChars[i]}${aChars[i + 1]}');
  }
  var matches = 0;
  for (var i = 0; i < bChars.length - 1; i++) {
    if (aBigrams.remove('${bChars[i]}${bChars[i + 1]}')) matches++;
  }
  return 2 * matches / (aChars.length - 1 + bChars.length - 1);
}

// ---------------------------------------------------------------------------
// Spinner
// ---------------------------------------------------------------------------

class Spinner {
  static const _frames = ['⠋', '⠙', '⠹', '⠸', '⠼', '⠴', '⠦', '⠧', '⠇', '⠏'];
  int _index = 0;

  String get frame => _frames[_index++ % _frames.length];

  Timer? _timer;

  void start(void Function() onTick) {
    _timer = Timer.periodic(const Duration(milliseconds: 80), (_) => onTick());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }
}

// ---------------------------------------------------------------------------
