import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';
import 'package:http/http.dart' as http;
import 'package:noor/app/constants.dart';
import 'package:noor/core/theme/theme_tokens.dart';
import 'package:noor/features/moments/domain/moment_model.dart';

final widgetSyncServiceProvider = Provider<WidgetSyncService>((ref) {
  return WidgetSyncService();
});

/// Persists the partner's latest moment image or text note in the platform's
/// shared widget container and triggers native Android Glance / iOS WidgetKit refresh.
class WidgetSyncService {
  Future<void> syncMoment({
    required MomentModel moment,
    required JaanThemeId themeId,
  }) async {
    try {
      await HomeWidget.setAppGroupId(NoorConstants.iosAppGroupId);

      if (moment.isTextOnly) {
        await HomeWidget.saveWidgetData<bool>(
          NoorConstants.widgetKeyIsTextOnly,
          true,
        );
      } else {
        await HomeWidget.saveWidgetData<bool>(
          NoorConstants.widgetKeyIsTextOnly,
          false,
        );
        final lastMomentId = await HomeWidget.getWidgetData<String>(
          NoorConstants.widgetKeyMomentId,
        );
        final existingPath = await HomeWidget.getWidgetData<String>(
          NoorConstants.widgetKeyImagePath,
        );
        final hasCachedFile = existingPath != null &&
            existingPath.isNotEmpty &&
            await File(existingPath).exists();

        if (lastMomentId != moment.id || !hasCachedFile) {
          Uint8List? bytes;
          if (moment.imageUrl.startsWith('asset:')) {
            final assetPath = moment.imageUrl.substring('asset:'.length);
            final bd = await rootBundle.load(assetPath);
            bytes = bd.buffer.asUint8List();
          } else if (moment.imageUrl.startsWith('file://')) {
            final file = File(Uri.parse(moment.imageUrl).toFilePath());
            if (await file.exists()) {
              bytes = await file.readAsBytes();
            }
          } else if (moment.imageUrl.isNotEmpty) {
            final response = await http
                .get(Uri.parse(moment.imageUrl))
                .timeout(const Duration(seconds: 15));
            if (response.statusCode >= 200 &&
                response.statusCode < 300 &&
                response.bodyBytes.isNotEmpty) {
              bytes = Uint8List.fromList(response.bodyBytes);
            }
          }
          if (bytes != null && bytes.isNotEmpty) {
            await HomeWidget.saveFile(
              NoorConstants.widgetKeyImagePath,
              bytes,
              extension: 'jpg',
              appGroupId: NoorConstants.iosAppGroupId,
            );
          }
        }
      }

      await HomeWidget.saveWidgetData<String>(
        NoorConstants.widgetKeyMomentId,
        moment.id,
      );
      await HomeWidget.saveWidgetData<String>(
        NoorConstants.widgetKeyCaption,
        moment.caption,
      );
      await HomeWidget.saveWidgetData<String>(
        NoorConstants.widgetKeySenderName,
        moment.senderName,
      );
      await HomeWidget.saveWidgetData<int>(
        NoorConstants.widgetKeyTimestampMs,
        moment.createdAt.millisecondsSinceEpoch,
      );
      await HomeWidget.saveWidgetData<String>(
        NoorConstants.widgetKeyThemeId,
        themeId.id,
      );
      await HomeWidget.saveWidgetData<bool>(
        NoorConstants.widgetKeyHasMoment,
        true,
      );

      await _triggerNativeRefresh();
    } catch (_) {
      // Widget updates are best-effort and must never throw unhandled UI exceptions.
    }
  }

  /// Syncs a locally received image payload (e.g. from FCM data message) without network fetch.
  Future<void> syncFromBytes({
    required String momentId,
    required Uint8List imageBytes,
    required String caption,
    required String senderName,
    required int timestampMs,
    required JaanThemeId themeId,
  }) async {
    try {
      await HomeWidget.setAppGroupId(NoorConstants.iosAppGroupId);
      await HomeWidget.saveFile(
        NoorConstants.widgetKeyImagePath,
        imageBytes,
        extension: 'jpg',
        appGroupId: NoorConstants.iosAppGroupId,
      );
      await HomeWidget.saveWidgetData<bool>(
        NoorConstants.widgetKeyIsTextOnly,
        false,
      );
      await HomeWidget.saveWidgetData<String>(
        NoorConstants.widgetKeyMomentId,
        momentId,
      );
      await HomeWidget.saveWidgetData<String>(
        NoorConstants.widgetKeyCaption,
        caption,
      );
      await HomeWidget.saveWidgetData<String>(
        NoorConstants.widgetKeySenderName,
        senderName,
      );
      await HomeWidget.saveWidgetData<int>(
        NoorConstants.widgetKeyTimestampMs,
        timestampMs,
      );
      await HomeWidget.saveWidgetData<String>(
        NoorConstants.widgetKeyThemeId,
        themeId.id,
      );
      await HomeWidget.saveWidgetData<bool>(
        NoorConstants.widgetKeyHasMoment,
        true,
      );
      await _triggerNativeRefresh();
    } catch (_) {}
  }

  Future<void> syncEmptyOrTheme({required JaanThemeId themeId}) async {
    try {
      await HomeWidget.setAppGroupId(NoorConstants.iosAppGroupId);
      await HomeWidget.saveWidgetData<String>(
        NoorConstants.widgetKeyThemeId,
        themeId.id,
      );
      await _triggerNativeRefresh();
    } catch (_) {}
  }

  Future<void> clearWidgetCache() async {
    try {
      await HomeWidget.setAppGroupId(NoorConstants.iosAppGroupId);
      await HomeWidget.saveWidgetData<String?>(
        NoorConstants.widgetKeyImagePath,
        null,
      );
      await HomeWidget.saveWidgetData<String?>(
        NoorConstants.widgetKeyCaption,
        null,
      );
      await HomeWidget.saveWidgetData<String?>(
        NoorConstants.widgetKeyMomentId,
        null,
      );
      await HomeWidget.saveWidgetData<bool>(
        NoorConstants.widgetKeyIsTextOnly,
        false,
      );
      await HomeWidget.saveWidgetData<bool>(
        NoorConstants.widgetKeyHasMoment,
        false,
      );
      await _triggerNativeRefresh();
    } catch (_) {}
  }

  Future<void> _triggerNativeRefresh() async {
    await HomeWidget.updateWidget(
      iOSName: NoorConstants.iosWidgetKind,
      qualifiedAndroidName: NoorConstants.androidSmallWidgetQualifiedName,
    );
    await HomeWidget.updateWidget(
      iOSName: NoorConstants.iosWidgetKind,
      qualifiedAndroidName: NoorConstants.androidMediumWidgetQualifiedName,
    );
  }
}
