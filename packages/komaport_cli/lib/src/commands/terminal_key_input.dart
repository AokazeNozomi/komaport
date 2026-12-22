import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:komaport_cli/src/commands/terminal_ui.dart';
import 'package:komaport_cli/src/commands/win_console_stub.dart'
    if (dart.library.ffi) 'package:komaport_cli/src/commands/win_console_native.dart';
import 'package:meta/meta.dart';

// Key input
// ---------------------------------------------------------------------------

sealed class KeyEvent {}

class ArrowUp extends KeyEvent {}

class ArrowDown extends KeyEvent {}

class ArrowLeft extends KeyEvent {}

class ArrowRight extends KeyEvent {}

class Home extends KeyEvent {}

class End extends KeyEvent {}

class Enter extends KeyEvent {}

class Escape extends KeyEvent {}

class Space extends KeyEvent {}

class Tab extends KeyEvent {}

class Backspace extends KeyEvent {}

class Delete extends KeyEvent {}

class ScrollUp extends KeyEvent {}

class ScrollDown extends KeyEvent {}

class CharKey extends KeyEvent {
  CharKey(this.char);
  final String char;
}

/// Whether stdin is attached to a fully functional interactive terminal.
///
/// Checks both `hasTerminal` and that raw mode actually works, since some
/// environments (e.g. MSYS on Windows) report `hasTerminal = true` but
/// fail on `echoMode=`.
///
/// The result is cached after the first successful check -- a terminal that
/// was available once won't disappear mid-session, and on MSYS/Windows the
/// probe can fail after a previous stdin subscription has been cancelled.
bool? _hasTerminalCached;
bool get hasTerminal {
  if (_hasTerminalCached ?? false) return true;
  try {
    if (!stdin.hasTerminal) return false;
    // Probe that raw mode actually works.
    final bool saved = stdin.echoMode;
    stdin.echoMode = saved;
    _hasTerminalCached = true;
    return true;
  } on StdinException {
    return false;
  }
}

/// Lazily-initialized broadcast wrapper around `stdin`.
///
/// `stdin` is a single-subscription stream -- once a subscription is cancelled,
/// calling `listen` again throws "Stream has already been listened to".
/// Wrapping it in `asBroadcastStream` allows independent subscribe/cancel
/// cycles across multiple [KeyInput] instances (parent / child screens).
Stream<List<int>>? _stdinBroadcast;
StreamSubscription<List<int>>? _stdinSub;
Stream<List<int>> get _broadcastStdin =>
    _stdinBroadcast ??= stdin.asBroadcastStream(onListen: (sub) => _stdinSub = sub);

class KeyInput {
  KeyInput() : _inputStream = null;

  /// Test-only constructor that uses [inputStream] instead of stdin.
  @visibleForTesting
  KeyInput.withStream(Stream<List<int>> inputStream) : _inputStream = inputStream;

  final Stream<List<int>>? _inputStream;
  final _controller = StreamController<KeyEvent>.broadcast();
  StreamSubscription<List<int>>? _sub;

  // Buffer for reassembling escape sequences split across multiple reads
  // (common on MSYS/mintty where ESC [ B may arrive as [0x1b] then [0x5b, 0x42]).
  List<int> _escBuffer = [];
  Timer? _escTimer;

  // Buffer for reassembling multi-byte UTF-8 sequences split across reads
  // (e.g. Korean 격 = 3 bytes [0xEA, 0xB2, 0xA9] may arrive in separate chunks).
  List<int> _utf8Buffer = [];
  Timer? _utf8Timer;

  Stream<KeyEvent> get stream => _controller.stream;

  void start() {
    if (_inputStream != null) {
      _sub = _inputStream.listen(_parseBytes);
      return;
    }
    if (!hasTerminal) {
      throw StateError(
        'Interactive terminal required. Use --non-interactive or pipe to a TTY.',
      );
    }
    enableVirtualTerminalInput();
    try {
      stdin.echoMode = false;
      stdin.lineMode = false;
    } on StdinException {
      // Already in raw mode from a parent screen.
    }
    // Enable SGR extended mouse mode for scroll wheel detection.
    stdout.write('\x1b[?1000h\x1b[?1006h');
    _sub = _broadcastStdin.listen(_parseBytes);
  }

  void dispose() {
    _escTimer?.cancel();
    _escTimer = null;
    if (_escBuffer.isNotEmpty) {
      _processBytes(_escBuffer);
      _escBuffer = [];
    }
    _utf8Timer?.cancel();
    _utf8Timer = null;
    _decodeAndEmitUtf8();
    _sub?.cancel();
    _controller.close();
    // Disable mouse tracking before restoring console mode.
    if (_inputStream == null) {
      stdout.write('\x1b[?1000l\x1b[?1006l');
    }
    restoreConsoleMode();
    try {
      stdin.echoMode = true;
      stdin.lineMode = true;
    } on StdinException {
      // Terminal may already be restored.
    }
  }

  void _parseBytes(List<int> bytes) {
    if (_controller.isClosed) return;

    _escTimer?.cancel();
    _escTimer = null;

    // Prepend any buffered escape prefix.
    final List<int> combined;
    if (_escBuffer.isNotEmpty) {
      combined = [..._escBuffer, ...bytes];
      _escBuffer = [];
    } else {
      combined = bytes;
    }

    // Buffer partial escape sequences and wait for more bytes.
    if (combined.length == 1 && combined[0] == 0x1b) {
      _escBuffer = combined.toList();
      _escTimer = Timer(const Duration(milliseconds: 50), _flushEscBuffer);
      return;
    }
    if (combined.length == 2 && combined[0] == 0x1b && combined[1] == 0x5b) {
      _escBuffer = combined.toList();
      _escTimer = Timer(const Duration(milliseconds: 50), _flushEscBuffer);
      return;
    }
    // Buffer ESC [ <digit> waiting for ~ (e.g. Delete = ESC [ 3 ~).
    if (combined.length == 3 &&
        combined[0] == 0x1b &&
        combined[1] == 0x5b &&
        combined[2] >= 0x30 &&
        combined[2] <= 0x39) {
      _escBuffer = combined.toList();
      _escTimer = Timer(const Duration(milliseconds: 50), _flushEscBuffer);
      return;
    }
    // Buffer SGR mouse sequences: ESC [ < ... (digits/semicolons) waiting for
    // M or m terminator.
    if (combined.length >= 3 && combined[0] == 0x1b && combined[1] == 0x5b && combined[2] == 0x3c) {
      // Check if the sequence has a terminator (M=0x4d or m=0x6d).
      final bool hasTerminator = combined.length > 3 && (combined.last == 0x4d || combined.last == 0x6d);
      if (!hasTerminator) {
        _escBuffer = combined.toList();
        _escTimer = Timer(const Duration(milliseconds: 50), _flushEscBuffer);
        return;
      }
    }

    _processBytes(combined);
  }

  void _flushEscBuffer() {
    if (_escBuffer.isNotEmpty) {
      final List<int> flushed = _escBuffer;
      _escBuffer = [];
      _processBytes(flushed);
    }
  }

  void _processBytes(List<int> bytes) {
    if (_controller.isClosed) return;

    if (bytes.length >= 3 && bytes[0] == 0x1b && bytes[1] == 0x5b) {
      // SGR mouse sequences: ESC [ < button ; x ; y M/m
      if (bytes[2] == 0x3c) {
        _parseSgrMouse(bytes);
        return;
      }
      // ESC [ <digit> ~ sequences (e.g. Delete = ESC [ 3 ~).
      if (bytes.length >= 4 && bytes[3] == 0x7e) {
        switch (bytes[2]) {
          case 0x33:
            _controller.add(Delete());
        }
        return;
      }
      switch (bytes[2]) {
        case 0x41:
          _controller.add(ArrowUp());
        case 0x42:
          _controller.add(ArrowDown());
        case 0x43:
          _controller.add(ArrowRight());
        case 0x44:
          _controller.add(ArrowLeft());
        case 0x46:
          _controller.add(End());
        case 0x48:
          _controller.add(Home());
      }
      return;
    }

    if (bytes.length == 1) {
      final int byte = bytes[0];
      switch (byte) {
        case 0x09:
          _controller.add(Tab());
        case 0x0d:
          _controller.add(Enter());
        case 0x1b:
          _controller.add(Escape());
        case 0x20:
          _controller.add(Space());
        case 0x08 || 0x7f:
          _controller.add(Backspace());
        default:
          if (byte >= 0x20 && byte < 0x7f) {
            _controller.add(CharKey(String.fromCharCode(byte)));
          } else if (byte >= 0x80) {
            // High byte — part of a multi-byte UTF-8 sequence.
            _bufferUtf8(bytes);
          }
      }
      return;
    }

    // Multi-byte UTF-8 printable characters.
    if (bytes.isNotEmpty && bytes[0] != 0x1b) {
      _bufferUtf8(bytes);
    }
  }

  /// Parses SGR extended mouse protocol: ESC [ < button ; x ; y M/m
  /// Only emits ScrollUp (button 64) and ScrollDown (button 65) press events.
  void _parseSgrMouse(List<int> bytes) {
    // Payload starts after ESC [ < (index 3) and ends before M/m terminator.
    if (bytes.length < 5) return;
    final int terminator = bytes.last;
    // Only handle press events (M), ignore releases (m).
    if (terminator != 0x4d) return;
    final payload = String.fromCharCodes(bytes, 3, bytes.length - 1);
    final List<String> parts = payload.split(';');
    if (parts.isEmpty) return;
    final int? button = int.tryParse(parts[0]);
    switch (button) {
      case 64:
        _controller.add(ScrollUp());
      case 65:
        _controller.add(ScrollDown());
    }
  }

  /// Returns the expected total byte count for a UTF-8 sequence starting with
  /// [leadByte], or 0 if it is not a multi-byte lead byte.
  static int _utf8ExpectedLength(int leadByte) {
    if (leadByte & 0xE0 == 0xC0) return 2; // 110xxxxx
    if (leadByte & 0xF0 == 0xE0) return 3; // 1110xxxx (CJK lives here)
    if (leadByte & 0xF8 == 0xF0) return 4; // 11110xxx
    return 0;
  }

  void _bufferUtf8(List<int> bytes) {
    _utf8Buffer.addAll(bytes);
    _utf8Timer?.cancel();

    final int expected = _utf8ExpectedLength(_utf8Buffer.first);
    if (expected > 0 && _utf8Buffer.length < expected) {
      // Incomplete sequence — wait for more bytes.
      _utf8Timer = Timer(const Duration(milliseconds: 50), _flushUtf8Buffer);
      return;
    }

    _decodeAndEmitUtf8();
  }

  void _decodeAndEmitUtf8() {
    if (_utf8Buffer.isEmpty) return;
    _utf8Timer?.cancel();
    final List<int> bytes = _utf8Buffer;
    _utf8Buffer = [];
    try {
      final String char = utf8.decode(bytes);
      if (char.isNotEmpty) _controller.add(CharKey(char));
    } on FormatException {
      // Malformed UTF-8 — discard.
    }
  }

  void _flushUtf8Buffer() {
    if (_utf8Buffer.isNotEmpty) _decodeAndEmitUtf8();
  }
}

// ---------------------------------------------------------------------------
// TerminalContext — bundles all terminal I/O for composable screens
// ---------------------------------------------------------------------------

class TerminalContext {
  /// Production -- uses real stdin/stdout, installs SIGINT handler.
  TerminalContext() : _output = stdout, _widthOverride = null, _heightOverride = null {
    _keyInput = KeyInput();
    _keyInput.start();
    _sigintSub = ProcessSignal.sigint.watch().listen((_) {
      showCursor();
      try {
        stdin.echoMode = true;
        stdin.lineMode = true;
      } on StdinException {
        // Already restored.
      }
      exit(130);
    });
  }

  /// Test -- injected I/O, no SIGINT, no raw mode.
  @visibleForTesting
  TerminalContext.test({
    required this._output,
    required Stream<List<int>> inputStream,
    int width = 80,
    int height = 24,
  }) : _widthOverride = width,
       _heightOverride = height {
    _keyInput = KeyInput.withStream(inputStream);
    _keyInput.start();
  }

  final StringSink _output;
  final int? _widthOverride;
  final int? _heightOverride;
  late final KeyInput _keyInput;
  StreamSubscription<ProcessSignal>? _sigintSub;

  KeyInput get keyInput => _keyInput;

  int get width {
    if (_widthOverride != null) return _widthOverride;
    try {
      return stdout.terminalColumns;
    } on StdoutException {
      return 80;
    }
  }

  int get height {
    if (_heightOverride != null) return _heightOverride;
    try {
      return stdout.terminalLines;
    } on StdoutException {
      return 24;
    }
  }

  // Terminal control (write ANSI to output sink).
  void hideCursor() => _output.write('\x1b[?25l');
  void showCursor() => _output.write('\x1b[?25h');
  void moveCursorUp(int n) {
    if (n > 0) _output.write('\x1b[${n}A');
  }

  void clearDown() => _output.write('\x1b[J');
  void write(String s) => _output.write(s);
  void writeln(String s) => _output.writeln(s);

  void dispose() {
    _keyInput.dispose();
    _sigintSub?.cancel();
    _sigintSub = null;
    _stdinSub?.cancel();
    _stdinBroadcast = null;
  }
}

// ---------------------------------------------------------------------------
// Screen region -- flicker-free re-rendering
// ---------------------------------------------------------------------------

class ScreenRegion {
  ScreenRegion(this._context);
  final TerminalContext _context;
  int _renderedLines = 0;

  void render(List<String> lines) {
    final int width = _context.width;
    if (_renderedLines > 0) {
      _context.moveCursorUp(_renderedLines);
    }
    _context.clearDown();
    for (final line in lines) {
      _context.writeln(truncate(line, width));
    }
    _renderedLines = lines.length;
  }

  void clear() {
    if (_renderedLines > 0) {
      _context.moveCursorUp(_renderedLines);
      _context.clearDown();
      _renderedLines = 0;
    }
  }
}
