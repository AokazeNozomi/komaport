import 'dart:convert';
import 'dart:io' as io;

import 'package:args/command_runner.dart';
import 'package:characters/characters.dart';
import 'package:komaport_cli/komaport_cli.dart';
import 'package:komaport_cli/src/commands/terminal_ui.dart';
import 'package:source_runtime/source_runtime.dart' show Redactor, isSecretLikeSettingKey;

export 'package:komaport_core/komaport_core.dart' show autoAcceptMatches;

/// The user's extension settings: the `--settings` file, then each
/// `--setting EXTENSION_ID=KEY=VALUE` over it. Malformed input is a usage
/// error.
UserExtensionSettings readUserSettings(String? path, List<String> flags) {
  try {
    var settings = UserExtensionSettings();
    if (path != null) {
      final file = io.File(path);
      if (!file.existsSync()) throw FormatException('Settings file not found: $path');
      final Object? json = jsonDecode(file.readAsStringSync());
      if (json is! Map<String, Object?>) throw const FormatException('A settings file must hold a JSON object');
      settings = UserExtensionSettings.fromJson(json);
    }
    for (final flag in flags) {
      settings = settings.withFlag(flag);
    }
    return settings;
  } on FormatException catch (e) {
    throw UsageException('Invalid extension settings: ${e.message}', '');
  }
}

/// Registers every secret in [settings] with [redactor]: each extension's
/// package-wide and source-scoped secrets and the string values of
/// secret-like value keys ([isSecretLikeSettingKey]).
void registerUserSettingSecrets(UserExtensionSettings settings, Redactor redactor) {
  for (final String id in settings.extensionIds) {
    settings
        .snapshotFor(UnisourceCatalogEntry(id: id, name: id, ecosystem: '', version: '', cacheKey: id))
        .allSecretValues
        .forEach(redactor.addSecret);
  }
}

/// Asks whether to trust a first-seen or changed repository fingerprint.
Future<TrustDecision> readTrustDecision(TerminalContext context, RepositoryTrustRequest request) async {
  context.write(
    '${request.isChange ? 'The signing fingerprint changed' : 'First time seeing this repository'}: '
    '${request.repository} (${request.ecosystem})\r\n'
    '  fingerprint: ${request.fingerprint}\r\n'
    '${request.isChange ? '  previously:  ${request.previousFingerprint}\r\n' : ''}'
    'Trust it? [y] once / [a] always / [N] no ',
  );
  await for (final KeyEvent key in context.keyInput.stream) {
    final TrustDecision? decision = switch (key) {
      CharKey(char: 'y' || 'Y') => TrustDecision.trustOnce,
      CharKey(char: 'a' || 'A') => TrustDecision.trustAndRemember,
      CharKey(char: 'n' || 'N') || Enter() || Escape() => TrustDecision.reject,
      _ => null,
    };
    if (decision != null) {
      context.write('${decision.name}\r\n');
      return decision;
    }
  }
  return TrustDecision.reject;
}

/// Shows the partial-conversion report and asks whether to accept it.
Future<bool> readAcceptPartial(TerminalContext context, ConversionReport report) async {
  final region = ScreenRegion(context);
  final List<String> lines = report.describe();
  final int room = context.height - 3;
  region.render(<String>[
    ...lines.take(room).map((String l) => truncate(l, context.width)),
    if (lines.length > room) dim('… ${lines.length - room} more lines (printed after the conversion)'),
    bold('This conversion is partial. Write it anyway? [y/N]'),
  ]);
  final bool accepted = await readYesNo(context);
  region.clear();
  return accepted;
}

/// Reads a single y/n keypress from [KeyInput] in raw mode.
Future<bool> readYesNo(TerminalContext context) async {
  await for (final KeyEvent key in context.keyInput.stream) {
    if (key is CharKey) {
      final String ch = key.char.toLowerCase();
      if (ch == 'y') return true;
      if (ch == 'n') return false;
    }
    if (key is Enter) return false; // default = No
    if (key is Escape) return false;
  }
  return false;
}

bool isSameBackupFormat(BackupFormat source, BackupFormat target) =>
    source == target || (source is Tachiyomi && target is Tachiyomi);

/// Reads a file path from the user with Tab completion support.
///
/// Renders a prompt line with an inverse-video block cursor and shows
/// completion candidates when multiple Tab matches exist.
/// Returns `null` on Escape; returns [defaultValue] (or `''`) on empty Enter.
Future<String?> readPathInput(
  TerminalContext context, {
  String prompt = '',
  String? defaultValue,
}) async {
  final state = PathInputState(defaultValue ?? '');
  final region = ScreenRegion(context);
  const maxCompletionRows = 8;

  void render() {
    final lines = <String>[];
    lines.add(_renderPathInput(prompt, state, context.width));
    // Show completion candidates below the input line.
    final List<String> completions = state.completions;
    if (completions.isNotEmpty) {
      final int count = completions.length.clamp(0, maxCompletionRows);
      for (var i = 0; i < count; i++) {
        final String entry = completions[i];
        final String label = truncate(entry, context.width - 2);
        if (i == state.completionIndex) {
          lines.add(green('❯ $label'));
        } else {
          lines.add('  $label');
        }
      }
      if (completions.length > maxCompletionRows) {
        lines.add(dim('  … ${completions.length - maxCompletionRows} more'));
      }
    }
    region.render(lines);
  }

  context.hideCursor();
  render();

  await for (final KeyEvent key in context.keyInput.stream) {
    final PathInputResult result = state.handleKey(key);
    switch (result) {
      case PathInputResult.submitted:
        region.clear();
        context.showCursor();
        final String text = state.text.trim();
        final String resolved = text.isEmpty ? (defaultValue ?? '') : text;
        context.write('$prompt$resolved\r\n');
        return resolved;
      case PathInputResult.cancelled:
        region.clear();
        context.showCursor();
        context.write('$prompt\r\n');
        return null;
      case PathInputResult.textChanged:
      case PathInputResult.cursorMoved:
      case PathInputResult.tabCompleted:
        render();
      case PathInputResult.ignored:
        break;
    }
  }
  context.showCursor();
  return null;
}

/// Renders the path input line with an inverse-video block cursor.
String _renderPathInput(String prompt, PathInputState state, int width) {
  final String text = state.text;
  final int cursorPos = state.cursorPos;
  final int promptWidth = displayWidth(prompt);
  final int availableWidth = width - promptWidth;

  if (availableWidth <= 0) return truncate(prompt, width);

  final List<String> chars = text.characters.toList();
  final int clampedPos = cursorPos.clamp(0, chars.length);

  final buf = StringBuffer(prompt);
  var col = 0;
  for (var i = 0; i < chars.length; i++) {
    final int gw = displayWidth(chars[i]);
    if (col + gw > availableWidth) break;
    if (i == clampedPos) {
      buf.write('\x1b[7m${chars[i]}\x1b[27m');
    } else {
      buf.write(chars[i]);
    }
    col += gw;
  }
  if (clampedPos == chars.length && col < availableWidth) {
    buf.write('\x1b[7m \x1b[27m');
  }

  return buf.toString();
}

/// Reads a line of text from [KeyInput] in raw mode, echoing characters.
/// Returns `null` on Escape; returns [defaultValue] (or `''`) on empty Enter.
Future<String?> readLineInput(
  TerminalContext context, {
  String prompt = '',
  String? defaultValue,
}) async {
  final buf = StringBuffer();
  final String defaultHint = defaultValue != null ? dim(' ($defaultValue)') : '';
  context.write('$prompt$defaultHint');

  await for (final KeyEvent key in context.keyInput.stream) {
    switch (key) {
      case Escape():
        context.write('\r\n');
        return null;
      case Enter():
        context.write('\r\n');
        final String text = buf.toString().trim();
        return text.isEmpty ? (defaultValue ?? '') : text;
      case Backspace():
        if (buf.isNotEmpty) {
          context.write('\x08 \x08');
          final s = buf.toString();
          buf.clear();
          buf.write(s.substring(0, s.length - 1));
        }
      case CharKey(:final char):
        buf.write(char);
        context.write(char);
      default:
        break;
    }
  }
  return null;
}
