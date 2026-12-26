import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Zen Minimalistic Design System — supports both matte charcoal Dark Mode
/// and calm warm-stone Light Mode with crisp hairlines and quiet typography.
class AppTheme {
  static const String themeModeSettingKey = 'theme_mode';

  static final ValueNotifier<ThemeMode> modeNotifier =
      ValueNotifier<ThemeMode>(ThemeMode.dark);

  static bool get isDark => modeNotifier.value != ThemeMode.light;

  static void setThemeMode(ThemeMode mode) {
    if (modeNotifier.value != mode) {
      modeNotifier.value = mode;
    }
  }

  static void toggleThemeMode() {
    setThemeMode(isDark ? ThemeMode.light : ThemeMode.dark);
  }

  /// Adjusts vivid calendar/chat accent colors slightly deeper in Light Mode
  /// so icons, badges, and chart strokes keep crisp contrast on light surfaces.
  static Color adaptiveAccent(Color color) {
    if (isDark) return color;
    final hsl = HSLColor.fromColor(color);
    return hsl
        .withLightness((hsl.lightness - 0.16).clamp(0.28, 0.50))
        .withSaturation((hsl.saturation + 0.05).clamp(0.0, 1.0))
        .toColor();
  }

  static SystemUiOverlayStyle get systemOverlayStyle => isDark
      ? const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
          systemNavigationBarColor: Color(0xFF09090B),
          systemNavigationBarIconBrightness: Brightness.light,
        )
      : const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
          systemNavigationBarColor: Color(0xFFF7F7F5),
          systemNavigationBarIconBrightness: Brightness.dark,
        );

  // Dark palette (pure matte charcoal)
  static const Color _darkBg = Color(0xFF09090B);
  static const Color _darkSurface = Color(0xFF111114);
  static const Color _darkSurfaceElevated = Color(0xFF18181D);
  static const Color _darkQuaternary = Color(0xFF23232A);
  static const Color _darkBorder = Color(0x16FFFFFF);
  static const Color _darkBorderStrong = Color(0x26FFFFFF);
  static const Color _darkGlass = Color(0xE609090B);
  static const Color _darkSeparator = Color(0x14FFFFFF);
  static const Color _darkLabelPrimary = Color(0xFFF4F4F6);
  static const Color _darkLabelSecondary = Color(0xFF94949E);
  static const Color _darkLabelTertiary = Color(0xFF5A5A64);

  // Light palette (calm warm stone / washi minimal)
  static const Color _lightBg = Color(0xFFF7F7F5);
  static const Color _lightSurface = Color(0xFFFFFFFF);
  static const Color _lightSurfaceElevated = Color(0xFFEEEEEC);
  static const Color _lightQuaternary = Color(0xFFE3E3DF);
  static const Color _lightBorder = Color(0x14000000);
  static const Color _lightBorderStrong = Color(0x24000000);
  static const Color _lightGlass = Color(0xE6F7F7F5);
  static const Color _lightSeparator = Color(0x12000000);
  static const Color _lightLabelPrimary = Color(0xFF111114);
  static const Color _lightLabelSecondary = Color(0xFF63636B);
  static const Color _lightLabelTertiary = Color(0xFF94949E);

  // Dynamic surface & border tokens
  static Color get systemBackground => isDark ? _darkBg : _lightBg;
  static Color get secondarySystemBackground =>
      isDark ? _darkSurface : _lightSurface;
  static Color get tertiarySystemBackground =>
      isDark ? _darkSurfaceElevated : _lightSurfaceElevated;
  static Color get quaternarySystemFill =>
      isDark ? _darkQuaternary : _lightQuaternary;

  static Color get cardBorder => isDark ? _darkBorder : _lightBorder;
  static Color get cardBorderStrong =>
      isDark ? _darkBorderStrong : _lightBorderStrong;
  static Color get glassFill => isDark ? _darkGlass : _lightGlass;
  static Color get separator => isDark ? _darkSeparator : _lightSeparator;

  // Backwards-compatible aliases
  static Color get background => systemBackground;
  static Color get surface => secondarySystemBackground;
  static Color get surfaceElevated => tertiarySystemBackground;
  static Color get divider => separator;

  // Dynamic monochrome ink hierarchy
  static Color get labelPrimary =>
      isDark ? _darkLabelPrimary : _lightLabelPrimary;
  static Color get labelSecondary =>
      isDark ? _darkLabelSecondary : _lightLabelSecondary;
  static Color get labelTertiary =>
      isDark ? _darkLabelTertiary : _lightLabelTertiary;

  static Color get textPrimary => labelPrimary;
  static Color get textSecondary => labelSecondary;

  // Restrained status accents
  static Color get systemBlue =>
      isDark ? const Color(0xFFE4E4E7) : const Color(0xFF18181B);
  static Color get systemGreen =>
      isDark ? const Color(0xFF34D399) : const Color(0xFF16A34A);
  static Color get systemIndigo =>
      isDark ? const Color(0xFF818CF8) : const Color(0xFF4F46E5);
  static Color get systemOrange =>
      isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
  static Color get systemRed =>
      isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);

  static Color get accent => labelPrimary;
  static Color get accentSoft =>
      isDark ? const Color(0x14FFFFFF) : const Color(0x0D000000);
  static Color get bubbleOutgoing => tertiarySystemBackground;
  static Color get bubbleIncoming => secondarySystemBackground;

  // Strictly two bundled fonts:
  // - Headings & titles: Helvetica Neue Medium (medium bold)
  // - Secondary & body text: Helvetica Regular
  static const String headingFont = 'HelveticaNeue';
  static const String bodyFont = 'Helvetica';

  // Quiet minimalist typography scale
  static TextStyle get largeTitle => TextStyle(
        fontFamily: headingFont,
        fontSize: 32,
        fontWeight: FontWeight.w500,
        letterSpacing: -0.8,
        height: 1.12,
        color: labelPrimary,
      );

  static TextStyle get title2 => TextStyle(
        fontFamily: headingFont,
        fontSize: 22,
        fontWeight: FontWeight.w500,
        letterSpacing: -0.5,
        height: 1.2,
        color: labelPrimary,
      );

  static TextStyle get title3 => TextStyle(
        fontFamily: headingFont,
        fontSize: 18,
        fontWeight: FontWeight.w500,
        letterSpacing: -0.35,
        height: 1.24,
        color: labelPrimary,
      );

  static TextStyle get headline => TextStyle(
        fontFamily: headingFont,
        fontSize: 15.5,
        fontWeight: FontWeight.w500,
        letterSpacing: -0.25,
        height: 1.28,
        color: labelPrimary,
      );

  static TextStyle get body => TextStyle(
        fontFamily: bodyFont,
        fontSize: 15.5,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.1,
        height: 1.38,
        color: labelPrimary,
      );

  static TextStyle get callout => TextStyle(
        fontFamily: bodyFont,
        fontSize: 15,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.1,
        height: 1.35,
        color: labelPrimary,
      );

  static TextStyle get subheadline => TextStyle(
        fontFamily: bodyFont,
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.0,
        height: 1.4,
        color: labelSecondary,
      );

  static TextStyle get footnote => TextStyle(
        fontFamily: bodyFont,
        fontSize: 12.5,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.0,
        height: 1.35,
        color: labelSecondary,
      );

  static TextStyle get eyebrow => TextStyle(
        fontFamily: bodyFont,
        fontSize: 10.5,
        fontWeight: FontWeight.w400,
        letterSpacing: 1.0,
        height: 1.2,
        color: labelTertiary,
      );

  static TextStyle get caption1 => TextStyle(
        fontFamily: bodyFont,
        fontSize: 12,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.0,
        height: 1.3,
        color: labelSecondary,
      );

  static TextStyle get caption2 => TextStyle(
        fontFamily: bodyFont,
        fontSize: 11,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.05,
        height: 1.2,
        color: labelTertiary,
      );

  static TextStyle get timerDisplay => TextStyle(
        fontFamily: headingFont,
        fontSize: 42,
        fontWeight: FontWeight.w500,
        letterSpacing: -1.2,
        height: 1.05,
        fontFeatures: const [FontFeature.tabularFigures()],
        color: labelPrimary,
      );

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
    final bg = dark ? _darkBg : _lightBg;
    final surf = dark ? _darkSurface : _lightSurface;
    final elev = dark ? _darkSurfaceElevated : _lightSurfaceElevated;
    final border = dark ? _darkBorder : _lightBorder;
    final borderStrong = dark ? _darkBorderStrong : _lightBorderStrong;
    final sep = dark ? _darkSeparator : _lightSeparator;
    final glass = dark ? _darkGlass : _lightGlass;
    final primaryInk = dark ? _darkLabelPrimary : _lightLabelPrimary;
    final secondaryInk = dark ? _darkLabelSecondary : _lightLabelSecondary;
    final tertiaryInk = dark ? _darkLabelTertiary : _lightLabelTertiary;
    final green = dark ? const Color(0xFF34D399) : const Color(0xFF16A34A);

    final bodyStyle = TextStyle(
      fontFamily: bodyFont,
      fontSize: 15.5,
      fontWeight: FontWeight.w400,
      letterSpacing: -0.1,
      height: 1.38,
      color: primaryInk,
    );
    final headlineStyle = TextStyle(
      fontFamily: headingFont,
      fontSize: 15.5,
      fontWeight: FontWeight.w500,
      letterSpacing: -0.25,
      height: 1.28,
      color: primaryInk,
    );
    final title2Style = TextStyle(
      fontFamily: headingFont,
      fontSize: 22,
      fontWeight: FontWeight.w500,
      letterSpacing: -0.5,
      height: 1.2,
      color: primaryInk,
    );
    final title3Style = TextStyle(
      fontFamily: headingFont,
      fontSize: 18,
      fontWeight: FontWeight.w500,
      letterSpacing: -0.35,
      height: 1.24,
      color: primaryInk,
    );
    final largeTitleStyle = TextStyle(
      fontFamily: headingFont,
      fontSize: 32,
      fontWeight: FontWeight.w500,
      letterSpacing: -0.8,
      height: 1.12,
      color: primaryInk,
    );
    final subheadlineStyle = TextStyle(
      fontFamily: bodyFont,
      fontSize: 13.5,
      fontWeight: FontWeight.w400,
      letterSpacing: 0.0,
      height: 1.4,
      color: secondaryInk,
    );
    final captionStyle = TextStyle(
      fontFamily: bodyFont,
      fontSize: 12,
      fontWeight: FontWeight.w400,
      letterSpacing: 0.0,
      height: 1.3,
      color: secondaryInk,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: bodyFont,
      platform: TargetPlatform.iOS,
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
              secondary: green,
              surface: surf,
              onPrimary: bg,
              onSecondary: bg,
              onSurface: primaryInk,
            )
          : ColorScheme.light(
              primary: primaryInk,
              secondary: green,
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
          fontFamily: bodyFont,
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

/// Calm flat Zen section container with subtle 1px hairline border.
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
