# Noor

A private, quiet Home Screen widget & 60fps drawing companion for two people — snap a photo or draw something by hand and it updates live on your partner's phone and Home Screen widget.

> Read the full product & architecture breakdown in **[CASE_STUDY.md](CASE_STUDY.md)**.

## Screens

| Welcome & Peek Mode | QR Pass & Countdown | Home Widget Feed | Draw Studio |
| :---: | :---: | :---: | :---: |
| ![Welcome screen](docs/screenshots/01_welcome_name.png) | ![QR Pass](docs/screenshots/02_qr_pass.png) | ![Home Feed](docs/screenshots/04_home_timeline.png) | ![Draw Studio](docs/screenshots/05_drawing_studio.png) |

## Highlights

- **Zero Login Friction**: Just your keepsake name (backed by Firebase Anonymous Auth when connected) — no Google sign-in, no email, no phone OTP.
- **QR Pass & 6-Letter Key Pairing**: One partner shows their crisp scannable `noor://pair?code=...` QR Pass (or 6-character key), and the other scans it with the built-in camera viewfinder or types the code. Enforces a strict 2-person room lock in Firestore rules.
- **Live Widget Photos & 60fps Drawing Studio**: Update your partner's Android Jetpack Glance or iOS WidgetKit home-screen widget directly with any photo from Camera/Gallery or any freehand/stamp sketch on dot-grid paper — zero chat clutter.
- **Sanzo Wada UI V2 Palettes**: 4 WCAG-verified themes (`Cranberry & Cream`, `Evergreen & Gold`, `Rose & Mist`, and `Candlelight Night` dark theme) synced directly to your widgets.
- **Couple Essentials**: Live `Expires in HH:MM` QR countdown, 3 gentle widget reactions (`♥`, `🤗`, `😘`), 6 mood presets, optional `Days until we meet` countdown, `THIS WEEK` memory strip, Quiet alerts, and one-time `NOOR-XXXX-XXXX` Recovery key backup.
- **Works Offline in Local Preview**: Explore onboarding, QR pass pairing, drawing studio, and live widget preview before linking Firebase.

## Documentation

- [CASE_STUDY.md](CASE_STUDY.md) — Product problem framing, UX decisions, native widget & Firebase architecture, and tradeoffs
- [SETUP.md](SETUP.md) — Step-by-step guide to connect Firebase, configure iOS App Groups & APNs, and run on devices
- [PLATFORM_LIMITS.md](PLATFORM_LIMITS.md) — Real-world Android & iOS widget OS boundaries and mitigations
