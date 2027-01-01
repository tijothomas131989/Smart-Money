# Smart Money — Google Play Store Release Guide

This document defines everything needed to publish **Smart Money** to the Google Play Store cleanly and securely.

## 1. Release Identity & Hardening Checklist

- **Application ID:** `com.tijothomas.smart_money` (set in `android/app/build.gradle.kts`; update before first Play Store upload if you want a custom reverse-domain ID).
- **App Display Name:** `Smart Money`
- **Version:** Managed in `pubspec.yaml` (`version: 1.0.0+1` → `versionName: 1.0.0`, `versionCode: 1`). In GitHub Actions, `.github/workflows/ci_release.yml` automatically passes `--build-number=max(pubspecBuild, github.run_number)` so every CI build has a strictly increasing `versionCode` for in-place updates and Play Store uploads.
- **Permissions (Minimal):**
  - `android.permission.INTERNET` — HTTPS live exchange-rate fetching only.
  - `android.permission.USE_BIOMETRIC` — Optional device biometric app lock.
  - Zero SMS, contacts, location, camera, microphone, or broad storage permissions.
- **Security Hardening:**
  - `android:allowBackup="false"` and `android:fullBackupContent="false"` (prevents unencrypted financial DB backup to cloud).
  - `android:usesCleartextTraffic="false"` with `res/xml/network_security_config.xml` enforcing HTTPS only.
  - R8 minification & resource shrinking enabled in `release` build with `android/app/proguard-rules.pro`.
  - Release signing reads strictly from `android/key.properties` or CI environment variables — **never** committed to Git!
  - Release builds **never** embed fake keys or fallback passwords.

## 2. Generating Your Upload Keystore (One-Time Local Step)

Run locally (NOT inside a public repo):

```bash
keytool -genkey -v -keystore ~/smart-money-upload.jks \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -alias smartmoney
```

Keep `smart-money-upload.jks` and its passwords safely backed up outside Git.

## 3. GitHub Actions CI/CD Secrets (Signed Play Store AAB & Seamless In-Place Updates)

In GitHub → Repository **Settings → Secrets and variables → Actions**, add:

| Secret | Value |
|---|---|
| `KEYSTORE_BASE64` | `base64 -w 0 ~/smart-money-upload.jks` (macOS: `base64 -i ~/smart-money-upload.jks \| tr -d '\n'`) |
| `KEYSTORE_PASSWORD` | Your keystore password |
| `KEY_ALIAS` | `smartmoney` |
| `KEY_PASSWORD` | Your key password |

When those 4 secrets exist, `.github/workflows/ci_release.yml` automatically signs `app-release.aab` and every split-per-ABI APK with your persistent upload key and prints the SHA-256 certificate fingerprint and `versionCode` in the job summary.
- **First switch only:** Take a backup in **Settings → Backup & Restore**, uninstall the old debug-signed test APK once, and install the first `release-signed` APK.
- **Every update after that:** Install directly over the existing app with **no uninstall and no data loss** (both direct APK updates and Google Play updates).
- When those secrets are absent, every ephemeral CI runner generates a **different random debug key**, which forces Android to reject in-place updates (`INSTALL_FAILED_UPDATE_INCOMPATIBLE`) and requires uninstalling before installing.
- If only some (1–3 of 4) secrets are set, CI fails immediately to prevent accidentally shipping a debug-signed build.

## 4. Google Play Console Data Safety Form Guide

Smart Money is a **local-first personal finance app**:
- **Does the app collect or share user financial data with third parties?** **No.** All accounts, transactions, people, loans, investments, and shared expenses stay exclusively on the user's device.
- **Network calls:** Only outbound HTTPS GET requests to exchange-rate providers (`open.er-api.com`, fallback `api.frankfurter.dev`) sending **only** the 3-letter ISO currency code (e.g. `USD`) — zero personal or financial identifiers.
- **Data encryption:** Users can export AES-256-GCM encrypted backups protected by a passphrase they choose. App lock credentials use platform secure storage (Android Keystore).
- **Data deletion:** Users can delete individual records or wipe all local data inside **Settings → Data Management**, or uninstall the app.
- **Privacy Policy URL:** Host `docs/PRIVACY_POLICY.md` (e.g., via GitHub Pages) and paste the HTTPS URL into Play Console → Policy → App content.
- **Content Rating / Financial Features Declaration:** Personal budgeting/expense tracking tool (non-lending, non-banking, non-custodial, no real-money transfers or crypto trading).

## 5. Pre-Submission Release Gate

- [ ] `dart format --output=none --set-exit-if-changed .` passes
- [ ] `flutter analyze` passes with zero errors
- [ ] `flutter test` passes (unit, database, widget, architecture, integration)
- [ ] `flutter build appbundle --release` succeeds with Play upload keystore
- [ ] Install and test release build on physical Android devices (API 26–36)
- [ ] Inspect all 20 theme appearances (10 families × Light/Dark)
- [ ] Store listing screenshots (phone + 7-inch/10-inch tablet), 512×512 icon, and 1024×500 feature graphic uploaded
