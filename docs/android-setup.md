# Android OAuth Setup Guide

To resolve `PlatformException(10)` and ensure Google Sign-In works correctly on Android, follow these steps to register your SHA-1 fingerprint.

## 1. Locate your SHA-1 Fingerprint

You need the SHA-1 fingerprint of your signing certificate. For development, you use the debug certificate.

### On Linux/macOS:
Run the following command in your terminal:
```bash
keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android
```

### On Windows:
Run the following command in PowerShell:
```powershell
keytool -list -v -keystore "$env:USERPROFILE\.android\debug.keystore" -alias androiddebugkey -storepass android -keypass android
```

Look for the line that starts with `SHA1:`. It will look something like this:
`SHA1: AA:BB:CC:DD:EE:FF:11:22:33:44:55:66:77:88:99:00:AA:BB:CC:DD`

## 2. Register in Google Cloud Console

1.  Go to the [Google Cloud Console](https://console.cloud.google.com/).
2.  Select your project.
3.  Navigate to **APIs & Services > Credentials**.
4.  Find your **OAuth 2.0 Client IDs**. You should have one for Android.
    - If you don't have one, click **Create Credentials > OAuth client ID**, select **Android**.
5.  Edit the Android Client ID.
6.  Ensure the **Package name** is exactly `com.example.pennypilot` (or whatever is in your `AndroidManifest.xml`).
7.  Add your **SHA-1 certificate fingerprint** in the corresponding field.
8.  Save the changes.

## 3. Register in Firebase Console (Highly Recommended)

If you are using Firebase (recommended for Android Google Sign-In even if you don't use other Firebase features):

1.  Go to the [Firebase Console](https://console.firebase.google.com/).
2.  Select your project.
3.  Click the gear icon (Project settings) and go to **General**.
4.  Scroll down to **Your apps** and select the Android app.
5.  Click **Add fingerprint** and paste your SHA-1.
6.  Download the updated `google-services.json`.
7.  Place it in `android/app/google-services.json`.

## 4. Enable Gmail

Enable the Gmail API in the same project. Configure OAuth consent for email and `https://www.googleapis.com/auth/gmail.readonly`. Add test users during testing. Public distribution requires Google's applicable review for restricted scopes. The Android package is `com.example.pennypilot`. Register each signing key used for sign-in. The SHA-1 of the published 2.7 APK certificate is `29:FF:08:E2:3B:2F:15:D9:0E:8E:86:C7:A4:10:9E:35:E9:0C:2B:0D`. Check the certificate of the actual build with `apksigner verify --print-certs`.

Update the GitHub Actions secret `GOOGLE_SERVICES_JSON` with the complete configuration. Debug-signed CI builds may use an unregistered certificate. A Google sign-in error 10 usually means the certificate or package is missing from the project. Test on a separate device or emulator and preserve existing installations and data.

### Check Gmail access

Open **Home → More options → Connect Email → Connect Gmail**. Google sign-in needs Google Play services and an account allowed by the consent screen. PennyPilot checks both the Gmail profile and message list before saving the connection. To retry, use **Reconnect with Google**. The build check compares the published SHA-1 against the downloaded configuration. Only Google Cloud and a live consent test can confirm the current server settings.

Personal Gmail users with 2-Step Verification may have access to [Google App Passwords](https://myaccount.google.com/apppasswords). Choose **Use a Google app password** and enter a new, dedicated 16-letter app password in PennyPilot. Never enter your normal Google password in the app. This option uses TLS with `imap.gmail.com` on port 993. PennyPilot stores the app password in device secure storage, examines the inbox read-only and fetches without marking messages read. An app password can grant broader access. Revoke it at Google after disconnecting.

## 5. Enable Outlook

1. In Microsoft Entra, register an app for organizational and personal Microsoft accounts.
2. Under Authentication, add a **Mobile and desktop applications** platform with the custom redirect URI `com.example.pennypilot:/oauthredirect`. Register a public client using the authorization code flow with PKCE. Keep client secrets out of the app.
3. Grant delegated Microsoft Graph permissions `User.Read` and `Mail.Read`. The app requests `offline_access` to refresh access. Some organizations require administrator consent.
4. Save the public application (client) ID as the repository Actions **variable** `OUTLOOK_CLIENT_ID`. Both Android workflows pass it to Flutter. For local builds run `flutter run --dart-define="OUTLOOK_CLIENT_ID=$OUTLOOK_CLIENT_ID"`. When the variable is empty, Connect Outlook prompts for the public client ID at runtime. Never supply a client secret.

## 6. Connect iCloud Mail

Enable two-factor authentication on your Apple Account. Generate an app-specific password at [Apple Account](https://account.apple.com/) under Sign-In and Security. Enter it only in the app with your iCloud Mail address. PennyPilot uses TLS on port 993 at `imap.mail.me.com`, opens INBOX read-only and fetches messages without marking them read. Apple app passwords can grant broader access. Revoke the password at Apple when finished.

## Verification

Use a test inbox for each provider. Connect one account per provider in Settings, cancel and retry, then preview and import a receipt. Restart the app, check the last scan time and repeat the import. The second scan should add zero entries. Disable a sender, check local-only mode and disconnect. Disconnect removes the saved connection on this device and keeps imported entries. Revoke remote grants with the provider if needed.

Scanning is manual. A scan examines up to 100 recent matching messages per provider. Gmail and iCloud limit message size to about 3 MB. Text and HTML receipts are supported. When no decimal price is found in the body, Android can run Latin OCR on up to three pages of the first supported PDF (3 MB maximum). Password-protected PDFs are skipped. Preview shows up to five new entries. Device tests with real provider consent are separate from CI, which uses synthetic mail fixtures.

## Checking the Android receipt scanner

Open **Scan Receipt → Try a sample receipt**. The sample should show Harbor Market, March 17, 2026 and $18.75. The sample cannot be imported. Choose **Greek + English** and tap **Read again** to check the second engine. Android bundles ML Kit for Latin, Chinese, Japanese, Korean and Devanagari, and Tesseract for Greek and English. The model files, source and checksums for Tesseract are in `android/app/src/main/assets/tessdata`. Automatic mode starts with a model based on the locale and can retry with a second model when the result is uncertain.

On a device, test the camera and gallery with a rotated receipt, a refund, and a receipt with tax and change. Check the printed amount, currency, date and category before saving. Handwriting, clipped edges, unfamiliar scripts or weak contrast can require manual entry.

## Home screen and renewal alerts

In the launcher widget picker, add Today (2 × 1), Daily allowance (2 × 2)
or Month in review (4 × 2). The launcher may adjust these sizes. Android 12
and later supply wallpaper colours. Tap a card to refresh it through the app.
Cards show the selected currency only. A stale snapshot prompts you to open
PennyPilot. Biometric lock and masking suppress financial details.

Enable **Settings → Renewal reminders** to request notifications. The app
groups active and trial subscriptions by next renewal date. An inexact alarm
targets 09:00 local time the day before. Android can delay it. Only known
future dates are scheduled. Notification text omits merchant names and prices.

## Sync between devices

Choose **Settings → Backups → Host on Wi-Fi** on one phone and **Join** on
the other. Keep both apps open. Enter the entire one-time pairing string from
the host. Only use this with your own trusted device. The host listens for a
single connection on a private IPv4 interface for up to two minutes. Both
peers authenticate using fresh challenges before sending AES-GCM protected
data. Local-only mode disables this option. An encrypted file is also
available for offline transfer. Use a unique passphrase and keep it safe.

Both transports merge new purchases and income. Matching considers email
identifiers or the combination of creation time, date, merchant, amount,
currency and direction. Edits can appear as separate purchases. No deletions
are propagated. Transfers exclude account credentials, subscription schedules,
receipt images, line items, split allocations, budgets and app settings.
A transfer is not a full disaster recovery backup. An interrupted sync can
finish on only one device. Pair again to reconcile the two ledgers.

## Storage upgrade checks

The Android build uses SQLCipher 4 for Drift and for objects previously
stored in Isar. Generated Isar schema codecs map objects to named fields.
The adapter supports the operations used by this app. Test any new query or
field type against the encrypted store. The device key uses a dedicated
secure storage namespace. Android backup is disabled. Uninstalling or
clearing app data can permanently remove the key. CSV remains plaintext.

Run the migration tests with a SQLCipher 4 shared library and the Isar
native library for your host available to Flutter.

```sh
SQLCIPHER_LIBRARY=/path/to/libsqlcipher.so flutter test test/services/vault_test.dart
```

Before release, use a test device with a signed alpha 2.8 installation.
Populate both stores, including scanned receipts, subscriptions and categories.
Install a build signed with the same certificate over it. Verify row counts,
totals, widget masking, reminders after reboot, a second cold start and a
mail disconnect. Test data wipe only on disposable fixtures. The upgrade
replaces plaintext files after verification. A downgrade cannot open the
converted data. Test Wi-Fi sync with two devices and check that a second
sync adds no duplicates.
