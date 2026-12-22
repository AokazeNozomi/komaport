// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:komaport/app/workspace_view.dart';
import 'package:komaport/features/settings/settings_controller.dart';
import 'package:komaport_ui/komaport_ui.dart';

/// Root Flutter widget wiring KomaPort's Monochrome Liquid Glass light/dark
/// theme, user theme preference, and adaptive workspace shell.
final class KomaPortApp extends ConsumerWidget {
  const KomaPortApp({
    this.navigatorKey,
    this.initialTab = 0,
    super.key,
  });

  final GlobalKey<NavigatorState>? navigatorKey;
  final int initialTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppSettings settings = ref.watch(settingsControllerProvider);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      title: 'KomaPort',
      restorationScopeId: 'komaport',
      theme: KomaPortTheme.light(),
      darkTheme: KomaPortTheme.dark(),
      themeMode: settings.theme.toThemeMode(),
      home: KomaPortWorkspaceView(initialTab: initialTab),
    );
  }
}
