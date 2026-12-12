import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noor/app/constants.dart';
import 'package:noor/app/router.dart';
import 'package:noor/core/theme/jaan_theme.dart';
import 'package:noor/features/settings/settings_controller.dart';

class JaanApp extends ConsumerWidget {
  const JaanApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsControllerProvider);
    final router = ref.watch(routerProvider);
    final platformBrightness = MediaQuery.platformBrightnessOf(context);

    return MaterialApp.router(
      title: NoorConstants.appName,
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.light,
      theme: JaanTheme.build(
        settings.themeId,
        platformBrightness: platformBrightness,
      ),
      darkTheme: JaanTheme.build(
        settings.themeId,
        platformBrightness: platformBrightness,
      ),
      routerConfig: router,
    );
  }
}
