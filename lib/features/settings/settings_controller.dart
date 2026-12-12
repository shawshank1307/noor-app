import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';
import 'package:noor/app/constants.dart';
import 'package:noor/core/theme/theme_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _prefThemeKey = 'jaan_selected_theme';
const _prefSnowKey = 'jaan_snow_enabled';
const _prefDecemberPromptDismissedKey = 'jaan_december_prompt_dismissed';

class SettingsState {
  const SettingsState({
    this.themeId = JaanThemeId.christmasPremium,
    this.snowEnabled = true,
    this.decemberPromptDismissed = false,
  });

  final JaanThemeId themeId;
  final bool snowEnabled;
  final bool decemberPromptDismissed;

  bool get shouldSuggestChristmasTheme {
    final isDecember = DateTime.now().month == DateTime.december;
    return isDecember &&
        themeId != JaanThemeId.christmasPremium &&
        !decemberPromptDismissed;
  }

  SettingsState copyWith({
    JaanThemeId? themeId,
    bool? snowEnabled,
    bool? decemberPromptDismissed,
  }) {
    return SettingsState(
      themeId: themeId ?? this.themeId,
      snowEnabled: snowEnabled ?? this.snowEnabled,
      decemberPromptDismissed:
          decemberPromptDismissed ?? this.decemberPromptDismissed,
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

    return SettingsState(
      themeId: savedTheme,
      snowEnabled: snow,
      decemberPromptDismissed: dismissed,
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
