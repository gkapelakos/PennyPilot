# PennyPilot

A local-first personal finance app built with Flutter. Runs on-device AI to scan receipts, detect subscriptions, and track spending — all without sending your data to the cloud.

## What it does

- **Receipt scanning** — Uses Google ML Kit and MediaPipe to extract merchants, dates, and line items from receipts on-device
- **Subscription tracking** — Identifies recurring charges and alerts you to price changes
- **Local-first storage** — Android uses SQLCipher for both transaction stores with a device-bound key
- **Biometric lock** — Secured with fingerprint/face authentication
- **Manual sync** — Pair two devices over local Wi-Fi or merge an encrypted ledger file. Only new transactions transfer.

## Tech stack

- Flutter 3.38+
- Riverpod for state management
- Drift and Isar collection codecs with SQLCipher on Android
- Google ML Kit / MediaPipe for OCR
- TFLite for on-device ML

## Getting started

```bash
# Clone
git clone https://github.com/Its-Juice/PennyPilot.git

# Install dependencies
flutter pub get

# Generate code
dart run build_runner build --delete-conflicting-outputs
bash tool/generate_isar.sh

# Generate localization strings
flutter gen-l10n

# Run
flutter run
```

**Requirements:** Flutter SDK 3.38+ (stable channel), Android Studio or Xcode

## Contributing

1. Fork the repo
2. Create a feature branch
3. Make sure `flutter analyze` passes
4. Open a PR

See [CONTRIBUTING.md](CONTRIBUTING.md) for details.

## License

MIT — see [LICENSE](LICENSE)

## Android updates and data preservation

Android updates are installed over the existing PennyPilot package. Keep the
application ID (`com.example.pennypilot`) and the same release-signing key for
every release, and always increase the Android version code. The app stores its
Isar database inside its private application data directory; a normal in-place
APK update does not clear that directory.

### One-time GitHub release signing setup

Create an Android upload keystore and store these repository Actions secrets:

- `ANDROID_KEYSTORE_BASE64`: base64-encoded keystore file
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`
- `GOOGLE_SERVICES_JSON`

Never commit the keystore or passwords. Back up the keystore securely; losing
it prevents publishing compatible updates. Create a Git tag matching the
version in `pubspec.yaml` (without the build suffix), for example
`v2.0.0-alpha.2.6`. The Android Release workflow builds a signed APK, verifies
the welcome screen on three cold launches on Android 16, and attaches the same
APK to a GitHub Release. Users can open that release from Settings and
install the APK over the existing app.

**Important migration note:** previous CI APKs were signed with the runner's
temporary debug key because no persistent release keystore was configured.
Android will reject an APK signed with a different key as an update. Devices
currently running one of those APKs may require a one-time uninstall/reinstall
to move to the persistent release key. After that migration, future updates
will install in place and preserve app data.
