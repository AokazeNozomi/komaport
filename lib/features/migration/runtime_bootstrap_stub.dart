import 'package:riverpod/misc.dart' show Override;

/// Web / non-IO fallback: portable backup codecs run directly in-browser with
/// no native worker process bootstrap required.
Future<List<Override>> startPlatformRuntimeOverrides() async => const <Override>[];
