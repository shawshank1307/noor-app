import 'package:material_ui/material_ui.dart';
import 'package:noor/core/theme/theme_tokens.dart';

/// Builds luminous light [ThemeData] using Playfair Display Italic & Inter.
class JaanTheme {
  const JaanTheme._();

  static const String displayFontFamily = 'PlayfairDisplay';
  static const String bodyFontFamily = 'Inter';

  static TextStyle serifItalic({
    required double fontSize,
    required Color color,
    FontWeight fontWeight = FontWeight.w600,
    double height = 1.25,
    double letterSpacing = 0.05,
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
      brightness: Brightness.light,
      primary: palette.romanticAccent,
      onPrimary: palette.onSentBubble,
      secondary: palette.accentEnd,
      onSecondary: palette.onAccent,
      error: const Color(0xFFB72430),
      onError: const Color(0xFFFFFFFF),
      surface: palette.bgTop,
      onSurface: palette.textPrimary,
      outline: palette.glassBorder,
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
        height: 1.4,
        color: palette.textPrimary,
      ),
      bodyMedium: TextStyle(
        fontFamily: bodyFontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: palette.textSecondary,
      ),
      labelLarge: TextStyle(
        fontFamily: bodyFontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.15,
        color: palette.onSentBubble,
      ),
      labelSmall: TextStyle(
        fontFamily: bodyFontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.2,
        color: palette.textSecondary,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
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
        backgroundColor: palette.textPrimary,
        contentTextStyle: baseTextTheme.bodyMedium?.copyWith(
          color: palette.bgTop,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
        behavior: SnackBarBehavior.floating,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.76),
        hintStyle: TextStyle(
          fontFamily: bodyFontFamily,
          color: palette.textSecondary.withValues(alpha: 0.72),
          fontSize: 15,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(23),
          borderSide: BorderSide(
            color: palette.shadowColor.withValues(alpha: 0.10),
            width: 1,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(23),
          borderSide: BorderSide(
            color: palette.shadowColor.withValues(alpha: 0.10),
            width: 1,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(23),
          borderSide: BorderSide(color: palette.romanticAccent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(23),
          borderSide: BorderSide(color: palette.romanticAccent, width: 1.5),
        ),
      ),
    );
  }
}
