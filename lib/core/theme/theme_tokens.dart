import 'package:material_ui/material_ui.dart';

/// Authentic palettes built directly from `mattdesl/dictionary-of-colour-combinations`
/// (Sanzo Wada's A Dictionary of Color Combinations) + Candlelight Night.
/// Stored verbatim in SharedPreferences / AppGroup so native widgets stay synced.
enum JaanThemeId {
  christmasPremium(
    id: 'wada_pompeian_ivory',
    label: 'Pompeian & Ivory',
    subtitle: 'Ivory Buff, Cossack Green & Pompeian Red · Warm paper',
    supportsSnow: true,
  ),
  evergreenLight(
    id: 'wada_diamine_naples',
    label: 'Diamine & Naples',
    subtitle: 'Soft Cream, Diamine Pine & Wada Red · Linen leaf',
    supportsSnow: true,
  ),
  rose(
    id: 'wada_vandyke_turquoise',
    label: 'Vandyke & Turquoise',
    subtitle: 'Mist Turquoise, Spinel Rose & Vandyke Red · Cool mist',
    supportsSnow: false,
  ),
  antwerpSand(
    id: 'wada_brick_sulpher',
    label: 'Brick & Sulpher',
    subtitle: 'Sulpher Linen, Deep Pine & Brick Red · Sunlit ochre',
    supportsSnow: false,
  ),
  candlelightNight(
    id: 'wada_candlelight_night',
    label: 'Candlelight Night',
    subtitle: 'Evening Espresso, Wax Seal & Antique Gold · Warm dark',
    supportsSnow: true,
  );

  const JaanThemeId({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.supportsSnow,
  });

  final String id;
  final String label;
  final String subtitle;
  final bool supportsSnow;

  static JaanThemeId fromId(String? value) {
    for (final theme in values) {
      if (theme.id == value) return theme;
    }
    return JaanThemeId.christmasPremium;
  }
}

/// Complete 60-30-10 Sanzo Wada palette passed via [ThemeData.extensions].
@immutable
class JaanPalette extends ThemeExtension<JaanPalette> {
  const JaanPalette({
    required this.themeId,
    required this.brightness,
    required this.bgTop,
    required this.bgBottom,
    required this.glassTint,
    required this.glassBorder,
    required this.outline,
    required this.accentStart,
    required this.accentEnd,
    required this.onAccent,
    required this.textPrimary,
    required this.textSecondary,
    required this.romanticAccent,
    required this.romanticDeep,
    required this.pineAccent,
    required this.sentBubble,
    required this.onSentBubble,
    required this.receivedBubble,
    required this.onReceivedBubble,
    required this.shadowColor,
    required this.pillBackground,
    required this.canvasBackdrop,
  });

  final JaanThemeId themeId;
  final Brightness brightness;
  final Color bgTop;
  final Color bgBottom;
  final Color glassTint;
  final Color glassBorder;
  final Color outline;
  final Color accentStart;
  final Color accentEnd;
  final Color onAccent;
  final Color textPrimary;
  final Color textSecondary;

  /// One signature Sanzo Wada Premium Red used for highlighting, hearts & priority CTAs.
  final Color romanticAccent;
  final Color romanticDeep;

  /// Complementary evergreen / secondary Wada pigment.
  final Color pineAccent;

  /// Soft-bubble chat colors.
  final Color sentBubble;
  final Color onSentBubble;
  final Color receivedBubble;
  final Color onReceivedBubble;

  final Color shadowColor;
  final Color pillBackground;
  final Color canvasBackdrop;

  bool get isDark => brightness == Brightness.dark;

  LinearGradient get backgroundGradient => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [bgTop, bgBottom],
      );

  LinearGradient get ctaGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? [sentBubble, romanticDeep]
            : [romanticAccent, romanticDeep],
      );

  LinearGradient get goldGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [accentStart, accentEnd],
      );

  /// Curated 8-color drawing palette taken verbatim from Sanzo Wada combinations.
  List<Color> get drawingColors => [
        romanticAccent, // Signature Wada Red
        textPrimary, // Deep Ink (adapts for light/dark themes)
        accentEnd, // Yellow Ocher / Antique Gold
        pineAccent, // Cossack / Diamine Green
        const Color(0xFFF27291), // Spinel Red (Wada #147)
        const Color(0xFF0093A5), // Cerulean Blue (Wada #264)
        const Color(0xFFEBD3A2), // Ivory Buff (Wada #262)
        const Color(0xFFFFFFFF), // White (Wada #55)
      ];

  static JaanPalette forTheme(
    JaanThemeId id, {
    Brightness platformBrightness = Brightness.light,
  }) {
    return switch (id) {
      // Wada Combos #311, #262 & #325: Ivory Buff + Yellow Ocher + Cossack Green + Pompeian Red
      JaanThemeId.christmasPremium => JaanPalette(
          themeId: id,
          brightness: Brightness.light,
          bgTop: const Color(0xFFFCF9F2),
          bgBottom: const Color(0xFFF3ECE0),
          glassTint: const Color(0xFFFFFDF9),
          glassBorder: const Color(0xFFDDCBB1),
          outline: const Color(0xFF8F8277),
          accentStart: const Color(0xFFEBD3A2), // Ivory Buff
          accentEnd: const Color(0xFFE2B540), // Yellow Ocher
          onAccent: const Color(0xFF231A0B),
          textPrimary: const Color(0xFF1F1918),
          textSecondary: const Color(0xFF5D534D),
          romanticAccent: const Color(0xFFAB2439), // Pompeian Red (Combo #311)
          romanticDeep: const Color(0xFF881B2C),
          pineAccent: const Color(0xFF437742), // Cossack Green (Combo #262)
          sentBubble: const Color(0xFFAB2439),
          onSentBubble: const Color(0xFFFFFFFF),
          receivedBubble: const Color(0xFFFFFFFF),
          onReceivedBubble: const Color(0xFF1F1918),
          shadowColor: const Color(0xFF3E3024),
          pillBackground: const Color(0xFF1B1513).withValues(alpha: 0.62),
          canvasBackdrop: const Color(0xFFFFFDF9),
        ),
      // Wada Combos #251 & #325: Naples Cream + Diamine Green + Yellow Ocher + Wada Red
      JaanThemeId.evergreenLight => JaanPalette(
          themeId: id,
          brightness: Brightness.light,
          bgTop: const Color(0xFFF6F8F3),
          bgBottom: const Color(0xFFEAEEE6),
          glassTint: const Color(0xFFFCFDF9),
          glassBorder: const Color(0xFFD6DEC9),
          outline: const Color(0xFF7F8E87),
          accentStart: const Color(0xFFFBE6A0), // Naples Yellow
          accentEnd: const Color(0xFFE2B540), // Yellow Ocher
          onAccent: const Color(0xFF1C170C),
          textPrimary: const Color(0xFF1A2622),
          textSecondary: const Color(0xFF4C5E57),
          romanticAccent: const Color(0xFFA72144), // Red (Combo #251)
          romanticDeep: const Color(0xFF841835),
          pineAccent: const Color(0xFF1A7444), // Diamine Green (Combo #251)
          sentBubble: const Color(0xFF1A7444),
          onSentBubble: const Color(0xFFFFFFFF),
          receivedBubble: const Color(0xFFFFFFFF),
          onReceivedBubble: const Color(0xFF1A2622),
          shadowColor: const Color(0xFF1F3029),
          pillBackground: const Color(0xFF14211C).withValues(alpha: 0.62),
          canvasBackdrop: const Color(0xFFFAFBF8),
        ),
      // Wada Combo #147: Turquoise Green + Spinel Red + Vandyke Red
      JaanThemeId.rose => JaanPalette(
          themeId: id,
          brightness: Brightness.light,
          bgTop: const Color(0xFFF4FAF7),
          bgBottom: const Color(0xFFE7F2EC),
          glassTint: const Color(0xFFFAFEFC),
          glassBorder: const Color(0xFFB5DECC),
          outline: const Color(0xFF857D7F),
          accentStart: const Color(0xFFB5DECC), // Turquoise Green
          accentEnd: const Color(0xFFF27291), // Spinel Red
          onAccent: const Color(0xFF1D1316),
          textPrimary: const Color(0xFF23181A),
          textSecondary: const Color(0xFF5A4B4E),
          romanticAccent: const Color(0xFF82241F), // Vandyke Red (Combo #147)
          romanticDeep: const Color(0xFF661A16),
          pineAccent: const Color(0xFF3F6C58), // Deepened Pistachio Green (AA)
          sentBubble: const Color(0xFF82241F),
          onSentBubble: const Color(0xFFFFFFFF),
          receivedBubble: const Color(0xFFFFFFFF),
          onReceivedBubble: const Color(0xFF23181A),
          shadowColor: const Color(0xFF2A2624),
          pillBackground: const Color(0xFF211819).withValues(alpha: 0.62),
          canvasBackdrop: const Color(0xFFFBFEFC),
        ),
      // Wada Combos #246 & #137: Sulpher Yellow + Cinnamon Buff + Deep Pine + Brick Red
      JaanThemeId.antwerpSand => JaanPalette(
          themeId: id,
          brightness: Brightness.light,
          bgTop: const Color(0xFFFCF9EE),
          bgBottom: const Color(0xFFF4EEDC),
          glassTint: const Color(0xFFFFFDF7),
          glassBorder: const Color(0xFFE7CFB0),
          outline: const Color(0xFF908174),
          accentStart: const Color(0xFFF5ECC2), // Sulpher Yellow
          accentEnd: const Color(0xFFFDC57E), // Cinnamon Buff
          onAccent: const Color(0xFF241B11),
          textPrimary: const Color(0xFF261D17),
          textSecondary: const Color(0xFF62554B),
          romanticAccent: const Color(0xFFA84222), // Brick Red (Combo #246)
          romanticDeep: const Color(0xFF873319),
          pineAccent: const Color(0xFF3F6C58), // Deepened Pistachio Green (AA)
          sentBubble: const Color(0xFFA84222),
          onSentBubble: const Color(0xFFFFFFFF),
          receivedBubble: const Color(0xFFFFFFFF),
          onReceivedBubble: const Color(0xFF261D17),
          shadowColor: const Color(0xFF3A2D21),
          pillBackground: const Color(0xFF241B14).withValues(alpha: 0.62),
          canvasBackdrop: const Color(0xFFFFFDF7),
        ),
      // Warm Evening Espresso, Wax Seal & Antique Gold (WCAG AA dark)
      JaanThemeId.candlelightNight => JaanPalette(
          themeId: id,
          brightness: Brightness.dark,
          bgTop: const Color(0xFF191412),
          bgBottom: const Color(0xFF120E0D),
          glassTint: const Color(0xFF241D1A),
          glassBorder: const Color(0xFFF0C987).withValues(alpha: 0.24),
          outline: const Color(0xFF7C6B62),
          accentStart: const Color(0xFFF0C987), // Warm Candle Gold
          accentEnd: const Color(0xFFD99B52), // Antique Amber
          onAccent: const Color(0xFF1A130D),
          textPrimary: const Color(0xFFF5EDE3),
          textSecondary: const Color(0xFFC2B3A6),
          romanticAccent: const Color(0xFFD96B78), // Soft Rose Seal (5.0:1 on dark)
          romanticDeep: const Color(0xFF7E2835),
          pineAccent: const Color(0xFF7DB08E), // Soft Sage
          sentBubble: const Color(0xFF9E3746),
          onSentBubble: const Color(0xFFFFF8F5),
          receivedBubble: const Color(0xFF2A221F),
          onReceivedBubble: const Color(0xFFF5EDE3),
          shadowColor: const Color(0xFF090605),
          pillBackground: const Color(0xFF0E0A09).withValues(alpha: 0.72),
          canvasBackdrop: const Color(0xFF1E1815),
        ),
    };
  }

  @override
  JaanPalette copyWith({
    JaanThemeId? themeId,
    Brightness? brightness,
    Color? bgTop,
    Color? bgBottom,
    Color? glassTint,
    Color? glassBorder,
    Color? outline,
    Color? accentStart,
    Color? accentEnd,
    Color? onAccent,
    Color? textPrimary,
    Color? textSecondary,
    Color? romanticAccent,
    Color? romanticDeep,
    Color? pineAccent,
    Color? sentBubble,
    Color? onSentBubble,
    Color? receivedBubble,
    Color? onReceivedBubble,
    Color? shadowColor,
    Color? pillBackground,
    Color? canvasBackdrop,
  }) {
    return JaanPalette(
      themeId: themeId ?? this.themeId,
      brightness: brightness ?? this.brightness,
      bgTop: bgTop ?? this.bgTop,
      bgBottom: bgBottom ?? this.bgBottom,
      glassTint: glassTint ?? this.glassTint,
      glassBorder: glassBorder ?? this.glassBorder,
      outline: outline ?? this.outline,
      accentStart: accentStart ?? this.accentStart,
      accentEnd: accentEnd ?? this.accentEnd,
      onAccent: onAccent ?? this.onAccent,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      romanticAccent: romanticAccent ?? this.romanticAccent,
      romanticDeep: romanticDeep ?? this.romanticDeep,
      pineAccent: pineAccent ?? this.pineAccent,
      sentBubble: sentBubble ?? this.sentBubble,
      onSentBubble: onSentBubble ?? this.onSentBubble,
      receivedBubble: receivedBubble ?? this.receivedBubble,
      onReceivedBubble: onReceivedBubble ?? this.onReceivedBubble,
      shadowColor: shadowColor ?? this.shadowColor,
      pillBackground: pillBackground ?? this.pillBackground,
      canvasBackdrop: canvasBackdrop ?? this.canvasBackdrop,
    );
  }

  @override
  JaanPalette lerp(ThemeExtension<JaanPalette>? other, double t) {
    if (other is! JaanPalette) return this;
    return JaanPalette(
      themeId: t < 0.5 ? themeId : other.themeId,
      brightness: t < 0.5 ? brightness : other.brightness,
      bgTop: Color.lerp(bgTop, other.bgTop, t)!,
      bgBottom: Color.lerp(bgBottom, other.bgBottom, t)!,
      glassTint: Color.lerp(glassTint, other.glassTint, t)!,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t)!,
      outline: Color.lerp(outline, other.outline, t)!,
      accentStart: Color.lerp(accentStart, other.accentStart, t)!,
      accentEnd: Color.lerp(accentEnd, other.accentEnd, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      romanticAccent: Color.lerp(romanticAccent, other.romanticAccent, t)!,
      romanticDeep: Color.lerp(romanticDeep, other.romanticDeep, t)!,
      pineAccent: Color.lerp(pineAccent, other.pineAccent, t)!,
      sentBubble: Color.lerp(sentBubble, other.sentBubble, t)!,
      onSentBubble: Color.lerp(onSentBubble, other.onSentBubble, t)!,
      receivedBubble: Color.lerp(receivedBubble, other.receivedBubble, t)!,
      onReceivedBubble:
          Color.lerp(onReceivedBubble, other.onReceivedBubble, t)!,
      shadowColor: Color.lerp(shadowColor, other.shadowColor, t)!,
      pillBackground: Color.lerp(pillBackground, other.pillBackground, t)!,
      canvasBackdrop: Color.lerp(canvasBackdrop, other.canvasBackdrop, t)!,
    );
  }
}

extension JaanPaletteBuildContext on BuildContext {
  JaanPalette get jaan =>
      Theme.of(this).extension<JaanPalette>() ??
      JaanPalette.forTheme(JaanThemeId.christmasPremium);
}
