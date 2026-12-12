# Noor — Setup & Real-Device Launch Guide

Follow these steps in order to connect your Firebase backend, configure iOS App Groups and APNs push notifications, and run **Noor** on your two physical phones.

> **Interactive Preview Mode**: You can build and install the APK immediately before linking Firebase—tap **Explore Interactive Preview** on the sign-in screen to try the soft-bubble chat, 60fps drawing canvas, and Sanzo Wada light themes locally.

---

## 1. Prerequisites

- Flutter `3.50.x` (stable)
- Xcode (with iOS SDK) + an Apple Developer account (required for Push Notifications, App Groups, WidgetKit, and Notification Service Extension on physical iPhones)
- Android Studio / Android SDK + JDK 17 (`JAVA_HOME`)
- Node.js `20+` and Firebase CLI (`npm install -g firebase-tools`)

---

## 2. Create & Configure Your Firebase Project

1. Open [Firebase Console](https://console.firebase.google.com/) and create a new project (e.g., `noor-couple`).
2. **Authentication**:
   - Go to **Build → Authentication → Sign-in method**.
   - Enable **Google**.
   - Enable **Phone** (for testing without SMS charges, add your two test phone numbers + OTP codes under *Phone numbers for testing*).
3. **Cloud Firestore**:
   - Go to **Build → Firestore Database → Create database** (Production mode).
4. **Cloud Storage**:
   - Go to **Build → Storage → Get started** (Production mode).

---

## 3. Add Android Firebase Configuration

1. In Firebase Console → **Project Settings → Your apps → Add app → Android**:
   - Package name: `com.noor.app`
   - Add your debug and release **SHA-1** and **SHA-256** fingerprints (required for Google Sign-In & Phone Auth):
     ```bash
     cd android && ./gradlew signingReport
     ```
2. Download `google-services.json` and place it at:
   ```text
   android/app/google-services.json
   ```
   *(The `android/app/build.gradle.kts` file automatically applies the `com.google.gms.google-services` plugin once `google-services.json` is present.)*

---

## 4. Add iOS Firebase Configuration

1. In Firebase Console → **Project Settings → Your apps → Add app → Apple (iOS)**:
   - Bundle ID: `com.noor.app`
2. Download `GoogleService-Info.plist` and place it at:
   ```text
   ios/Runner/GoogleService-Info.plist
   ```
3. Open `ios/Runner.xcworkspace` in Xcode, drag `GoogleService-Info.plist` into the `Runner` group if not already listed in *Copy Bundle Resources*, and confirm it belongs **only** to the `Runner` target.
4. For **Google Sign-In** on iOS:
   - Open `ios/Runner/GoogleService-Info.plist`, copy the `REVERSED_CLIENT_ID` string.
   - In Xcode → `Runner` target → **Info → URL Types**, add a URL Type with `URL Schemes` set to that `REVERSED_CLIENT_ID`.

---

## 5. Configure iOS App Groups, Widget Extension & APNs

The Xcode project already includes three targets wired to App Group `group.com.noor.app`:
- `Runner` (`com.noor.app`)
- `NoorWidget` (`com.noor.app.NoorWidget`) — Home Screen & Lock Screen WidgetKit extension
- `NotificationService` (`com.noor.app.NotificationService`) — caches partner images & text on push even when terminated

Complete signing & APNs setup:

1. In [Apple Developer Portal](https://developer.apple.com/account/):
   - Register **App Group**: `group.com.noor.app`.
   - Register App IDs for `com.noor.app`, `com.noor.app.NoorWidget`, and `com.noor.app.NotificationService`, enabling the **App Groups** capability (`group.com.noor.app`) on all three, and **Push Notifications** on `com.noor.app`.
   - Create an **APNs Auth Key (.p8)** under **Keys** and note your **Key ID** and **Team ID**.
2. Upload the `.p8` key in **Firebase Console → Project Settings → Cloud Messaging → Apple app configuration → APNs Authentication Key**.
3. Open `ios/Runner.xcworkspace` in Xcode:
   - Select your **Signing Team** under **Signing & Capabilities** for all three targets: `Runner`, `NoorWidget`, and `NotificationService`.
   - Confirm **App Groups** (`group.com.noor.app`) is checked on all three targets.
   - Confirm **Push Notifications** and **Background Modes** (`Background fetch`, `Remote notifications`) are enabled on `Runner`.

---

## 6. Deploy Security Rules & Push Cloud Functions

Security rules and Cloud Functions live in `firebase/`:

1. Log in and link your project:
   ```bash
   firebase login
   firebase init   # or firebase use <your-project-id>
   ```
   When configuring `firebase.json`, point:
   - `firestore.rules` → `firebase/firestore.rules`
   - `firestore.indexes` → `firebase/firestore.indexes.json`
   - `storage.rules` → `firebase/storage.rules`
   - `functions.source` → `firebase/functions`
2. Deploy rules and indexes:
   ```bash
   firebase deploy --only firestore:rules,firestore:indexes,storage
   ```
3. Install, build, and deploy the push notification Cloud Functions *(requires Firebase Blaze plan; usage for 2 people stays well inside the free tier)*:
   ```bash
   cd firebase/functions
   npm install
   npm run build
   cd ../..
   firebase deploy --only functions
   ```

---

## 7. Run on Real Devices & Verify End-to-End Flow

1. **Install dependencies**:
   ```bash
   flutter pub get
   ```
2. **Build Release APK (Android)**:
   ```bash
   flutter build apk --release
   ```
   Install `build/app/outputs/flutter-apk/app-release.apk` on Android, or run via `flutter run`.
3. **Add Widgets**:
   - **Android**: Long-press Home Screen → Widgets → **Noor Square** or **Noor Bubble**.
   - **iOS**: Long-press Home Screen → `+` → **Noor** (Small or Medium). For Lock Screen, customize Lock Screen → Add Widgets → **Noor** (Rectangular or Inline).
