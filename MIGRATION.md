# Migrating to a new Firebase project — Vettri Academy

Goal: move from the old project **`rrb-preparation-app`** to the brand-new, clean
project **`vettri-academy-v2`** (display name "Vettri Academy", project number
`713386596736`), copy all data + users across, switch the app to it, verify, then
delete the old project.

> The old project keeps working untouched until **Step 7**. Nothing is destroyed
> until you have verified the new one.

---

## 1. Create the new Firebase project

1. https://console.firebase.google.com → **Add project**.
2. Name it **Vettri Academy**. The suggested project ID is `vettri-academy`
   (if taken, Firebase appends a suffix — that's fine, just remember the real ID).
3. Enable Google Analytics if you want (optional).

## 2. Turn on the same services in the new project

In the new project, enable exactly what the app uses:

- **Authentication** → Sign-in method → enable **Email/Password** and **Google**.
  (For Google, set the support email.)
- **Firestore Database** → Create database → **production mode** → pick region
  `asia-south1` (Mumbai) to match an India audience.
- **Storage** → Get started (if the app uploads files / PDFs).

Then publish your security rules to the new project (they live in this repo):

```powershell
# from project root, one-time if you don't have the CLI:
npm install -g firebase-tools
firebase login
firebase use --add        # select vettri-academy-v2, give it alias "vettri"
firebase deploy --only firestore:rules,firestore:indexes --project vettri-academy-v2
```

(If you also have Storage rules, add `,storage` to the deploy.)

## 3. Register the Android app in the new project

1. New project → **Add app → Android**.
2. Package name: **`com.vettriforever.rrbapp`**  ← the Vettri Academy package.
3. App nickname: `Vettri Academy`.
4. **Add your SHA-1 AND SHA-256 fingerprints** (required or Google Sign-In fails):

   ```powershell
   # Debug key (for local testing):
   keytool -list -v -keystore $env:USERPROFILE\.android\debug.keystore -alias androiddebugkey -storepass android -keypass android

   # Upload/release key (once you create it — see DEPLOYMENT.md Step 2):
   keytool -list -v -keystore android/app/upload-keystore.jks -alias upload
   ```

   Add **both** SHA-1 and SHA-256 from each key.
   > After the first Play upload, also add the **Play App Signing** SHA-1
   > (Play Console → Setup → App signing) to this project.

5. **Download the new `google-services.json`** and replace
   `android/app/google-services.json` in this repo with it.

## 4. Get the two service-account keys for the migration script

| Key | From project | Save as |
|-----|--------------|---------|
| SOURCE | `rrb-preparation-app` | `scripts/serviceAccountKey.json` |
| TARGET | new `vettri-academy-v2` | `scripts/serviceAccountKey.target.json` |

Each: Project Settings → **Service accounts** → **Generate new private key**.
Both files are git-ignored — never commit them.

## 5. Run the migration

```powershell
cd scripts
npm install

# 1) Dry run — shows exactly what will be copied, writes nothing:
node migrate_project.js

# 2) Real run — copies Auth users + all Firestore data into the new project:
node migrate_project.js --commit
```

### Preserving email/password logins (optional)

Google sign-in is migrated automatically. To also carry over **email/password**
users so they don't have to reset, copy the SOURCE project's password hash params
(Console → Authentication → Users → ⋮ → **Password hash parameters**) and set them
before the commit run:

```powershell
$env:HASH_KEY="<base64 signer key>"
$env:HASH_SALT_SEPARATOR="<base64, usually Bw==>"
$env:HASH_ROUNDS="8"
$env:HASH_MEM_COST="14"
node migrate_project.js --commit
```

Without these, accounts still migrate but password users use "Forgot password" once.

## 6. Point the app at the new project and verify

The code changes (still TODO — I paused these for you):

- `android/app/build.gradle.kts`: `namespace` + `applicationId` → `com.vettriforever.rrbapp`
- Move `MainActivity.kt` to `.../kotlin/com/vettriforever/rrbapp/MainActivity.kt`
- App display name → **Vettri Academy** (AndroidManifest, iOS Info.plist, `lib/app.dart`, UI strings)
- `android/app/google-services.json` → the new one from Step 3

Then:

```powershell
flutter clean
flutter pub get
flutter run        # on a real device
```

Verify against the NEW project:
- [ ] Google Sign-In works
- [ ] Email/Password login works (admin@ / user@ if you kept them)
- [ ] Courses, quizzes, purchases all show up (data copied)
- [ ] Admin dashboard loads for the admin account (role copied)
- [ ] A test purchase / quiz attempt writes to the NEW Firestore

## 7. Delete the old project (only after full verification)

Once the new project is confirmed working in a release build:

1. Firebase Console → old project `rrb-preparation-app` → ⚙ Project Settings →
   scroll down → **Delete project**.
2. The old `com.rrb.rrb_course_app` app disappears with it.

> Do NOT delete before your Play Store listing is live on the new package and
> users are migrated — deletion is permanent (30-day recovery window only).

---

## Quick checklist

- [ ] New project created + Auth/Firestore/Storage enabled
- [ ] Security rules + indexes deployed to new project
- [ ] Android app `com.vettriforever.rrbapp` registered + SHA-1/SHA-256 added
- [ ] New `google-services.json` placed in `android/app/`
- [ ] Both service-account keys saved in `scripts/`
- [ ] Dry run looks correct
- [ ] `--commit` run succeeded (users + Firestore copied)
- [ ] App code switched to new package + "Vettri Academy" branding
- [ ] Verified on device against new project
- [ ] Old project deleted
