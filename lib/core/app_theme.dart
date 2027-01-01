import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_brand.dart';

/// Unified brand-aware Design System:
/// - **Zen**: Helvetica Neue + Helvetica, Swiss brutalist monochrome (`#09090B` / `#F7F7F5`)
/// - **Now**: Inter + Cormorant Garamond Italic, warm off-white paper (`#F6F1E8`) &
///   deep meditative sanctuary (`#070707` / `#FFEED4` / `#FF6700`) drawn directly
///   from `index_story.html`.
class AppTheme {
  static const String themeModeSettingKey = 'theme_mode';
  static const String textScaleSettingKey = 'ui_text_scale';

  static final ValueNotifier<ThemeMode> modeNotifier =
      ValueNotifier<ThemeMode>(ThemeMode.dark);
  static final ValueNotifier<double> textScaleNotifier =
      ValueNotifier<double>(1.0);

  static bool get isDark => !isNow || modeNotifier.value != ThemeMode.light;
  static bool get isNow => AppBrand.isNow;

  static void setTextScale(double scale) {
    final clamped = scale.clamp(0.85, 1.35).toDouble();
    if ((textScaleNotifier.value - clamped).abs() > 0.001) {
      textScaleNotifier.value = clamped;
    }
  }

  static void setThemeMode(ThemeMode mode) {
    final effective = isNow ? mode : ThemeMode.dark;
    if (modeNotifier.value != effective) {
      modeNotifier.value = effective;
    }
  }

  static void toggleThemeMode() {
    if (!isNow) {
      setThemeMode(ThemeMode.dark);
      return;
    }
    setThemeMode(isDark ? ThemeMode.light : ThemeMode.dark);
  }

  static Color adaptiveAccent(Color color) {
    if (isNow) {
      // Keep warm orange glow harmony while staying crisp on warm paper
      if (isDark) return Color.lerp(color, nowOrange, 0.25)!;
      final hsl = HSLColor.fromColor(color);
      return hsl
          .withLightness((hsl.lightness - 0.14).clamp(0.26, 0.48))
          .toColor();
    }
    if (isDark) return color;
    final hsl = HSLColor.fromColor(color);
    return hsl
        .withLightness((hsl.lightness - 0.16).clamp(0.28, 0.50))
        .withSaturation((hsl.saturation + 0.05).clamp(0.0, 1.0))
        .toColor();
  }

  // Now signature accent tokens (from index_story.html)
  static const Color nowOrange = Color(0xFFFF6700);
  static const Color nowPeach = Color(0xFFFFAB6F);
  static const Color nowGlowLight = Color(0xFFFFB681);
  static const Color nowCream = Color(0xFFFFEED4);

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

  // ── Zen palette (Row 8: Pure Black & White · Lineless Swiss Minimal) ────────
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

  static const Color _zenLightBg = Color(0xFFFFFFFF);
  static const Color _zenLightSurface = Color(0xFFFFFFFF);
  static const Color _zenLightSurfaceElevated = Color(0xFFF5F5F5);
  static const Color _zenLightQuaternary = Color(0xFFE8E8E8);
  static const Color _zenLightBorder = Color(0x12000000);
  static const Color _zenLightBorderStrong = Color(0x24000000);
  static const Color _zenLightGlass = Color(0xEBFFFFFF);
  static const Color _zenLightSeparator = Color(0x12000000);
  static const Color _zenLightLabelPrimary = Color(0xFF000000);
  static const Color _zenLightLabelSecondary = Color(0xFF767676);
  static const Color _zenLightLabelTertiary = Color(0xFF767676);

  // ── Now palette (warm off-white paper & index_story.html dark sanctuary) ───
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
      isDark ? const Color(0xFFE4E4E7) : const Color(0xFF18181B);
  static Color get systemGreen => isNow
      ? (isDark ? nowPeach : const Color(0xFFD45500))
      : (isDark ? const Color(0xFF34D399) : const Color(0xFF16A34A));
  static Color get systemIndigo =>
      isDark ? const Color(0xFF818CF8) : const Color(0xFF4F46E5);
  static Color get systemOrange =>
      isNow ? nowOrange : (isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706));
  static Color get systemRed =>
      isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);

  static Color get accent => isNow ? nowOrange : labelPrimary;
  static Color get accentSoft =>
      isDark ? const Color(0x14FFFFFF) : const Color(0x0D000000);
  static Color get bubbleOutgoing => tertiarySystemBackground;
  static Color get bubbleIncoming => secondarySystemBackground;

  // Dynamic font families:
  // - Zen: Helvetica Neue Medium + Helvetica Regular
  // - Now: Inter (variable) + Cormorant Garamond Italic (editorial moments)
  static String get headingFont => isNow ? 'Inter' : 'HelveticaNeue';
  static String get bodyFont => isNow ? 'Inter' : 'Helvetica';
  static const String editorialFont = 'CormorantGaramond';
  static const String monoFont = 'HeimatMono';

  static TextStyle get editorialItalic => TextStyle(
        fontFamily: editorialFont,
        fontStyle: FontStyle.italic,
        fontWeight: FontWeight.w400,
        fontVariations: const [FontVariation('wght', 400)],
        letterSpacing: -0.3,
        height: 1.15,
        color: labelPrimary,
      );

  static TextStyle get largeTitle => TextStyle(
        fontFamily: headingFont,
        fontSize: isNow ? 32 : 27,
        fontWeight: FontWeight.w500,
        fontVariations: isNow ? const [FontVariation('wght', 500)] : null,
        letterSpacing: isNow ? -0.8 : -0.75,
        height: 1.12,
        color: labelPrimary,
      );

  static TextStyle get title2 => TextStyle(
        fontFamily: headingFont,
        fontSize: 24,
        fontWeight: FontWeight.w500,
        fontVariations: isNow ? const [FontVariation('wght', 500)] : null,
        letterSpacing: -0.55,
        height: 1.2,
        color: labelPrimary,
      );

  static TextStyle get title3 => TextStyle(
        fontFamily: headingFont,
        fontSize: 16.5,
        fontWeight: FontWeight.w500,
        fontVariations: isNow ? const [FontVariation('wght', 500)] : null,
        letterSpacing: -0.3,
        height: 1.24,
        color: labelPrimary,
      );

  static TextStyle get headline => TextStyle(
        fontFamily: headingFont,
        fontSize: 15,
        fontWeight: FontWeight.w500,
        fontVariations: isNow ? const [FontVariation('wght', 500)] : null,
        letterSpacing: -0.22,
        height: 1.28,
        color: labelPrimary,
      );

  static TextStyle get body => TextStyle(
        fontFamily: bodyFont,
        fontSize: 15,
        fontWeight: FontWeight.w400,
        fontVariations: isNow ? const [FontVariation('wght', 400)] : null,
        letterSpacing: -0.1,
        height: 1.4,
        color: labelPrimary,
      );

  static TextStyle get callout => TextStyle(
        fontFamily: bodyFont,
        fontSize: 15,
        fontWeight: FontWeight.w400,
        fontVariations: isNow ? const [FontVariation('wght', 400)] : null,
        letterSpacing: -0.1,
        height: 1.4,
        color: labelPrimary,
      );

  static TextStyle get subheadline => TextStyle(
        fontFamily: bodyFont,
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
        fontVariations: isNow ? const [FontVariation('wght', 400)] : null,
        letterSpacing: 0.0,
        height: 1.4,
        color: labelSecondary,
      );

  static TextStyle get footnote => TextStyle(
        fontFamily: bodyFont,
        fontSize: 12.5,
        fontWeight: FontWeight.w400,
        fontVariations: isNow ? const [FontVariation('wght', 400)] : null,
        letterSpacing: 0.0,
        height: 1.35,
        color: labelSecondary,
      );

  static TextStyle get eyebrow => TextStyle(
        fontFamily: isNow ? monoFont : bodyFont,
        fontSize: isNow ? 10.5 : 12.5,
        fontWeight: isNow ? FontWeight.w600 : FontWeight.w400,
        letterSpacing: isNow ? 1.6 : 0.0,
        height: 1.25,
        color: labelSecondary,
      );

  static TextStyle get caption1 => TextStyle(
        fontFamily: bodyFont,
        fontSize: 12,
        fontWeight: FontWeight.w400,
        fontVariations: isNow ? const [FontVariation('wght', 400)] : null,
        letterSpacing: 0.0,
        height: 1.3,
        color: labelSecondary,
      );

  static TextStyle get caption2 => TextStyle(
        fontFamily: bodyFont,
        fontSize: 11,
        fontWeight: FontWeight.w400,
        fontVariations: isNow ? const [FontVariation('wght', 400)] : null,
        letterSpacing: 0.05,
        height: 1.2,
        color: labelTertiary,
      );

  static TextStyle get timerDisplay => TextStyle(
        fontFamily: headingFont,
        fontSize: 42,
        fontWeight: isNow ? FontWeight.w600 : FontWeight.w500,
        fontVariations: isNow ? const [FontVariation('wght', 600)] : null,
        letterSpacing: -1.2,
        height: 1.05,
        fontFeatures: const [FontFeature.tabularFigures()],
        color: labelPrimary,
      );

  // ── Unified Zen Type Scale (strict 4-tier consistency across every screen) ─
  /// 18px Medium — Top bar & screen navigation titles everywhere.
  static TextStyle get navTitle => TextStyle(
        fontFamily: headingFont,
        fontSize: 18,
        fontWeight: FontWeight.w500,
        fontVariations: isNow ? const [FontVariation('wght', 500)] : null,
        letterSpacing: -0.32,
        height: 1.22,
        color: labelPrimary,
      );

  /// 17px Regular — Primary reading text: Notes, Checklists, Deadlines, Focus notes, Settings rows.
  static TextStyle get reading => TextStyle(
        fontFamily: bodyFont,
        fontSize: 17,
        fontWeight: FontWeight.w400,
        fontVariations: isNow ? const [FontVariation('wght', 400)] : null,
        letterSpacing: -0.1,
        height: 1.4,
        color: labelPrimary,
      );

  /// 15px Medium — Interactive actions, tabs, buttons, and group headings.
  static TextStyle get action => TextStyle(
        fontFamily: headingFont,
        fontSize: 15,
        fontWeight: FontWeight.w500,
        fontVariations: isNow ? const [FontVariation('wght', 500)] : null,
        letterSpacing: -0.2,
        height: 1.3,
        color: labelPrimary,
      );

  /// 14px Medium secondary — Section labels (Notes, Deadlines, Completed, Account, Chats).
  static TextStyle get sectionLabel => TextStyle(
        fontFamily: headingFont,
        fontSize: 14,
        fontWeight: FontWeight.w500,
        fontVariations: isNow ? const [FontVariation('wght', 500)] : null,
        letterSpacing: -0.05,
        height: 1.3,
        color: labelSecondary,
      );

  /// 14px Regular secondary — Subtitles, dates, durations, timestamps, footers.
  static TextStyle get meta => TextStyle(
        fontFamily: bodyFont,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        fontVariations: isNow ? const [FontVariation('wght', 400)] : null,
        letterSpacing: 0.0,
        height: 1.35,
        color: labelSecondary,
      );

  /// Exact scaled height of a single line of [style] under the active
  /// Accessibility Text Size scale, so leading circles, dots, and icons stay
  /// centered on line 1 at every text scale (`85%`–`130%`).
  static double firstLineHeight(BuildContext context, TextStyle style) {
    final scaledFontSize =
        MediaQuery.textScalerOf(context).scale(style.fontSize ?? 17);
    return scaledFontSize * (style.height ?? 1.4);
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
    final statusGreen = now
        ? (dark ? nowPeach : const Color(0xFFD45500))
        : (dark ? const Color(0xFF34D399) : const Color(0xFF16A34A));
    final hFont = now ? 'Inter' : 'HelveticaNeue';
    final bFont = now ? 'Inter' : 'Helvetica';

    final bodyStyle = TextStyle(
      fontFamily: bFont,
      fontSize: 15.5,
      fontWeight: FontWeight.w400,
      letterSpacing: -0.1,
      height: 1.38,
      color: primaryInk,
    );
    final headlineStyle = TextStyle(
      fontFamily: hFont,
      fontSize: 15.5,
      fontWeight: FontWeight.w500,
      letterSpacing: -0.25,
      height: 1.28,
      color: primaryInk,
    );
    final title2Style = TextStyle(
      fontFamily: hFont,
      fontSize: 22,
      fontWeight: FontWeight.w500,
      letterSpacing: -0.5,
      height: 1.2,
      color: primaryInk,
    );
    final title3Style = TextStyle(
      fontFamily: hFont,
      fontSize: 18,
      fontWeight: FontWeight.w500,
      letterSpacing: -0.35,
      height: 1.24,
      color: primaryInk,
    );
    final largeTitleStyle = TextStyle(
      fontFamily: hFont,
      fontSize: 32,
      fontWeight: FontWeight.w500,
      letterSpacing: -0.8,
      height: 1.12,
      color: primaryInk,
    );
    final subheadlineStyle = TextStyle(
      fontFamily: bFont,
      fontSize: 13.5,
      fontWeight: FontWeight.w400,
      letterSpacing: 0.0,
      height: 1.4,
      color: secondaryInk,
    );
    final captionStyle = TextStyle(
      fontFamily: bFont,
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
        titleSmall: headlineStyle.copyWith(fontSize: 14),
        bodyLarge: bodyStyle,
        bodyMedium: subheadlineStyle.copyWith(color: primaryInk),
        bodySmall: captionStyle,
        labelLarge: headlineStyle.copyWith(fontSize: 14.5),
        labelMedium: captionStyle,
        labelSmall: captionStyle.copyWith(fontSize: 11),
      ),
      splashColor: (dark ? Colors.white : Colors.black).withValues(alpha: 0.04),
      highlightColor:
          (dark ? Colors.white : Colors.black).withValues(alpha: 0.025),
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
              secondary: statusGreen,
              surface: surf,
              onPrimary: bg,
              onSecondary: bg,
              onSurface: primaryInk,
            )
          : ColorScheme.light(
              primary: primaryInk,
              secondary: statusGreen,
              surface: surf,
              onPrimary: surf,
              onSecondary: surf,
              onSurface: primaryInk,
            ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: primaryInk,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: headlineStyle,
      ),
      dividerColor: sep,
      cardTheme: CardThemeData(
        color: surf,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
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
          fontSize: 14.5,
          letterSpacing: 0.0,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 11,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: borderStrong, width: 1.2),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: elev,
        contentTextStyle: subheadlineStyle.copyWith(color: primaryInk),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: border, width: 1),
        ),
      ),
    );
  }
}

/// Calm flat section container with subtle 1px hairline border.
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
    this.margin = const EdgeInsets.symmetric(horizontal: 16),
  });

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final separatedChildren = <Widget>[];
    for (int i = 0; i < children.length; i++) {
      separatedChildren.add(children[i]);
      if (i < children.length - 1) {
        separatedChildren.add(
          Divider(
            height: 0.75,
            thickness: 0.75,
            indent: 16,
            endIndent: 16,
            color: AppTheme.separator,
          ),
        );
      }
    }

    return Padding(
      padding: margin,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (header != null)
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 8),
              child: Text(
                header!,
                style: AppTheme.footnote.copyWith(
                  fontFamily: AppTheme.headingFont,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.labelTertiary,
                ),
              ),
            ),
          Container(
            width: double.infinity,
            decoration: AppTheme.obsidianCardDecoration(radius: 16),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: separatedChildren,
            ),
          ),
          if (footer != null)
            Padding(
              padding: const EdgeInsets.only(left: 4, right: 4, top: 8),
              child: Text(
                footer!,
                style: AppTheme.caption1.copyWith(
                  color: AppTheme.labelTertiary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
