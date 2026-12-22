import 'dart:async';

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:komaport/app/app.dart';
import 'package:komaport/features/migration/runtime_bootstrap.dart';
import 'package:komaport/features/settings/settings_controller.dart';
import 'package:komaport_ui/komaport_ui.dart';
import 'package:riverpod/misc.dart' show Override;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiquidGlassWidgets.initialize();

  if (!kIsWeb && _isDesktopTarget()) {
    await windowManager.ensureInitialized();
    const options = WindowOptions(
      size: Size(1180, 780),
      minimumSize: Size(420, 620),
      center: true,
      title: 'KomaPort',
    );
    await windowManager.waitUntilReadyToShow(options, () async {
      await windowManager.show();
      await windowManager.focus();
    });
  }

  final SharedPreferences prefs = await SharedPreferences.getInstance();
  final List<Override> runtimeOverrides = await startPlatformRuntimeOverrides();

  runApp(
    ProviderScope(
      overrides: <Override>[
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...runtimeOverrides,
      ],
      child: const KomaPortApp(),
    ),
  );
}

bool _isDesktopTarget() =>
    defaultTargetPlatform == TargetPlatform.windows ||
    defaultTargetPlatform == TargetPlatform.macOS ||
    defaultTargetPlatform == TargetPlatform.linux;
