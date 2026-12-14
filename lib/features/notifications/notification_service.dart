import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:noor/app/constants.dart';
import 'package:noor/core/theme/theme_tokens.dart';
import 'package:noor/features/auth/data/auth_repository.dart';
import 'package:noor/features/moments/domain/moment_model.dart';
import 'package:noor/features/widget_sync/widget_sync_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _prefNotificationPrimerDismissed = 'jaan_notif_primer_dismissed';

final FlutterLocalNotificationsPlugin _localNotifications =
    FlutterLocalNotificationsPlugin();

/// Top-level FCM background handler invoked even when app is terminated (Android data-only).
@pragma('vm:entry-point')
Future<void> jaanFirebaseBackgroundHandler(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (_) {}

  await _handleIncomingMomentPush(message, showLocalNotification: true);
}

Future<void> _handleIncomingMomentPush(
  RemoteMessage message, {
  required bool showLocalNotification,
}) async {
  final data = message.data;
  final type = data['type'] as String? ?? '';
  if (type != 'new_moment') {
    if (showLocalNotification && message.notification != null && Platform.isAndroid) {
      await _displayLocalAlert(
        title: message.notification!.title ?? 'Noor',
        body: message.notification!.body ?? '',
      );
    }
    return;
  }

  final imageUrl = data['imageUrl'] as String? ?? '';
  final caption = data['caption'] as String? ?? '';
  final senderName = (data['senderName'] as String?)?.trim().isNotEmpty == true
      ? (data['senderName'] as String).trim()
      : 'Partner';
  final momentId = data['momentId'] as String? ?? '';
  final momentType = data['momentType'] as String? ?? 'photo';
  final createdAtMs =
      int.tryParse(data['createdAtMs']?.toString() ?? '') ??
          DateTime.now().millisecondsSinceEpoch;

  try {
    final prefs = await SharedPreferences.getInstance();
    final themeId = JaanThemeId.fromId(prefs.getString('jaan_selected_theme'));

    if (momentType == 'text') {
      await WidgetSyncService().syncMoment(
        moment: MomentModel(
          id: momentId,
          pairId: data['pairId'] as String? ?? '',
          senderUid: '',
          senderName: senderName,
          imageUrl: '',
          caption: caption,
          type: MomentType.text,
          createdAt: DateTime.fromMillisecondsSinceEpoch(createdAtMs),
        ),
        themeId: themeId,
      );
    } else if (imageUrl.isNotEmpty) {
      final response = await http
          .get(Uri.parse(imageUrl))
          .timeout(const Duration(seconds: 15));
      if (response.statusCode >= 200 &&
          response.statusCode < 300 &&
          response.bodyBytes.isNotEmpty) {
        await WidgetSyncService().syncFromBytes(
          momentId: momentId,
          imageBytes: Uint8List.fromList(response.bodyBytes),
          caption: caption,
          senderName: senderName,
          timestampMs: createdAtMs,
          themeId: themeId,
        );
      }
    }
  } catch (_) {
    // Background image cache errors must never crash isolate.
  }

  if (showLocalNotification && Platform.isAndroid) {
    var quietAlerts = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      quietAlerts = prefs.getBool('noor_quiet_alerts') ?? true;
    } catch (_) {}

    await _displayLocalAlert(
      title: '$senderName updated your widget',
      body: quietAlerts
          ? 'Open Noor or glance at your Home Screen.'
          : (caption.isNotEmpty
              ? caption
              : 'Open Noor or check your widget.'),
    );
  }
}

Future<void> _initLocalNotificationsPlugin() async {
  const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
  const darwinInit = DarwinInitializationSettings(
    requestAlertPermission: false,
    requestBadgePermission: false,
    requestSoundPermission: false,
  );
  const initSettings = InitializationSettings(
    android: androidInit,
    iOS: darwinInit,
  );
  await _localNotifications.initialize(settings: initSettings);

  if (Platform.isAndroid) {
    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(
      const AndroidNotificationChannel(
        NoorConstants.androidNotificationChannelId,
        NoorConstants.androidNotificationChannelName,
        description: NoorConstants.androidNotificationChannelDescription,
        importance: Importance.high,
      ),
    );
  }
}

Future<void> _displayLocalAlert({
  required String title,
  required String body,
}) async {
  await _initLocalNotificationsPlugin();
  const androidDetails = AndroidNotificationDetails(
    NoorConstants.androidNotificationChannelId,
    NoorConstants.androidNotificationChannelName,
    channelDescription: NoorConstants.androidNotificationChannelDescription,
    importance: Importance.high,
    priority: Priority.high,
  );
  const iosDetails = DarwinNotificationDetails(
    presentAlert: true,
    presentBadge: true,
    presentSound: true,
  );
  await _localNotifications.show(
    id: DateTime.now().millisecondsSinceEpoch.remainder(100000),
    title: title,
    body: body,
    notificationDetails: const NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    ),
  );
}

final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService(ref);
});

class NotificationService {
  NotificationService(this._ref);

  final Ref _ref;
  bool _initialized = false;
  StreamSubscription<String>? _tokenSub;
  StreamSubscription<RemoteMessage>? _foregroundSub;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    try {
      await _initLocalNotificationsPlugin();
    } catch (_) {}

    if (!_ref.read(firebaseReadyProvider)) return;

    try {
      await FirebaseMessaging.instance
          .setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      _foregroundSub = FirebaseMessaging.onMessage.listen((message) {
        _handleIncomingMomentPush(message, showLocalNotification: true);
      });
    } catch (_) {}
  }

  Future<bool> isPermissionGranted() async {
    if (!_ref.read(firebaseReadyProvider)) return false;
    try {
      final settings =
          await FirebaseMessaging.instance.getNotificationSettings();
      return settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
    } catch (_) {
      return false;
    }
  }

  Future<bool> shouldShowPermissionPrimer(SharedPreferences? prefs) async {
    if (!_ref.read(firebaseReadyProvider)) return false;
    if (prefs?.getBool(_prefNotificationPrimerDismissed) ?? false) {
      return false;
    }
    return !(await isPermissionGranted());
  }

  Future<void> dismissPrimer(SharedPreferences? prefs) async {
    await prefs?.setBool(_prefNotificationPrimerDismissed, true);
  }

  /// Requests OS notification permission gracefully and binds FCM token sync.
  Future<bool> requestPermissionAndSyncToken(String uid) async {
    if (!_ref.read(firebaseReadyProvider)) return false;
    try {
      final settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );

      if (Platform.isAndroid) {
        final androidPlugin = _localNotifications
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>();
        await androidPlugin?.requestNotificationsPermission();
      }

      final granted =
          settings.authorizationStatus == AuthorizationStatus.authorized ||
              settings.authorizationStatus == AuthorizationStatus.provisional;

      if (granted) {
        await syncTokenForUser(uid);
      }
      return granted;
    } catch (_) {
      return false;
    }
  }

  Future<void> syncTokenForUser(String uid) async {
    if (!_ref.read(firebaseReadyProvider)) return;
    try {
      _tokenSub ??= FirebaseMessaging.instance.onRegistered.listen((token) {
        final currentUid =
            _ref.read(authRepositoryProvider).currentFirebaseUser?.uid ?? uid;
        if (token.isNotEmpty) {
          _ref.read(authRepositoryProvider).updateFcmToken(currentUid, token);
        }
      });

      await FirebaseMessaging.instance.register();
    } catch (_) {}
  }

  void dispose() {
    _tokenSub?.cancel();
    _foregroundSub?.cancel();
  }
}
