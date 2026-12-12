# Known Platform Limits

1. **Android Lock Screen Widgets Vary by Device & OS Version**
   - Stock Android removed general lock screen app widgets after Android 5.0 and only re-introduced limited lock screen widget spaces on select Pixel tablets and Android 15+/16+ builds, while certain OEMs (Samsung One UI, Xiaomi HyperOS, Nothing OS) expose custom lock screen widget slots with differing rules.
   - Noor includes `keyguard` in `widgetCategory` so launchers/OEMs that support it can surface the widget, while **home screen widgets (Noor Square & Noor Bubble)** are guaranteed across Android 7+ devices.

2. **iOS Lock Screen Widget Image & Color Constraints**
   - Apple's WidgetKit `accessoryRectangular` and `accessoryInline` lock screen widgets are rendered tinted/monochrome by iOS over the lock screen wallpaper and cannot display full-bleed color photos.
   - Noor renders crisp italic captions, sender name, heart icon, and live relative `"time ago"` labels on the lock screen, while frameless `23pt` edge-to-edge photos appear on the **iOS Home Screen widgets** (`systemSmall` & `systemMedium`).

3. **iOS WidgetKit Reload Budget & Memory Ceiling**
   - Apple enforces a daily refresh budget for timeline reloads and a strict ~30 MB memory cap inside widget extensions.
   - Noor mitigates both by downsampling cached images to `<= 640px` via `ImageIO` in `WidgetDataStore.swift` and combining push-driven `NotificationService` reloads with a 15-minute `TimelineProvider` fallback.

4. **Aggressive Android OEM Battery Optimization**
   - Some manufacturers (Xiaomi/MIUI, OnePlus/OxygenOS, Vivo, Oppo) throttle background FCM delivery or `WorkManager` jobs when the app is force-stopped unless *Auto-start* / *Unrestricted battery* is granted for Noor.

5. **Firebase Blaze Plan for Cloud Functions**
   - Triggering instant FCM pushes directly on Firestore `onDocumentCreated` (`firebase/functions/src/index.ts`) requires the Firebase Blaze (pay-as-you-go) plan, though a 2-user couple app stays inside Google's free monthly invocation quota.

6. **APNs Testing Requires Physical iOS Devices**
   - Apple Push Notification service (APNs) background delivery and `UNNotificationServiceExtension` wakes cannot be tested end-to-end on the iOS Simulator and require a physical iPhone signed with an Apple Developer provisioning profile.
