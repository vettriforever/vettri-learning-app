# Play Store Deployment Guide — Vettri Learning

App-specific values for this project:

| Item | Value |
|------|-------|
| App name (display) | **Vettri Learning** |
| Application ID | `com.vettriforever.rrbapp` |
| Firebase project | `vettri-academy-v2` |
| Current version | `1.0.1+2` (versionName `1.0.1`, versionCode `2`) |
| Build output | Android App Bundle (`.aab`) |

> ✅ Release signing is configured: `android/app/build.gradle.kts` uses the upload keystore
> whenever `android/key.properties` is present, and falls back to debug signing only for local
> builds. Step 2 covers the one-time keystore setup if you ever need to redo it.

---

## 0. Prerequisites (one-time)

1. **Google Play Developer account** — https://play.google.com/console
   - One-time **$25** registration fee.
   - Identity verification (can take 1–2 days for a personal account).
2. **JDK installed** (you already have it via Flutter/Android Studio). You need the `keytool` command.
3. **Store assets** ready (see Step 6):
   - App icon 512×512 PNG
   - Feature graphic 1024×500 PNG
   - At least 2 phone screenshots
   - Short description (≤80 chars), full description (≤4000 chars)
   - Privacy Policy URL (hosted on a public web page)

---

## 1. Set the version

Every upload to Play needs a **higher `versionCode`** than the last. Edit `pubspec.yaml`:

```yaml
version: 1.0.0+1
#        ^^^^^ ^
#        name  code   ->  1.0.0+1 means versionName 1.0.0, versionCode 1
```

- First release: `1.0.0+1` is fine.
- Next update: bump the number after `+`, e.g. `1.0.1+2`, then `1.1.0+3`, etc.

---

## 2. Create the upload keystore (ONE TIME — back this up forever)

Run this in **PowerShell** from the project root. It creates `android/app/upload-keystore.jks`:

```powershell
keytool -genkey -v -keystore android/app/upload-keystore.jks `
  -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

It will ask for a password (choose a strong one) and your name/organisation. Remember the password.

> 🔐 **CRITICAL:** If you lose this keystore or its password you can **never update the app again**
> under the same listing. Back it up to a password manager / secure cloud. **Never commit it to git.**

### 2a. Create `android/key.properties`

Create a file `android/key.properties` (NOT committed to git) with your passwords:

```properties
storePassword=YOUR_KEYSTORE_PASSWORD
keyPassword=YOUR_KEY_PASSWORD
keyAlias=upload
storeFile=upload-keystore.jks
```

### 2b. Wire signing into `android/app/build.gradle.kts`

Replace the `buildTypes { release { ... } }` block so release uses the real key. Add a properties
loader at the top of the file and a `signingConfigs` block. The final file should look like:

```kotlin
import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

// Load keystore credentials from android/key.properties
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.vettriforever.rrbapp"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = "27.0.12077973"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }
    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        applicationId = "com.vettriforever.rrbapp"
        minSdk = 23
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String?
            keyPassword = keystoreProperties["keyPassword"] as String?
            storeFile = keystoreProperties["storeFile"]?.let { file(it) }
            storePassword = keystoreProperties["storePassword"] as String?
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

flutter {
    source = "../.."
}
```

### 2c. Make sure secrets are git-ignored

Confirm `android/.gitignore` (or the root `.gitignore`) contains:

```
key.properties
**/*.jks
**/*.keystore
```

---

## 3. Google Sign-In + Firebase: register your signing SHA-1 (DO NOT SKIP)

This app uses **Google Sign-In**, which only works if the app's signing certificate fingerprint
(SHA-1) is registered in Firebase. With **Play App Signing** (default), Google re-signs your app,
so the certificate testers actually run is **not** your upload key — both must be registered.

**Currently registered on `vettri-academy-v2` (all three — nothing to do unless a key changes):**

| SHA-1 | Key |
|-------|-----|
| `08:69:8F:DF:2C:6B:EF:93:86:FF:FF:EC:EB:C7:C4:CC:28:D7:F9:E8` | Play App Signing |
| `A4:DE:48:35:FD:19:7E:D5:ED:A9:E0:F8:84:1B:2B:EF:DC:6C:AE:A4` | Upload key |
| `6D:87:F7:1E:2F:83:20:F6:FF:22:44:D3:A9:44:B6:D0:A8:B7:E8:D9` | Local debug key |

Where each comes from:

1. **Upload key SHA-1** — from your keystore:
   ```powershell
   keytool -list -v -keystore android/app/upload-keystore.jks -alias upload
   ```
   Copy the `SHA1:` line.

2. **App signing key SHA-1** — Play Console, available **after** your first upload. The old
   *Setup → App signing* menu item no longer exists; go straight to the key management page:
   `https://play.google.com/console/u/4/developers/7191942933912360034/app/4975732605320010276/keymanagement`
   Take the SHA-1 under **App signing key certificate** — *not* Upload key certificate.

3. **Debug key SHA-1** — only needed so Google Sign-In works in local `flutter run` builds:
   ```powershell
   keytool -list -v -keystore $env:USERPROFILE\.android\debug.keystore -alias androiddebugkey -storepass android
   ```

To add one: Firebase Console → project `vettri-academy-v2` → Project settings → Your apps →
Android app `com.vettriforever.rrbapp` → **Add fingerprint** → paste → Save. Then **download the
updated `google-services.json`** and replace `android/app/google-services.json`.

> If a fingerprint is missing, the app installs fine but **Google Sign-In fails silently**
> (`ApiException: 10`) on builds signed with that key. The check is server-side, so adding a
> fingerprint fixes already-installed builds within minutes — **no new release required.**

---

## 4. Build the release App Bundle

```powershell
flutter clean
flutter pub get
flutter build appbundle --release
```

Output: `build/app/outputs/bundle/release/app-release.aab`

(Optional sanity check — build an APK and install on a real device to test:
`flutter build apk --release` → `build/app/outputs/flutter-apk/app-release.apk`.)

---

## 5. Create the app in Play Console

1. https://play.google.com/console → **Create app**.
2. App name: **Vettri Learning** · Default language · App (not game) · Free/Paid.
3. Accept declarations.

Then complete the left-side **"Set up your app"** checklist:

- **App access** — if login is required, provide test credentials so Google can review.
- **Ads** — declare whether the app shows ads.
- **Content rating** — fill the questionnaire (education app → low rating).
- **Target audience** — choose age groups.
- **Data safety** — declare what data you collect. This app uses Firebase Auth, Firestore,
  Google Sign-In, and **Google Play Billing**, so declare: email, name, and user IDs. Payments
  are handled entirely by Google Play Billing — the app never sees or stores payment details,
  so no payment info is collected by you.
- **Privacy Policy** — paste the public URL of your policy (the in-app Privacy Policy text must
  also be hosted on a reachable web page).

---

## 6. Store listing

Provide under **Main store listing**:

| Asset | Spec |
|-------|------|
| App icon | 512×512 PNG (32-bit, ≤1 MB) |
| Feature graphic | 1024×500 PNG/JPG |
| Phone screenshots | 2–8 images, min 320px side |
| Short description | ≤ 80 characters |
| Full description | ≤ 4000 characters |

---

## 7. Upload and release (use a testing track first)

Recommended path: **Internal testing → Production**.

1. **Test and release → Testing → Internal testing → Create new release**.
2. Play will prompt to enable **Play App Signing** → accept (recommended).
3. Upload `app-release.aab`.
4. Add release notes → **Review release** → **Start rollout to Internal testing**.
5. Add your own email as a tester, install via the opt-in link, verify everything (especially
   **Google Sign-In** and **payments**) on a real device.
6. After step 3 of this guide (registering the Play **App signing SHA-1** in Firebase), once
   sign-in works, promote the same build: **Production → Create new release → add from library →
   Review → Start rollout to Production.**

First production review typically takes a few hours to a few days.

---

## 8. Releasing updates later

1. Bump version in `pubspec.yaml` (e.g. `1.0.1+2`).
2. `flutter build appbundle --release`
3. Play Console → Production → Create new release → upload the new `.aab` → roll out.

The keystore from Step 2 is reused for every future update — never recreate it.

---

## Quick checklist

- [ ] Play Developer account created ($25 paid, identity verified)
- [ ] `pubspec.yaml` version set
- [ ] Upload keystore created **and backed up**
- [ ] `key.properties` created, `build.gradle.kts` signing wired up
- [ ] Secrets git-ignored
- [ ] `flutter build appbundle --release` succeeds
- [ ] App created in Play Console + all "Set up" sections green
- [ ] Store listing + graphics uploaded
- [ ] Privacy Policy hosted and URL added
- [ ] Internal testing release verified on device
- [ ] Upload **and** Play app-signing SHA-1 added to Firebase, `google-services.json` refreshed
- [ ] Google Sign-In + payments tested on the Play build
- [ ] Promoted to Production
