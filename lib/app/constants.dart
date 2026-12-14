/// Application-wide constants shared across features and native widget bridges.
class NoorConstants {
  const NoorConstants._();

  static const String appName = 'Noor';
  static const String bundleId = 'com.noor.app';

  /// Shared iOS App Group identifier used by Runner, WidgetKit, and NotificationService.
  static const String iosAppGroupId = 'group.com.noor.app';

  /// Native widget identifiers for `home_widget`.
  static const String iosWidgetKind = 'NoorWidget';
  static const String androidSmallWidgetQualifiedName =
      'com.noor.app.widget.NoorWidgetSmallReceiver';
  static const String androidMediumWidgetQualifiedName =
      'com.noor.app.widget.NoorWidgetMediumReceiver';

  /// HomeWidget SharedPreferences / UserDefaults keys.
  static const String widgetKeyImagePath = 'noor_latest_image_path';
  static const String widgetKeyCaption = 'noor_latest_caption';
  static const String widgetKeySenderName = 'noor_latest_sender_name';
  static const String widgetKeyTimestampMs = 'noor_latest_timestamp_ms';
  static const String widgetKeyThemeId = 'noor_theme_id';
  static const String widgetKeyHasMoment = 'noor_has_moment';
  static const String widgetKeyMomentId = 'noor_latest_moment_id';
  static const String widgetKeyIsTextOnly = 'noor_latest_is_text';

  /// Notification channels.
  static const String androidNotificationChannelId = 'noor_moments';
  static const String androidNotificationChannelName = 'Moments from Partner';
  static const String androidNotificationChannelDescription =
      'Instant alerts when your partner sends a message, photo, or drawing.';

  /// Content & media limits.
  static const int maxCaptionLength = 60;
  static const int maxTextMessageLength = 500;
  static const int maxDisplayNameLength = 24;
  static const int maxStatusTextLength = 32;
  static const int maxReplyPreviewLength = 60;
  static const int maxImageDimension = 1080;
  static const int targetMaxImageBytes = 300 * 1024;
  static const int drawingExportSize = 1080;

  /// Pairing limits & deep link URI.
  static const int inviteCodeLength = 6;
  static const Duration inviteCodeTtl = Duration(hours: 24);
  static const String inviteCodeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static const String pairDeepLinkScheme = 'noor';
  static const String pairDeepLinkHost = 'pair';
  static const String pairDeepLinkPrefix = 'noor://pair?code=';

  static String buildPairLink(String code) => '$pairDeepLinkPrefix$code';

  /// Upload retry policy.
  static const int maxUploadAutoRetries = 3;

  /// Background periodic fallback task identifier.
  static const String workManagerTaskName = 'noor_periodic_widget_refresh';
}
