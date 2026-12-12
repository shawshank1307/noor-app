import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:home_widget/home_widget.dart';
import 'package:noor/app/constants.dart';
import 'package:workmanager/workmanager.dart';

/// Top-level background entry point for Android WorkManager & iOS BGTask fallback.
@pragma('vm:entry-point')
void jaanWorkmanagerDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    try {
      await HomeWidget.setAppGroupId(NoorConstants.iosAppGroupId);
      await HomeWidget.updateWidget(
        iOSName: NoorConstants.iosWidgetKind,
        qualifiedAndroidName: NoorConstants.androidSmallWidgetQualifiedName,
      );
      await HomeWidget.updateWidget(
        iOSName: NoorConstants.iosWidgetKind,
        qualifiedAndroidName: NoorConstants.androidMediumWidgetQualifiedName,
      );
      return true;
    } catch (_) {
      return false;
    }
  });
}

/// Schedules periodic fallback widget refreshes so relative time labels stay fresh
/// and cached state recovers even if a silent push was missed.
class WidgetBackgroundScheduler {
  const WidgetBackgroundScheduler._();

  static Future<void> initializeAndSchedule() async {
    if (!Platform.isAndroid) return;
    try {
      await Workmanager().initialize(jaanWorkmanagerDispatcher);
      await Workmanager().registerPeriodicTask(
        NoorConstants.workManagerTaskName,
        NoorConstants.workManagerTaskName,
        frequency: const Duration(minutes: 15),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      );
    } catch (_) {
      // Background registration is best-effort and must never throw at startup.
    }
  }
}
