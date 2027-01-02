import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_brand.dart';

/// Unified brand-aware Design System:
/// - **Zen v6 (Galerie Chroma)**: Pure gallery white (`#FFFFFF`), crisp ink (`#09090B`),
///   soft-white stadium pills (`#F4F4F5`), vivid Bauhaus color squares, and exact
///   editorial typography (`GalerieText` + `ROMWide` + `TgnSoftRound` + `NectoMono`).
/// - **Now**: Inter + Cormorant Garamond Italic warm paper / dark sanctuary.
class AppTheme {
  static const String themeModeSettingKey = 'theme_mode';
  static const String textScaleSettingKey = 'ui_text_scale';
  static const String autocorrectSettingKey = 'autocorrect_enabled';

  static final ValueNotifier<ThemeMode> modeNotifier =
      ValueNotifier<ThemeMode>(ThemeMode.light);
  static final ValueNotifier<double> textScaleNotifier =
      ValueNotifier<double>(1.0);
  static final ValueNotifier<bool> autocorrectNotifier =
      ValueNotifier<bool>(true);

  static bool get isNow => AppBrand.isNow;
  static bool get isDark => isNow && modeNotifier.value == ThemeMode.dark;
  static bool get autocorrectEnabled => autocorrectNotifier.value;

  static void setTextScale(double scale) {
    final clamped = scale.clamp(0.85, 1.35).toDouble();
    if ((textScaleNotifier.value - clamped).abs() > 0.001) {
      textScaleNotifier.value = clamped;
    }
  }

  static void setAutocorrect(bool enabled) {
    if (autocorrectNotifier.value != enabled) {
      autocorrectNotifier.value = enabled;
    }
  }

  static void setThemeMode(ThemeMode mode) {
    final effective = isNow ? mode : ThemeMode.light;
    if (modeNotifier.value != effective) {
      modeNotifier.value = effective;
    }
  }

  static void toggleThemeMode() {
    if (!isNow) {
      setThemeMode(ThemeMode.light);
      return;
    }
    setThemeMode(isDark ? ThemeMode.light : ThemeMode.dark);
  }

  static Color adaptiveAccent(Color color) => color;

  // Now signature accent tokens
  static const Color nowOrange = Color(0xFFFF6700);
  static const Color nowPeach = Color(0xFFFFAB6F);
  static const Color nowGlowLight = Color(0xFFFFB681);
  static const Color nowCream = Color(0xFFFFEED4);

  // Version 5 (Galerie Chroma) specific tokens
  static const Color pillFill = Color(0xFFF4F4F5);
  static const Color pillHover = Color(0xFFEAEAEF);
  static const Color doneCardBg = Color(0xFFE4E4E7);
  static const Color doneCardInk = Color(0xFF63636A);
  static const Color backCardBg = Color(0xFF000000);
  static const Color backCardInk = Color(0xFFFFFFFF);
  static const Color chromaDanger = Color(0xFFFF3B1F);
  static const Color chromaGreen = Color(0xFF00C853);

  static SystemUiOverlayStyle get systemOverlayStyle {
    final bg = systemBackground;
    return isDark
        ? SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
            systemNavigationBarColor: bg,
            systemNavigationBarIconBrightness: Brightness.light,
            systemNavigationBarContrastEnforced: false,
          )
        : SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.dark,
            statusBarBrightness: Brightness.light,
            systemNavigationBarColor: bg,
            systemNavigationBarIconBrightness: Brightness.dark,
            systemNavigationBarContrastEnforced: false,
          );
  }

  // ── Zen v6 Galerie Chroma palette (Pure White + Crisp Ink + #F4F4F5 Pills) ──
  static const Color _zenLightBg = Color(0xFFFFFFFF);
  static const Color _zenLightSurface = Color(0xFFFFFFFF);
  static const Color _zenLightSurfaceElevated = Color(0xFFF4F4F5);
  static const Color _zenLightQuaternary = Color(0xFFEAEAEF);
  static const Color _zenLightBorder = Color(0x1409090B);
  static const Color _zenLightBorderStrong = Color(0x2809090B);
  static const Color _zenLightGlass = Color(0xEBFFFFFF);
  static const Color _zenLightSeparator = Color(0x1409090B);
  static const Color _zenLightLabelPrimary = Color(0xFF09090B);
  static const Color _zenLightLabelSecondary = Color(0xFF767676);
  static const Color _zenLightLabelTertiary = Color(0xFF94949B);

  static const Color _zenDarkBg = Color(0xFF000000);
  static const Color _zenDarkSurface = Color(0xFF0E0E0E);
  static const Color _zenDarkSurfaceElevated = Color(0xFF161616);
  static const Color _zenDarkQuaternary = Color(0xFF242424);
  static const Color _zenDarkBorder = Color(0x16FFFFFF);
  static const Color _zenDarkBorderStrong = Color(0x28FFFFFF);
  static const Color _zenDarkGlass = Color(0xEB000000);
  static const Color _zenDarkSeparator = Color(0x14FFFFFF);
  static const Color _zenDarkLabelPrimary = Color(0xFFFFFFFF);
  static const Color _zenDarkLabelSecondary = Color(0xFF8A8A8A);
  static const Color _zenDarkLabelTertiary = Color(0xFF5A5A5A);

  // ── Now palette ────────────────────────────────────────────────────────────
  static const Color _nowDarkBg = Color(0xFF070707);
  static const Color _nowDarkSurface = Color(0xFF111012);
  static const Color _nowDarkSurfaceElevated = Color(0xFF1A171B);
  static const Color _nowDarkQuaternary = Color(0xFF262126);
  static const Color _nowDarkBorder = Color(0x1CFFEED4);
  static const Color _nowDarkBorderStrong = Color(0x33FFAB6F);
  static const Color _nowDarkGlass = Color(0xE6070707);
  static const Color _nowDarkSeparator = Color(0x1AFFEED4);
  static const Color _nowDarkLabelPrimary = Color(0xFFFFEED4);
  static const Color _nowDarkLabelSecondary = Color(0xA6FFEED4);
  static const Color _nowDarkLabelTertiary = Color(0x66FFEED4);

  static const Color _nowLightBg = Color(0xFFF6F1E8);
  static const Color _nowLightSurface = Color(0xFFFBF8F2);
  static const Color _nowLightSurfaceElevated = Color(0xFFEFE7DA);
  static const Color _nowLightQuaternary = Color(0xFFE5DAC9);
  static const Color _nowLightBorder = Color(0x181A1410);
  static const Color _nowLightBorderStrong = Color(0x301A1410);
  static const Color _nowLightGlass = Color(0xE6F6F1E8);
  static const Color _nowLightSeparator = Color(0x181A1410);
  static const Color _nowLightLabelPrimary = Color(0xFF1A1410);
  static const Color _nowLightLabelSecondary = Color(0xFF6B5F54);
  static const Color _nowLightLabelTertiary = Color(0xFF9B8E80);

  // Dynamic surface & border tokens
  static Color get systemBackground => isNow
      ? (isDark ? _nowDarkBg : _nowLightBg)
      : (isDark ? _zenDarkBg : _zenLightBg);
  static Color get secondarySystemBackground => isNow
      ? (isDark ? _nowDarkSurface : _nowLightSurface)
      : (isDark ? _zenDarkSurface : _zenLightSurface);
  static Color get tertiarySystemBackground => isNow
      ? (isDark ? _nowDarkSurfaceElevated : _nowLightSurfaceElevated)
      : (isDark ? _zenDarkSurfaceElevated : _zenLightSurfaceElevated);
  static Color get quaternarySystemFill => isNow
      ? (isDark ? _nowDarkQuaternary : _nowLightQuaternary)
      : (isDark ? _zenDarkQuaternary : _zenLightQuaternary);

  static Color get cardBorder => isNow
      ? (isDark ? _nowDarkBorder : _nowLightBorder)
      : (isDark ? _zenDarkBorder : _zenLightBorder);
  static Color get cardBorderStrong => isNow
      ? (isDark ? _nowDarkBorderStrong : _nowLightBorderStrong)
      : (isDark ? _zenDarkBorderStrong : _zenLightBorderStrong);
  static Color get glassFill => isNow
      ? (isDark ? _nowDarkGlass : _nowLightGlass)
      : (isDark ? _zenDarkGlass : _zenLightGlass);
  static Color get separator => isNow
      ? (isDark ? _nowDarkSeparator : _nowLightSeparator)
      : (isDark ? _zenDarkSeparator : _zenLightSeparator);

  static Color get background => systemBackground;
  static Color get surface => secondarySystemBackground;
  static Color get surfaceElevated => tertiarySystemBackground;
  static Color get divider => separator;

  static Color get labelPrimary => isNow
      ? (isDark ? _nowDarkLabelPrimary : _nowLightLabelPrimary)
      : (isDark ? _zenDarkLabelPrimary : _zenLightLabelPrimary);
  static Color get labelSecondary => isNow
      ? (isDark ? _nowDarkLabelSecondary : _nowLightLabelSecondary)
      : (isDark ? _zenDarkLabelSecondary : _zenLightLabelSecondary);
  static Color get labelTertiary => isNow
      ? (isDark ? _nowDarkLabelTertiary : _nowLightLabelTertiary)
      : (isDark ? _zenDarkLabelTertiary : _zenLightLabelTertiary);

  static Color get textPrimary => labelPrimary;
  static Color get textSecondary => labelSecondary;

  static Color get systemBlue =>
      isDark ? const Color(0xFFE4E4E7) : const Color(0xFF0047FF);
  static Color get systemGreen => isNow
      ? (isDark ? nowPeach : const Color(0xFFD45500))
      : chromaGreen;
  static Color get systemIndigo =>
      isDark ? const Color(0xFF818CF8) : const Color(0xFF6D28FF);
  static Color get systemOrange =>
      isNow ? nowOrange : const Color(0xFFFF5E0F);
  static Color get systemRed => chromaDanger;

  static Color get accent => isNow ? nowOrange : labelPrimary;
  static Color get accentSoft =>
      isDark ? const Color(0x14FFFFFF) : const Color(0x0D09090B);
  static Color get bubbleOutgoing => tertiarySystemBackground;
  static Color get bubbleIncoming => secondarySystemBackground;

  // ── Exact Version 5 Font Families ──────────────────────────────────────────
  static String get displayFont => isNow ? 'Inter' : 'GalerieText';
  static String get headingFont => isNow ? 'Inter' : 'GalerieText';
  static String get bodyFont => isNow ? 'Inter' : 'GalerieText';
  static const String kickerFont = 'ROMWide';
  static const String buttonFont = 'TgnSoftRound';
  static const String codeFont = 'NectoMono';
  static const String editorialFont = 'GalerieText';
  static const String monoFont = 'ROMWide';

  static TextStyle get editorialItalic => TextStyle(
        fontFamily: displayFont,
        fontStyle: FontStyle.italic,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.35,
        height: 1.12,
        color: labelPrimary,
      );

  /// Uppercase ROM Wide museum kicker (used for dates, hours, group headers, card metadata)
  static TextStyle get kicker => TextStyle(
        fontFamily: kickerFont,
        fontSize: 10.5,
        fontWeight: FontWeight.w400,
        letterSpacing: 1.0,
        height: 1.25,
        color: labelSecondary,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  /// Button / preset / focus-note font (`tgn-soft-round`)
  static TextStyle get buttonText => TextStyle(
        fontFamily: buttonFont,
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.0,
        height: 1.2,
        color: labelPrimary,
      );

  /// Focus block note text (matches 10m / 20m / 30m / 40m / Stopwatch font per Satyam's spec)
  static TextStyle get focusNote => TextStyle(
        fontFamily: buttonFont,
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.0,
        height: 1.48,
        color: labelSecondary,
      );

  static TextStyle get largeTitle => TextStyle(
        fontFamily: displayFont,
        fontSize: 30,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.6,
        height: 1.1,
        color: labelPrimary,
      );

  static TextStyle get title2 => TextStyle(
        fontFamily: displayFont,
        fontSize: 23,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.4,
        height: 1.16,
        color: labelPrimary,
      );

  static TextStyle get title3 => TextStyle(
        fontFamily: displayFont,
        fontSize: 18,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.2,
        height: 1.22,
        color: labelPrimary,
      );

  static TextStyle get headline => TextStyle(
        fontFamily: displayFont,
        fontSize: 16,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.15,
        height: 1.26,
        color: labelPrimary,
      );

  static TextStyle get body => TextStyle(
        fontFamily: bodyFont,
        fontSize: 16,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.05,
        height: 1.46,
        color: labelPrimary,
      );

  static TextStyle get callout => TextStyle(
        fontFamily: bodyFont,
        fontSize: 15.5,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.05,
        height: 1.44,
        color: labelPrimary,
      );

  static TextStyle get subheadline => TextStyle(
        fontFamily: buttonFont,
        fontSize: 13,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.0,
        height: 1.4,
        color: labelSecondary,
      );

  static TextStyle get footnote => TextStyle(
        fontFamily: buttonFont,
        fontSize: 12.5,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.0,
        height: 1.35,
        color: labelSecondary,
      );

  static TextStyle get eyebrow => kicker;

  static TextStyle get caption1 => TextStyle(
        fontFamily: buttonFont,
        fontSize: 12,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.0,
        height: 1.3,
        color: labelSecondary,
      );

  static TextStyle get caption2 => TextStyle(
        fontFamily: kickerFont,
        fontSize: 10.5,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.7,
        height: 1.2,
        color: labelSecondary,
      );

  static TextStyle get timerDisplay => TextStyle(
        fontFamily: displayFont,
        fontSize: 38,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.8,
        height: 1.05,
        fontFeatures: const [FontFeature.tabularFigures()],
        color: labelPrimary,
      );

  /// 19px GalerieText — Top bar & screen navigation titles (italic on editorial sub-pages).
  static TextStyle get navTitle => TextStyle(
        fontFamily: displayFont,
        fontStyle: FontStyle.italic,
        fontSize: 20,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.25,
        height: 1.18,
        color: labelPrimary,
      );

  /// 17px GalerieText — Primary reading text: Notes, Checklists, Deadlines, Settings rows.
  static TextStyle get reading => TextStyle(
        fontFamily: bodyFont,
        fontSize: 17,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.05,
        height: 1.46,
        color: labelPrimary,
      );

  /// 14.5px TgnSoftRound — Interactive actions, pills, buttons.
  static TextStyle get action => TextStyle(
        fontFamily: buttonFont,
        fontSize: 14.5,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.0,
        height: 1.25,
        color: labelPrimary,
      );

  /// 11px ROMWide — Section labels (Account, Chats, Deadlines, Completed, etc.).
  static TextStyle get sectionLabel => kicker;

  /// 13px TgnSoftRound — Subtitles, dates, durations, timestamps, footers.
  static TextStyle get meta => TextStyle(
        fontFamily: buttonFont,
        fontSize: 13,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.0,
        height: 1.35,
        color: labelSecondary,
      );

  static double firstLineHeight(BuildContext context, TextStyle style) {
    final scaledFontSize =
        MediaQuery.textScalerOf(context).scale(style.fontSize ?? 17);
    return scaledFontSize * (style.height ?? 1.45);
  }

  static BoxDecoration obsidianCardDecoration({
    Color? accentBorderColor,
    double radius = 16,
    Color? backgroundColor,
  }) {
    return BoxDecoration(
      color: backgroundColor ?? secondarySystemBackground,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: accentBorderColor ?? cardBorder,
        width: 1,
      ),
    );
  }

  /// Soft-white (`#F4F4F5`) stadium pill decoration matching Galerie Chroma buttons.
  static BoxDecoration pillDecoration({
    Color? color,
    bool solidDark = false,
  }) {
    return BoxDecoration(
      color: solidDark ? labelPrimary : (color ?? pillFill),
      borderRadius: BorderRadius.circular(999),
    );
  }

  static ThemeData get currentTheme => isDark ? darkTheme : lightTheme;
  static ThemeData get darkTheme => _buildTheme(Brightness.dark);
  static ThemeData get lightTheme => _buildTheme(Brightness.light);

  static ThemeData _buildTheme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final now = isNow;
    final bg = now
        ? (dark ? _nowDarkBg : _nowLightBg)
        : (dark ? _zenDarkBg : _zenLightBg);
    final surf = now
        ? (dark ? _nowDarkSurface : _nowLightSurface)
        : (dark ? _zenDarkSurface : _zenLightSurface);
    final elev = now
        ? (dark ? _nowDarkSurfaceElevated : _nowLightSurfaceElevated)
        : (dark ? _zenDarkSurfaceElevated : _zenLightSurfaceElevated);
    final border = now
        ? (dark ? _nowDarkBorder : _nowLightBorder)
        : (dark ? _zenDarkBorder : _zenLightBorder);
    final borderStrong = now
        ? (dark ? _nowDarkBorderStrong : _nowLightBorderStrong)
        : (dark ? _zenDarkBorderStrong : _zenLightBorderStrong);
    final sep = now
        ? (dark ? _nowDarkSeparator : _nowLightSeparator)
        : (dark ? _zenDarkSeparator : _zenLightSeparator);
    final glass = now
        ? (dark ? _nowDarkGlass : _nowLightGlass)
        : (dark ? _zenDarkGlass : _zenLightGlass);
    final primaryInk = now
        ? (dark ? _nowDarkLabelPrimary : _nowLightLabelPrimary)
        : (dark ? _zenDarkLabelPrimary : _zenLightLabelPrimary);
    final secondaryInk = now
        ? (dark ? _nowDarkLabelSecondary : _nowLightLabelSecondary)
        : (dark ? _zenDarkLabelSecondary : _zenLightLabelSecondary);
    final tertiaryInk = now
        ? (dark ? _nowDarkLabelTertiary : _nowLightLabelTertiary)
        : (dark ? _zenDarkLabelTertiary : _zenLightLabelTertiary);
    final hFont = now ? 'Inter' : 'GalerieText';
    final bFont = now ? 'Inter' : 'GalerieText';

    final bodyStyle = TextStyle(
      fontFamily: bFont,
      fontSize: 16,
      fontWeight: FontWeight.w400,
      letterSpacing: -0.05,
      height: 1.46,
      color: primaryInk,
    );
    final headlineStyle = TextStyle(
      fontFamily: hFont,
      fontSize: 16,
      fontWeight: FontWeight.w400,
      letterSpacing: -0.15,
      height: 1.26,
      color: primaryInk,
    );
    final title2Style = TextStyle(
      fontFamily: hFont,
      fontSize: 23,
      fontWeight: FontWeight.w400,
      letterSpacing: -0.4,
      height: 1.16,
      color: primaryInk,
    );
    final title3Style = TextStyle(
      fontFamily: hFont,
      fontSize: 18,
      fontWeight: FontWeight.w400,
      letterSpacing: -0.2,
      height: 1.22,
      color: primaryInk,
    );
    final largeTitleStyle = TextStyle(
      fontFamily: hFont,
      fontSize: 30,
      fontWeight: FontWeight.w400,
      letterSpacing: -0.6,
      height: 1.1,
      color: primaryInk,
    );
    final subheadlineStyle = TextStyle(
      fontFamily: buttonFont,
      fontSize: 13,
      fontWeight: FontWeight.w400,
      letterSpacing: 0.0,
      height: 1.4,
      color: secondaryInk,
    );
    final captionStyle = TextStyle(
      fontFamily: buttonFont,
      fontSize: 12,
      fontWeight: FontWeight.w400,
      letterSpacing: 0.0,
      height: 1.3,
      color: secondaryInk,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: bFont,
      scaffoldBackgroundColor: bg,
      primaryColor: primaryInk,
      textTheme: TextTheme(
        displayLarge: largeTitleStyle,
        displayMedium: title2Style,
        displaySmall: title3Style,
        headlineLarge: largeTitleStyle,
        headlineMedium: title2Style,
        headlineSmall: title3Style,
        titleLarge: title3Style,
        titleMedium: headlineStyle,
        titleSmall: headlineStyle.copyWith(fontSize: 14.5),
        bodyLarge: bodyStyle,
        bodyMedium: bodyStyle.copyWith(fontSize: 15),
        bodySmall: captionStyle,
        labelLarge: TextStyle(
          fontFamily: buttonFont,
          fontSize: 14,
          color: primaryInk,
        ),
        labelMedium: captionStyle,
        labelSmall: captionStyle.copyWith(fontSize: 11),
      ),
      splashColor: primaryInk.withValues(alpha: 0.04),
      highlightColor: primaryInk.withValues(alpha: 0.025),
      cupertinoOverrideTheme: CupertinoThemeData(
        brightness: brightness,
        primaryColor: primaryInk,
        scaffoldBackgroundColor: bg,
        barBackgroundColor: glass,
        textTheme: CupertinoTextThemeData(
          primaryColor: primaryInk,
          textStyle: bodyStyle,
          navTitleTextStyle: headlineStyle,
          navLargeTitleTextStyle: largeTitleStyle,
        ),
      ),
      colorScheme: dark
          ? ColorScheme.dark(
              primary: primaryInk,
              secondary: chromaGreen,
              surface: surf,
              onPrimary: bg,
              onSecondary: bg,
              onSurface: primaryInk,
            )
          : ColorScheme.light(
              primary: primaryInk,
              secondary: chromaGreen,
              surface: surf,
              onPrimary: bg,
              onSecondary: bg,
              onSurface: primaryInk,
            ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: primaryInk,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: navTitle,
      ),
      dividerColor: sep,
      cardTheme: CardThemeData(
        color: surf,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: border, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: elev,
        hintStyle: TextStyle(
          fontFamily: bFont,
          fontWeight: FontWeight.w400,
          color: tertiaryInk,
          fontSize: 15,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: borderStrong, width: 1),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: primaryInk,
        contentTextStyle: subheadlineStyle.copyWith(color: bg),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
      ),
    );
  }
}

/// Calm lineless section container for Galerie Chroma.
class CupertinoInsetGroupedSection extends StatelessWidget {
  final String? header;
  final String? footer;
  final List<Widget> children;
  final EdgeInsetsGeometry margin;

  const CupertinoInsetGroupedSection({
    super.key,
    this.header,
    this.footer,
    required this.children,
    this.margin = const EdgeInsets.symmetric(horizontal: 20),
  });

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Padding(
      padding: margin,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (header != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                header!.toUpperCase(),
                style: AppTheme.kicker,
              ),
            ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
          if (footer != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                footer!,
                style: AppTheme.caption1.copyWith(
                  color: AppTheme.labelSecondary,
                  height: 1.45,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
