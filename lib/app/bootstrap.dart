import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/widgets.dart';
import 'package:home_widget/home_widget.dart';
import 'package:noor/app/constants.dart';
import 'package:noor/features/notifications/notification_service.dart';
import 'package:noor/features/widget_sync/background_refresh.dart';
import 'package:shared_preferences/shared_preferences.dart';

class BootstrapResult {
  const BootstrapResult({
    required this.sharedPreferences,
    required this.firebaseInitialized,
  });

  final SharedPreferences sharedPreferences;
  final bool firebaseInitialized;
}

Future<BootstrapResult> bootstrapJaan() async {
  WidgetsFlutterBinding.ensureInitialized();

  final prefs = await SharedPreferences.getInstance();

  var firebaseReady = false;
  try {
    await Firebase.initializeApp();
    firebaseReady = Firebase.apps.isNotEmpty;
    if (firebaseReady) {
      FirebaseMessaging.onBackgroundMessage(jaanFirebaseBackgroundHandler);
    }
  } catch (e) {
    debugPrint('Firebase initialization skipped (add native config): $e');
  }

  try {
    await HomeWidget.setAppGroupId(NoorConstants.iosAppGroupId);
  } catch (e) {
    debugPrint('HomeWidget AppGroup setup skipped: $e');
  }

  await WidgetBackgroundScheduler.initializeAndSchedule();

  return BootstrapResult(
    sharedPreferences: prefs,
    firebaseInitialized: firebaseReady,
  );
}
