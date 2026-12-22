// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// Monochrome Liquid Glass color tokens and typography conventions for KomaPort,
/// aligned with Apple iOS 27 Liquid Glass guidelines where content (manga
/// covers and extension icons) provides the primary color on screen.
@immutable
final class KomaPalette extends ThemeExtension<KomaPalette> {
  const KomaPalette({
    required this.brightness,
    required this.backdropTop,
    required this.backdropMid,
    required this.backdropBottom,
    required this.backdropGlow,
    required this.surface,
    required this.surfaceSecondary,
    required this.surfaceHover,
    required this.sidebarTint,
    required this.sidebarSelection,
    required this.hairline,
    required this.glassRim,
    required this.labelPrimary,
    required this.labelSecondary,
    required this.labelTertiary,
    required this.accent,
    required this.accentOnPrimary,
    required this.success,
    required this.warning,
    required this.destructive,
  });

  factory KomaPalette.dark() => const KomaPalette(
    brightness: Brightness.dark,
    backdropTop: Color(0xFF0E1015),
    backdropMid: Color(0xFF07080B),
    backdropBottom: Color(0xFF030305),
    backdropGlow: Color(0x0BFFFFFF),
    surface: Color(0xFF1C1C1E),
    surfaceSecondary: Color(0xFF2C2C2E),
    surfaceHover: Color(0x14FFFFFF),
    sidebarTint: Color(0xB816171C),
    sidebarSelection: Color(0x1EFFFFFF),
    hairline: Color(0x22FFFFFF),
    glassRim: Color(0x2EFFFFFF),
    labelPrimary: Color(0xFFF5F5F7),
    labelSecondary: Color(0xFF8E8E93),
    labelTertiary: Color(0xFF636366),
    accent: Color(0xFF0A84FF),
    accentOnPrimary: Color(0xFFFFFFFF),
    success: Color(0xFF30D158),
    warning: Color(0xFFD99B26),
    destructive: Color(0xFFFF453A),
  );

  factory KomaPalette.light() => const KomaPalette(
    brightness: Brightness.light,
    backdropTop: Color(0xFFF8F9FC),
    backdropMid: Color(0xFFF0F2F7),
    backdropBottom: Color(0xFFE8ECF4),
    backdropGlow: Color(0x66FFFFFF),
    surface: Color(0xFFFFFFFF),
    surfaceSecondary: Color(0xFFF2F2F7),
    surfaceHover: Color(0x0A000000),
    sidebarTint: Color(0xCCFFFFFF),
    sidebarSelection: Color(0x12000000),
    hairline: Color(0x18000000),
    glassRim: Color(0xB8FFFFFF),
    labelPrimary: Color(0xFF1C1C1E),
    labelSecondary: Color(0xFF6E6E73),
    labelTertiary: Color(0xFF8E8E93),
    accent: Color(0xFF007AFF),
    accentOnPrimary: Color(0xFFFFFFFF),
    success: Color(0xFF248A3D),
    warning: Color(0xFFB27B16),
    destructive: Color(0xFFD70015),
  );

  final Brightness brightness;
  final Color backdropTop;
  final Color backdropMid;
  final Color backdropBottom;
  final Color backdropGlow;
  final Color surface;
  final Color surfaceSecondary;
  final Color surfaceHover;
  final Color sidebarTint;
  final Color sidebarSelection;
  final Color hairline;
  final Color glassRim;
  final Color labelPrimary;
  final Color labelSecondary;
  final Color labelTertiary;
  final Color accent;
  final Color accentOnPrimary;
  final Color success;
  final Color warning;
  final Color destructive;

  bool get isDark => brightness == Brightness.dark;

  /// Elevated grouped-sheet canvas matching Apple's modal/Form Sheet hierarchy:
  /// `#1C1C1E` (elevated `systemGroupedBackground`) in dark mode and `#F2F2F7`
  /// in light mode.
  Color get sheetBackground => isDark ? surface : surfaceSecondary;

  /// Elevated inset-grouped card fill inside a modal/Form Sheet:
  /// `#2C2C2E` (elevated `secondarySystemGroupedBackground`) in dark mode and
  /// `#FFFFFF` in light mode.
  Color get sheetCard => isDark ? surfaceSecondary : surface;

  // ignore: prefer_constructors_over_static_methods
  static KomaPalette of(BuildContext context) {
    final KomaPalette? ext = Theme.of(context).extension<KomaPalette>();
    if (ext != null) return ext;
    return Theme.of(context).brightness == Brightness.dark ? KomaPalette.dark() : KomaPalette.light();
  }

  @override
  KomaPalette copyWith({
    Brightness? brightness,
    Color? backdropTop,
    Color? backdropMid,
    Color? backdropBottom,
    Color? backdropGlow,
    Color? surface,
    Color? surfaceSecondary,
    Color? surfaceHover,
    Color? sidebarTint,
    Color? sidebarSelection,
    Color? hairline,
    Color? glassRim,
    Color? labelPrimary,
    Color? labelSecondary,
    Color? labelTertiary,
    Color? accent,
    Color? accentOnPrimary,
    Color? success,
    Color? warning,
    Color? destructive,
  }) => KomaPalette(
    brightness: brightness ?? this.brightness,
    backdropTop: backdropTop ?? this.backdropTop,
    backdropMid: backdropMid ?? this.backdropMid,
    backdropBottom: backdropBottom ?? this.backdropBottom,
    backdropGlow: backdropGlow ?? this.backdropGlow,
    surface: surface ?? this.surface,
    surfaceSecondary: surfaceSecondary ?? this.surfaceSecondary,
    surfaceHover: surfaceHover ?? this.surfaceHover,
    sidebarTint: sidebarTint ?? this.sidebarTint,
    sidebarSelection: sidebarSelection ?? this.sidebarSelection,
    hairline: hairline ?? this.hairline,
    glassRim: glassRim ?? this.glassRim,
    labelPrimary: labelPrimary ?? this.labelPrimary,
    labelSecondary: labelSecondary ?? this.labelSecondary,
    labelTertiary: labelTertiary ?? this.labelTertiary,
    accent: accent ?? this.accent,
    accentOnPrimary: accentOnPrimary ?? this.accentOnPrimary,
    success: success ?? this.success,
    warning: warning ?? this.warning,
    destructive: destructive ?? this.destructive,
  );

  @override
  KomaPalette lerp(covariant KomaPalette? other, double t) {
    if (other == null) return this;
    return KomaPalette(
      brightness: t < 0.5 ? brightness : other.brightness,
      backdropTop: Color.lerp(backdropTop, other.backdropTop, t)!,
      backdropMid: Color.lerp(backdropMid, other.backdropMid, t)!,
      backdropBottom: Color.lerp(backdropBottom, other.backdropBottom, t)!,
      backdropGlow: Color.lerp(backdropGlow, other.backdropGlow, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceSecondary: Color.lerp(surfaceSecondary, other.surfaceSecondary, t)!,
      surfaceHover: Color.lerp(surfaceHover, other.surfaceHover, t)!,
      sidebarTint: Color.lerp(sidebarTint, other.sidebarTint, t)!,
      sidebarSelection: Color.lerp(sidebarSelection, other.sidebarSelection, t)!,
      hairline: Color.lerp(hairline, other.hairline, t)!,
      glassRim: Color.lerp(glassRim, other.glassRim, t)!,
      labelPrimary: Color.lerp(labelPrimary, other.labelPrimary, t)!,
      labelSecondary: Color.lerp(labelSecondary, other.labelSecondary, t)!,
      labelTertiary: Color.lerp(labelTertiary, other.labelTertiary, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentOnPrimary: Color.lerp(accentOnPrimary, other.accentOnPrimary, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      destructive: Color.lerp(destructive, other.destructive, t)!,
    );
  }
}

/// Builds KomaPort's light and dark themes + calibrated Apple iOS 27
/// [GlassThemeData] and [CupertinoThemeData].
abstract final class KomaPortTheme {
  static ThemeData dark() => _build(KomaPalette.dark());

  static ThemeData light() => _build(KomaPalette.light());

  static GlassThemeData glassThemeData({Brightness? brightness}) => GlassThemeData.ios27(brightness: brightness);

  static CupertinoThemeData cupertinoTheme(Brightness brightness) {
    final p = brightness == Brightness.dark ? KomaPalette.dark() : KomaPalette.light();
    const baseText = CupertinoTextThemeData();
    return CupertinoThemeData(
      brightness: brightness,
      primaryColor: p.accent,
      primaryContrastingColor: p.accentOnPrimary,
      scaffoldBackgroundColor: p.backdropMid,
      barBackgroundColor: p.sidebarTint,
      textTheme: CupertinoTextThemeData(
        primaryColor: p.accent,
        textStyle: baseText.textStyle.copyWith(
          fontSize: 15,
          color: p.labelPrimary,
          letterSpacing: -0.15,
          decoration: TextDecoration.none,
        ),
        navTitleTextStyle: baseText.navTitleTextStyle.copyWith(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: p.labelPrimary,
          decoration: TextDecoration.none,
        ),
        navLargeTitleTextStyle: baseText.navLargeTitleTextStyle.copyWith(
          fontSize: 28,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.65,
          color: p.labelPrimary,
          decoration: TextDecoration.none,
        ),
        actionTextStyle: baseText.actionTextStyle.copyWith(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: p.accent,
          decoration: TextDecoration.none,
        ),
      ),
    );
  }

  static ThemeData _build(KomaPalette p) {
    final colorScheme = ColorScheme(
      brightness: p.brightness,
      primary: p.accent,
      onPrimary: p.accentOnPrimary,
      secondary: p.labelSecondary,
      onSecondary: p.surface,
      error: p.destructive,
      onError: p.accentOnPrimary,
      surface: p.surface,
      onSurface: p.labelPrimary,
      surfaceContainerHighest: p.surfaceSecondary,
      outline: p.hairline,
      outlineVariant: p.hairline,
    );

    final TextTheme baseText = p.isDark ? Typography.whiteCupertino : Typography.blackCupertino;
    final TextTheme textTheme = baseText.copyWith(
      headlineMedium: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.65,
        height: 1.18,
        color: p.labelPrimary,
      ),
      titleLarge: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.45,
        height: 1.22,
        color: p.labelPrimary,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        height: 1.3,
        color: p.labelPrimary,
      ),
      titleSmall: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
        height: 1.3,
        color: p.labelSecondary,
      ),
      bodyLarge: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.38,
        color: p.labelPrimary,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.38,
        color: p.labelPrimary,
      ),
      bodySmall: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        height: 1.35,
        color: p.labelSecondary,
      ),
      labelLarge: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.15,
        color: p.labelPrimary,
      ),
      labelMedium: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: p.labelSecondary,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: p.brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: p.backdropMid,
      dividerColor: p.hairline,
      textTheme: textTheme,
      cupertinoOverrideTheme: cupertinoTheme(p.brightness),
      iconTheme: IconThemeData(color: p.labelPrimary, size: 18),
      splashFactory: NoSplash.splashFactory,
      highlightColor: p.surfaceHover,
      hoverColor: p.surfaceHover,
      extensions: <ThemeExtension<dynamic>>[p],
    );
  }
}
