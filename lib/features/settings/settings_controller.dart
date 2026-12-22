import 'dart:convert';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App-wide shared preferences provider overridden at startup.
final Provider<SharedPreferences> sharedPreferencesProvider = Provider<SharedPreferences>(
  (Ref ref) => throw UnimplementedError('sharedPreferencesProvider must be overridden at startup'),
);

enum ThemePreference {
  system,
  light,
  dark;

  ThemeMode toThemeMode() => switch (this) {
    ThemePreference.system => ThemeMode.system,
    ThemePreference.light => ThemeMode.light,
    ThemePreference.dark => ThemeMode.dark,
  };

  String get label => switch (this) {
    ThemePreference.system => 'System',
    ThemePreference.light => 'Light',
    ThemePreference.dark => 'Dark',
  };
}

@immutable
final class AppSettings {
  const AppSettings({
    this.theme = ThemePreference.system,
    this.adultContentConfirmed = false,
  });

  static const String prefsKey = 'komaport_settings_v1';

  final ThemePreference theme;
  final bool adultContentConfirmed;

  factory AppSettings.fromPrefs(SharedPreferences prefs) {
    final String? raw = prefs.getString(prefsKey);
    if (raw == null || raw.isEmpty) return const AppSettings();
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, Object?>) return const AppSettings();
      final themeName = decoded['theme'] as String?;
      final ThemePreference theme =
          ThemePreference.values.where((ThemePreference t) => t.name == themeName).firstOrNull ??
          ThemePreference.system;
      final adult = decoded['adultContentConfirmed'] == true;
      return AppSettings(theme: theme, adultContentConfirmed: adult);
    } on Object {
      return const AppSettings();
    }
  }

  AppSettings copyWith({
    ThemePreference? theme,
    bool? adultContentConfirmed,
  }) => AppSettings(
    theme: theme ?? this.theme,
    adultContentConfirmed: adultContentConfirmed ?? this.adultContentConfirmed,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'theme': theme.name,
    'adultContentConfirmed': adultContentConfirmed,
  };
}

final NotifierProvider<SettingsController, AppSettings> settingsControllerProvider =
    NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

final class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() {
    final SharedPreferences prefs = ref.watch(sharedPreferencesProvider);
    return AppSettings.fromPrefs(prefs);
  }

  Future<void> setTheme(ThemePreference theme) async {
    state = state.copyWith(theme: theme);
    await _persist();
  }

  Future<void> setAdultContentConfirmed(bool confirmed) async {
    state = state.copyWith(adultContentConfirmed: confirmed);
    await _persist();
  }

  Future<void> _persist() async {
    final SharedPreferences prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(AppSettings.prefsKey, jsonEncode(state.toJson()));
  }
}
