import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';
import 'package:noor/app/constants.dart';
import 'package:noor/core/theme/theme_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _prefThemeKey = 'jaan_selected_theme';
const _prefSnowKey = 'jaan_snow_enabled';
const _prefDecemberPromptDismissedKey = 'jaan_december_prompt_dismissed';
const _prefQuietAlertsKey = 'noor_quiet_alerts';
const _prefMeetupDateMsKey = 'noor_meetup_date_ms';
const _prefRecoveryKey = 'noor_recovery_key';

class SettingsState {
  const SettingsState({
    this.themeId = JaanThemeId.christmasPremium,
    this.snowEnabled = true,
    this.decemberPromptDismissed = false,
    this.quietAlerts = true,
    this.meetupDate,
    this.recoveryKey,
  });

  final JaanThemeId themeId;
  final bool snowEnabled;
  final bool decemberPromptDismissed;
  final bool quietAlerts;
  final DateTime? meetupDate;
  final String? recoveryKey;

  bool get shouldSuggestChristmasTheme {
    final isDecember = DateTime.now().month == DateTime.december;
    return isDecember &&
        themeId != JaanThemeId.evergreenLight &&
        !decemberPromptDismissed;
  }

  int? daysUntilMeetup([DateTime? now]) {
    if (meetupDate == null) return null;
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    final target = DateTime(meetupDate!.year, meetupDate!.month, meetupDate!.day);
    final diff = target.difference(today).inDays;
    return diff < 0 ? 0 : diff;
  }

  SettingsState copyWith({
    JaanThemeId? themeId,
    bool? snowEnabled,
    bool? decemberPromptDismissed,
    bool? quietAlerts,
    DateTime? meetupDate,
    bool clearMeetupDate = false,
    String? recoveryKey,
  }) {
    return SettingsState(
      themeId: themeId ?? this.themeId,
      snowEnabled: snowEnabled ?? this.snowEnabled,
      decemberPromptDismissed:
          decemberPromptDismissed ?? this.decemberPromptDismissed,
      quietAlerts: quietAlerts ?? this.quietAlerts,
      meetupDate: clearMeetupDate ? null : (meetupDate ?? this.meetupDate),
      recoveryKey: recoveryKey ?? this.recoveryKey,
    );
  }
}

final sharedPreferencesProvider = Provider<SharedPreferences?>((ref) => null);

final settingsControllerProvider =
    NotifierProvider<SettingsController, SettingsState>(SettingsController.new);

class SettingsController extends Notifier<SettingsState> {
  @override
  SettingsState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    if (prefs == null) return const SettingsState();

    final savedTheme = JaanThemeId.fromId(prefs.getString(_prefThemeKey));
    final snow = prefs.getBool(_prefSnowKey) ?? true;
    final dismissed = prefs.getBool(_prefDecemberPromptDismissedKey) ?? false;
    final quietAlerts = prefs.getBool(_prefQuietAlertsKey) ?? true;
    final meetupMs = prefs.getInt(_prefMeetupDateMsKey);
    final recoveryKey = prefs.getString(_prefRecoveryKey);

    return SettingsState(
      themeId: savedTheme,
      snowEnabled: snow,
      decemberPromptDismissed: dismissed,
      quietAlerts: quietAlerts,
      meetupDate: meetupMs != null
          ? DateTime.fromMillisecondsSinceEpoch(meetupMs)
          : null,
      recoveryKey: recoveryKey,
    );
  }

  Future<void> setTheme(JaanThemeId themeId) async {
    state = state.copyWith(themeId: themeId);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs?.setString(_prefThemeKey, themeId.id);
    await _syncWidgetTheme(themeId);
  }

  Future<void> setSnowEnabled(bool enabled) async {
    state = state.copyWith(snowEnabled: enabled);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs?.setBool(_prefSnowKey, enabled);
  }

  Future<void> setQuietAlerts(bool enabled) async {
    state = state.copyWith(quietAlerts: enabled);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs?.setBool(_prefQuietAlertsKey, enabled);
  }

  Future<void> setMeetupDate(DateTime? date) async {
    final prefs = ref.read(sharedPreferencesProvider);
    if (date == null) {
      state = state.copyWith(clearMeetupDate: true);
      await prefs?.remove(_prefMeetupDateMsKey);
      return;
    }
    state = state.copyWith(meetupDate: date);
    await prefs?.setInt(_prefMeetupDateMsKey, date.millisecondsSinceEpoch);
  }

  Future<String> generateRecoveryKey() async {
    final rng = Random.secure();
    const alphabet = NoorConstants.inviteCodeAlphabet;
    String block() =>
        List.generate(4, (_) => alphabet[rng.nextInt(alphabet.length)]).join();
    final key = 'NOOR-${block()}-${block()}';
    state = state.copyWith(recoveryKey: key);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs?.setString(_prefRecoveryKey, key);
    return key;
  }

  Future<void> dismissDecemberPrompt() async {
    state = state.copyWith(decemberPromptDismissed: true);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs?.setBool(_prefDecemberPromptDismissedKey, true);
  }

  Future<void> _syncWidgetTheme(JaanThemeId themeId) async {
    try {
      await HomeWidget.setAppGroupId(NoorConstants.iosAppGroupId);
      await HomeWidget.saveWidgetData<String>(
        NoorConstants.widgetKeyThemeId,
        themeId.id,
      );
      await HomeWidget.updateWidget(
        iOSName: NoorConstants.iosWidgetKind,
        qualifiedAndroidName: NoorConstants.androidSmallWidgetQualifiedName,
      );
      await HomeWidget.updateWidget(
        iOSName: NoorConstants.iosWidgetKind,
        qualifiedAndroidName: NoorConstants.androidMediumWidgetQualifiedName,
      );
    } catch (_) {
      // Safe no-op in widget tests or unsupported platforms.
    }
  }
}
