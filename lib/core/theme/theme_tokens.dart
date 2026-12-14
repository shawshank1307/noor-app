import 'package:material_ui/material_ui.dart';

/// Four curated Sanzo Wada-inspired couple palettes (`Cranberry & Cream`,
/// `Evergreen & Gold`, `Rose & Mist`, and `Candlelight Night`).
/// Stored verbatim in SharedPreferences / AppGroup so native widgets stay synced.
enum JaanThemeId {
  christmasPremium(
    id: 'wada_pompeian_ivory',
    label: 'Cranberry & Cream',
    subtitle: 'Everyday romance · warm paper',
    supportsSnow: true,
  ),
  evergreenLight(
    id: 'wada_diamine_naples',
    label: 'Evergreen & Gold',
    subtitle: 'Christmas · snow motes',
    supportsSnow: true,
  ),
  rose(
    id: 'wada_vandyke_turquoise',
    label: 'Rose & Mist',
    subtitle: 'Soft, cool morning',
    supportsSnow: false,
  ),
  candlelightNight(
    id: 'wada_candlelight_night',
    label: 'Candlelight Night',
    subtitle: 'Dark · espresso & antique gold',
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

/// High-contrast 60-30-10 Sanzo Wada palette passed via [ThemeData.extensions].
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

  /// Primary theme accent used for CTAs, titles & heart actions.
  final Color romanticAccent;
  final Color romanticDeep;

  /// Evergreen / Mint pigment reserved strictly for "live / waiting" status dots.
  final Color pineAccent;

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

  /// Curated 8-color drawing ink palette anchored by theme pigments & Antique Gold.
  List<Color> get drawingColors => [
        romanticAccent, // Cranberry / Evergreen / Rose Seal
        textPrimary, // Deep Ink / Dark Text
        accentEnd, // Gold jewel accent
        pineAccent, // Evergreen / Mint
        const Color(0xFFD96B84), // Rose Pink
        const Color(0xFF008A9B), // Cerulean
        const Color(0xFFF6E1E3), // Blush
        const Color(0xFFFFFFFF), // White
      ];

  static JaanPalette forTheme(
    JaanThemeId id, {
    Brightness platformBrightness = Brightness.light,
  }) {
    return switch (id) {
      // Theme 1: Cranberry & Cream (Everyday romance · warm paper)
      JaanThemeId.christmasPremium => JaanPalette(
          themeId: id,
          brightness: Brightness.light,
          bgTop: const Color(0xFFFBF5EC), // Cream
          bgBottom: const Color(0xFFF3EADB), // Parchment
          glassTint: const Color(0xFFFFFFFF), // Paper
          glassBorder: const Color(0xFFE3D5C1),
          outline: const Color(0xFF8C777A),
          accentStart: const Color(0xFFF6E1E3), // Blush
          accentEnd: const Color(0xFFC9972B), // Gold (jewel accent only)
          onAccent: const Color(0xFF2B1A1F),
          textPrimary: const Color(0xFF2B1A1F), // Ink (15.3:1 on Cream)
          textSecondary: const Color(0xFF6A5558), // Muted (6.3:1 on Cream)
          romanticAccent: const Color(0xFFA3182F), // Cranberry (7.7:1 white)
          romanticDeep: const Color(0xFF7C1022), // Wine
          pineAccent: const Color(0xFF1E5B45), // Evergreen (live/waiting)
          sentBubble: const Color(0xFFA3182F),
          onSentBubble: const Color(0xFFFFFFFF),
          receivedBubble: const Color(0xFFFFFFFF),
          onReceivedBubble: const Color(0xFF2B1A1F),
          shadowColor: const Color(0xFF2B1A1F),
          pillBackground: const Color(0xFF2B1A1F).withValues(alpha: 0.72),
          canvasBackdrop: const Color(0xFFFFFFFF),
        ),
      // Theme 2: Evergreen & Gold (Christmas · snow motes)
      JaanThemeId.evergreenLight => JaanPalette(
          themeId: id,
          brightness: Brightness.light,
          bgTop: const Color(0xFFFBF5EC), // Cream
          bgBottom: const Color(0xFFF3EADB), // Parchment
          glassTint: const Color(0xFFFFFFFF),
          glassBorder: const Color(0xFFD6DEC9),
          outline: const Color(0xFF6E7D73),
          accentStart: const Color(0xFFEBD3A2),
          accentEnd: const Color(0xFFC9972B), // Gold
          onAccent: const Color(0xFF1C170C),
          textPrimary: const Color(0xFF1E2622),
          textSecondary: const Color(0xFF4D5E55),
          romanticAccent: const Color(0xFF1E5B45), // Evergreen primary
          romanticDeep: const Color(0xFF134231),
          pineAccent: const Color(0xFFA3182F), // Cranberry live status dot
          sentBubble: const Color(0xFF1E5B45),
          onSentBubble: const Color(0xFFFFFFFF),
          receivedBubble: const Color(0xFFFFFFFF),
          onReceivedBubble: const Color(0xFF1E2622),
          shadowColor: const Color(0xFF1E2622),
          pillBackground: const Color(0xFF1E2622).withValues(alpha: 0.74),
          canvasBackdrop: const Color(0xFFFFFFFF),
        ),
      // Theme 3: Rose & Mist (Soft, cool morning)
      JaanThemeId.rose => JaanPalette(
          themeId: id,
          brightness: Brightness.light,
          bgTop: const Color(0xFFF4FAF7),
          bgBottom: const Color(0xFFE7F2EC),
          glassTint: const Color(0xFFFFFFFF),
          glassBorder: const Color(0xFFB5DECC),
          outline: const Color(0xFF7D7476),
          accentStart: const Color(0xFFB5DECC),
          accentEnd: const Color(0xFFC9972B),
          onAccent: const Color(0xFF23181A),
          textPrimary: const Color(0xFF23181A),
          textSecondary: const Color(0xFF5A4B4E),
          romanticAccent: const Color(0xFF962939),
          romanticDeep: const Color(0xFF721D2A),
          pineAccent: const Color(0xFF1E5B45),
          sentBubble: const Color(0xFF962939),
          onSentBubble: const Color(0xFFFFFFFF),
          receivedBubble: const Color(0xFFFFFFFF),
          onReceivedBubble: const Color(0xFF23181A),
          shadowColor: const Color(0xFF23181A),
          pillBackground: const Color(0xFF23181A).withValues(alpha: 0.72),
          canvasBackdrop: const Color(0xFFFFFFFF),
        ),
      // Theme 4: Candlelight Night (Dark · espresso & antique gold)
      JaanThemeId.candlelightNight => JaanPalette(
          themeId: id,
          brightness: Brightness.dark,
          bgTop: const Color(0xFF130D0F), // Espresso
          bgBottom: const Color(0xFF0C0709),
          glassTint: const Color(0xFF241A1D), // Surface
          glassBorder: const Color(0xFF47363B),
          outline: const Color(0xFF7E686B),
          accentStart: const Color(0xFFE4BB62), // Antique gold
          accentEnd: const Color(0xFFE4BB62),
          onAccent: const Color(0xFF130D0F),
          textPrimary: const Color(0xFFF8EDE8), // Text (15+:1)
          textSecondary: const Color(0xFFBBA8A6), // Muted (~8.5:1)
          romanticAccent: const Color(0xFFD96B78), // High-contrast rose text/link accent (5.0:1)
          romanticDeep: const Color(0xFF8E253B),
          pineAccent: const Color(0xFF6FCB9F), // Mint (live/waiting)
          sentBubble: const Color(0xFFC23A55), // Rose seal button fill (5.2:1 white)
          onSentBubble: const Color(0xFFFFFFFF),
          receivedBubble: const Color(0xFF241A1D),
          onReceivedBubble: const Color(0xFFF8EDE8),
          shadowColor: const Color(0xFF000000),
          pillBackground: const Color(0xFF130D0F).withValues(alpha: 0.84),
          canvasBackdrop: const Color(0xFF241A1D),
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
