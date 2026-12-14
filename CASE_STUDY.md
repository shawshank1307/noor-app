# Noor: Engineering a Quiet Two-Person Home Screen Widget & 60fps Sketch Companion

**Stack:** Flutter · Jetpack Glance (Android) · WidgetKit (iOS) · Firebase (Anonymous Auth, Firestore, Storage, Cloud Functions, FCM)

Noor is a two-person companion built around a single shared phone Home Screen widget. When one partner takes a photo or draws on dot-grid paper, the other partner's Home Screen updates live—without chat threads, typing indicators, or read receipts.

---

## 1. The Problem With Chat Apps for Two

Mainstream messaging apps treat every relationship like an inbox. Read receipts create pressure to reply on schedule, typing indicators turn pauses into small uncertainties, and persistent chat logs bury small daily gestures beneath logistics and links.

Noor removes the texting composer and inbox entirely. Two partners share one live visual frame on their Home Screen, updated only when someone captures a photo, sends a quick hand-drawn note, or updates their mood.

---

## 2. Zero-Friction Pairing Over Traditional Auth

Requiring Google Sign-In or Phone OTP creates unnecessary friction before two people have even shared a single moment. Noor replaces account creation with a single-step keepsake name entry backed by Firebase Anonymous Auth (`signInAnonymously()`).

| Step | What Happens | Implementation Detail |
| :--- | :--- | :--- |
| **1. Keepsake Name** | Enter a display name or choose `"Just looking? Peek inside"` to explore the studio before pairing. | `signInAnonymously()` creates a persistent UID without passwords, emails, or SMS verification. |
| **2. Create Pass** | Generate a scannable `noor://pair?code=...` QR pass and a 6-character uppercase key from an unambiguous alphabet. | QR rendered via `qr_flutter`; pass card displays a live `Expires in HH:MM` countdown (`Expires in 23:59` on creation). |
| **3. Join Partner** | Scan the QR code or type the 6-character key across 6 dedicated slots. | `mobile_scanner` parses the deep link; atomic invite redemption binds both UIDs and rejects a third user. |
| **4. Device Backup** | Save a one-time `NOOR-XXXX-XXXX` recovery key to restore pairing if a phone is lost or reset. | Keeps anonymous sessions recoverable without turning onboarding into a signup form. |

New previews also avoid sample AI photography. Instead of stock faces, first-run previews start with a clean vector hand-drawn doodle (`sketch:preview_heart`) rendered via Flutter's `CustomPainter`.

| Welcome & Peek Mode | QR Pass & Countdown | Join Partner (6-Slot Key) |
| :---: | :---: | :---: |
| ![Welcome screen with 1-step name entry and peek option](docs/screenshots/01_welcome_name.png) | ![My QR Pass showing NOOR PASS, Expires in 23:59, and Share pass](docs/screenshots/02_qr_pass.png) | ![Join Partner screen with QR scanner trigger and 6 uppercase key slots](docs/screenshots/03_join_partner.png) |

---

## 3. UI V2: Sanzo Wada Color Restraint & Editorial Typography

Rather than neon gradients or default material surfaces, Noor's UI V2 draws from Sanzo Wada's color combinations, pairing **Playfair Display** italic editorial serif headings with **Inter** for UI controls and metadata.

All four themes are defined in `lib/core/theme/theme_tokens.dart` and tuned to meet WCAG AA contrast (`>= 4.5:1`):

- **Cranberry & Cream** *(default)* — warm paper ground with deep cranberry ink
- **Evergreen & Gold** — muted forest greens paired with brass accents
- **Rose & Mist** — soft dusty rose over cool slate neutrals
- **Candlelight Night** *(dark mode)* — low-glare charcoal and warm amber ink for late-night viewing

An optional ambient snow overlay adds subtle falling motes across the canvas and respects the system Reduce Motion setting so motion-sensitive users never see unsolicited movement.

| Cranberry & Cream (Default) | Candlelight Night (Dark Mode) | Evergreen & Gold |
| :---: | :---: | :---: |
| ![Home widget feed in Cranberry and Cream theme with THIS WEEK strip](docs/screenshots/04_home_timeline.png) | ![Home widget feed in Candlelight Night dark theme](docs/screenshots/07_home_candlelight.png) | ![Home widget feed in Evergreen and Gold theme](docs/screenshots/08_home_evergreen.png) |

---

## 4. 60fps Drawing Studio & Photo Pipeline

Quick sketches carry personality that typed text flattens out. Noor's drawing studio (`lib/features/drawing/presentation/drawing_canvas_screen.dart`) runs at 60fps with tactile paper feedback and predictable export bounds:

- **Ink & Geometry:** Freehand Bezier ink strokes with 3 brush weights, Heart and Sparkle stamps, an eraser, and full undo/redo/clear history.
- **Paper Surface:** Toggleable dot-grid paper background laid out beneath a two-row studio toolbar.
- **Export Constraints:** Drawings export as `1080x1080` PNGs straight to the partner's widget; camera and library photos resize to a maximum of `1080px` and compress under `300KB` before upload so widget refreshes stay fast over cellular networks.

![Draw Studio with dot-grid paper, Heart and Sparkle stamps, and two-row toolbar](docs/screenshots/05_drawing_studio.png)

---

## 5. Two-Person Rituals & Quiet Privacy Controls

The Home feed and Settings screen organize small daily habits without turning them into notifications to clear:

- **`THIS WEEK` 5-Slot Strip:** A compact visual arc of the pair's recent moments without an infinite scroll archive.
- **Single-Tap Widget Reactions:** Three restrained reactions (`♥`, `🤗`, `😘`) sent directly from the frame.
- **Six Gentle Mood Statuses:** `Calm`, `Missing you`, `Sleepy`, `Warm`, `Busy, with you`, and `Thinking of you`.
- **`Days until we meet` Countdown:** An optional shared date counter for long-distance stretches.
- **`Quiet alerts (no preview text)`:** Refreshes the partner's widget silently or without lock-screen spoilers when discretion matters.

![Your Space and Settings showing Widget Preview, 4 theme swatches, and Quiet alerts toggle](docs/screenshots/06_settings.png)

---

## 6. Native Widget & Cloud Architecture

Keeping two phones' Home Screens in sync requires coordinating Flutter's UI layer with OS-managed widget extensions that run outside the main app process.

```mermaid
flowchart LR
  App["Flutter App (60fps Canvas & Camera)"] -->|"1080px PNG / <300KB JPEG"| Storage["Firebase Storage"]
  App -->|"Moments, Moods & Reactions"| Firestore["Cloud Firestore (memberUids.size() == 2)"]
  Firestore -->|"Triggers"| Functions["Cloud Functions (index.ts)"]
  Functions -->|"FCM Data Push"| Android["Android: FCM + WorkManager -> Jetpack Glance"]
  Functions -->|"APNs Mutable Content"| iOS["iOS: NotificationService.swift (<= 640px) -> App Group -> WidgetKit"]
```

### Android (`Jetpack Glance`)
- **Widget Families:** `Noor Square` and `Noor Bubble` home screen widgets built with Jetpack Glance.
- **Sync Pipeline:** Incoming FCM data pushes trigger background work via `WorkManager`, fetching and caching the latest moment locally before refreshing the Glance state.

### iOS (`WidgetKit` + `UNNotificationServiceExtension`)
- **Widget Families:** Supports `systemSmall`, `systemMedium`, `accessoryRectangular`, and `accessoryInline`.
- **Memory-Safe Image Caching:** WidgetKit extensions operate under a strict ~30 MB memory ceiling. When a push arrives, `NotificationService.swift` (`UNNotificationServiceExtension`) intercepts the payload, downloads the media, downsamples it to `<= 640px`, writes it into the shared App Group (`group.com.noor.app`), and reloads WidgetKit timelines.
- **Honest OS Boundaries:** Background refresh quotas, Low Power Mode throttling, and OS-level widget reload budgets are documented explicitly in [PLATFORM_LIMITS.md](PLATFORM_LIMITS.md).

### Firebase Security & Backend
- **Firestore Lock (`firebase/firestore.rules`):** Enforces a hard two-person boundary (`memberUids.size() == 2`), validates invite expiry timestamps during atomic pairing, and restricts reaction writes to the three allowed reaction keys.
- **Storage Rules (`firebase/storage.rules`):** Scopes media reads and writes strictly to paired members.
- **Cloud Functions (`firebase/functions/src/index.ts`):** Handles push dispatch for new moments, reaction updates, and `onPairNudge` pings across Android FCM and iOS APNs.

---

## 7. Architectural Tradeoffs

| Decision | Alternative Rejected | Why Noor Chose This Path |
| :--- | :--- | :--- |
| Anonymous Auth + `NOOR-XXXX-XXXX` recovery key | Google Sign-In / Phone OTP | Pairing takes seconds via QR or 6-letter code with zero account clutter, while keeping recovery possible. |
| Hard `memberUids.size() == 2` in `firestore.rules` | Open group rooms | Guarantees at the database rule layer that a shared space can never become a multi-person feed. |
| `<= 640px` iOS downsampling in `NotificationService.swift` | Loading full `1080px` assets inside WidgetKit | Prevents silent `EXC_RESOURCE` memory kills under WidgetKit's ~30 MB extension limit. |
| Single live Home Screen frame + `THIS WEEK` strip | Full chat composer + searchable history | Keeps daily interaction light and visual rather than turning closeness into unread message debt. |

For OS background execution caveats and widget reload constraints across iOS and Android, see [PLATFORM_LIMITS.md](PLATFORM_LIMITS.md).
