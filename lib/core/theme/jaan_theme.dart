import 'package:material_ui/material_ui.dart';
import 'package:noor/core/theme/theme_tokens.dart';

/// Builds tactile editorial [ThemeData] using Playfair Display Italic & Inter
/// with minimum 12px legible scale and >= 4.5:1 text contrast.
class JaanTheme {
  const JaanTheme._();

  static const String displayFontFamily = 'PlayfairDisplay';
  static const String bodyFontFamily = 'Inter';

  static TextStyle serifItalic({
    required double fontSize,
    required Color color,
    FontWeight fontWeight = FontWeight.w600,
    double height = 1.22,
    double letterSpacing = -0.25,
  }) {
    return TextStyle(
      fontFamily: displayFontFamily,
      fontStyle: FontStyle.italic,
      fontWeight: fontWeight,
      fontSize: fontSize,
      height: height,
      letterSpacing: letterSpacing,
      color: color,
    );
  }

  static ThemeData build(
    JaanThemeId themeId, {
    Brightness platformBrightness = Brightness.light,
  }) {
    final palette = JaanPalette.forTheme(
      themeId,
      platformBrightness: platformBrightness,
    );

    final colorScheme = ColorScheme(
      brightness: palette.brightness,
      primary: palette.romanticAccent,
      onPrimary: palette.onSentBubble,
      secondary: palette.accentEnd,
      onSecondary: palette.onAccent,
      error: palette.isDark ? palette.romanticAccent : const Color(0xFFA3182F),
      onError: palette.onSentBubble,
      surface: palette.bgTop,
      onSurface: palette.textPrimary,
      outline: palette.outline,
    );

    final baseTextTheme = TextTheme(
      displaySmall: serifItalic(
        fontSize: 32,
        color: palette.textPrimary,
        fontWeight: FontWeight.w600,
      ),
      headlineMedium: serifItalic(
        fontSize: 26,
        color: palette.textPrimary,
        fontWeight: FontWeight.w600,
      ),
      headlineSmall: serifItalic(
        fontSize: 22,
        color: palette.textPrimary,
        fontWeight: FontWeight.w600,
      ),
      titleLarge: TextStyle(
        fontFamily: bodyFontFamily,
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: palette.textPrimary,
      ),
      titleMedium: TextStyle(
        fontFamily: bodyFontFamily,
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: palette.textPrimary,
      ),
      bodyLarge: TextStyle(
        fontFamily: bodyFontFamily,
        fontSize: 15.5,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: palette.textPrimary,
      ),
      bodyMedium: TextStyle(
        fontFamily: bodyFontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: palette.textSecondary,
      ),
      labelLarge: TextStyle(
        fontFamily: bodyFontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
        color: palette.onSentBubble,
      ),
      labelSmall: TextStyle(
        fontFamily: bodyFontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.15,
        color: palette.textSecondary,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: palette.brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.bgTop,
      fontFamily: bodyFontFamily,
      textTheme: baseTextTheme,
      extensions: [palette],
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        foregroundColor: palette.textPrimary,
        titleTextStyle: serifItalic(
          fontSize: 24,
          color: palette.textPrimary,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: palette.isDark ? palette.glassTint : palette.textPrimary,
        contentTextStyle: baseTextTheme.bodyMedium?.copyWith(
          color: palette.isDark ? palette.textPrimary : palette.bgTop,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: palette.outline.withValues(alpha: 0.28),
          ),
        ),
        behavior: SnackBarBehavior.floating,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.glassTint,
        hintStyle: TextStyle(
          fontFamily: bodyFontFamily,
          color: palette.textSecondary,
          fontSize: 15,
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(
            color: palette.outline.withValues(alpha: 0.45),
            width: 1,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(
            color: palette.outline.withValues(alpha: 0.45),
            width: 1,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: palette.romanticAccent, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: palette.romanticAccent, width: 1.5),
        ),
      ),
    );
  }
}
