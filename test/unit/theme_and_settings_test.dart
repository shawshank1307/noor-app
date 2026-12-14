import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/core/theme/theme_tokens.dart';
import 'package:noor/features/settings/settings_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

double _channelLinear(double c) =>
    c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

double _relativeLuminance(Color color) {
  final r = _channelLinear(color.r);
  final g = _channelLinear(color.g);
  final b = _channelLinear(color.b);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

double _contrastRatio(Color a, Color b) {
  final l1 = _relativeLuminance(a);
  final l2 = _relativeLuminance(b);
  final bright = math.max(l1, l2);
  final dark = math.min(l1, l2);
  return (bright + 0.05) / (dark + 0.05);
}

void main() {
  group('Sanzo Wada UI V2 4-palette tokens & WCAG AA contrast', () {
    test('defaults to Cranberry & Cream theme and exposes 4 curated palettes', () {
      const state = SettingsState();
      expect(state.themeId, JaanThemeId.christmasPremium);
      expect(state.themeId.label, 'Cranberry & Cream');
      expect(JaanThemeId.values.length, 4);
      expect(state.snowEnabled, isTrue);
      expect(state.quietAlerts, isTrue);
    });

    test('all Wada themes satisfy WCAG AA (>= 4.5:1) contrast on text & bubbles',
        () {
      for (final id in JaanThemeId.values) {
        final palette = JaanPalette.forTheme(id);
        expect(
          _contrastRatio(palette.textPrimary, palette.bgTop),
          greaterThanOrEqualTo(4.5),
          reason: '${id.id} primary text on bgTop',
        );
        expect(
          _contrastRatio(palette.textPrimary, palette.bgBottom),
          greaterThanOrEqualTo(4.5),
          reason: '${id.id} primary text on bgBottom',
        );
        expect(
          _contrastRatio(palette.textSecondary, palette.bgBottom),
          greaterThanOrEqualTo(4.5),
          reason: '${id.id} secondary text on bgBottom',
        );
        expect(
          _contrastRatio(palette.onSentBubble, palette.sentBubble),
          greaterThanOrEqualTo(4.5),
          reason: '${id.id} sent bubble contrast',
        );
        expect(
          _contrastRatio(palette.onSentBubble, palette.ctaGradient.colors.first),
          greaterThanOrEqualTo(4.5),
          reason: '${id.id} primary CTA contrast',
        );
        expect(
          _contrastRatio(palette.romanticAccent, palette.bgTop),
          greaterThanOrEqualTo(4.5),
          reason: '${id.id} romantic accent contrast on bgTop',
        );
        expect(
          _contrastRatio(palette.onReceivedBubble, palette.receivedBubble),
          greaterThanOrEqualTo(4.5),
          reason: '${id.id} received bubble contrast',
        );
        expect(palette.drawingColors.length, 8);
      }
    });
  });

  group('SettingsController persistence', () {
    test('persists selected theme and snow toggle in SharedPreferences',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      expect(
        container.read(settingsControllerProvider).themeId,
        JaanThemeId.christmasPremium,
      );

      await container
          .read(settingsControllerProvider.notifier)
          .setTheme(JaanThemeId.rose);
      await container
          .read(settingsControllerProvider.notifier)
          .setSnowEnabled(false);

      expect(
        container.read(settingsControllerProvider).themeId,
        JaanThemeId.rose,
      );
      expect(container.read(settingsControllerProvider).snowEnabled, isFalse);

      final nextContainer = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(nextContainer.dispose);
      expect(
        nextContainer.read(settingsControllerProvider).themeId,
        JaanThemeId.rose,
      );
      expect(nextContainer.read(settingsControllerProvider).snowEnabled, isFalse);
    });

    test('persists quietAlerts, meetupDate countdown, and recoveryKey',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      final ctrl = container.read(settingsControllerProvider.notifier);
      await ctrl.setQuietAlerts(false);
      final target = DateTime(2026, 12, 24);
      await ctrl.setMeetupDate(target);
      final key = await ctrl.generateRecoveryKey();

      final state = container.read(settingsControllerProvider);
      expect(state.quietAlerts, isFalse);
      expect(state.daysUntilMeetup(DateTime(2026, 12, 14)), 10);
      expect(key.startsWith('NOOR-'), isTrue);
      expect(state.recoveryKey, key);
    });
  });
}
