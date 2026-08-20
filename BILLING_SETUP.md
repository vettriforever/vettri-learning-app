# Billing Setup — Vettri Learning (Google Play Billing)

How to make in-app course purchases work on the Play Store. Do these **in order**.
You can only start once your Play Console account is **identity-verified**.

| Item | Value |
|------|-------|
| App name | **Vettri Learning** |
| Package / Application ID | `com.vettriforever.rrbapp` |
| Firebase project | `vettri-academy-v2` |
| Owner Google account | `vettriforever@gmail.com` |
| Upload keystore | `android/app/upload-keystore.jks` (already created) |
| Upload key SHA-1 | `A4:DE:48:35:FD:19:7E:D5:ED:A9:E0:F8:84:1B:2B:EF:DC:6C:AE:A4` |

---

## Step 0 — Prerequisite
✅ Play Console account created and **identity verification approved** (Google emails you).
Until approved, you can set things up but **cannot publish / test purchases**.

---

## Step 1 — Create the app in Play Console
1. https://play.google.com/console → **Create app**.
2. App name: **Vettri Learning** · Default language · type **App** · Free.
3. Accept the declarations → **Create app**.

---

## Step 2 — Register SHA-1 in Firebase (makes Google Sign-In work)
✅ **Already done** — all three fingerprints are registered on `vettri-academy-v2` and
`android/app/google-services.json` is current. See *DEPLOYMENT.md § 3* for the full table.

Only revisit this if a signing key changes:

1. https://console.firebase.google.com → project **vettri-academy-v2**.
2. ⚙ Project settings → **Your apps** → Android app `com.vettriforever.rrbapp`.
3. **Add fingerprint** → paste the SHA-1 → Save.
4. Download the new **`google-services.json`** → replace `android/app/google-services.json`.

> The **Play App Signing** key (`08:69:8F:DF:…`) is the one that matters for testers — Google
> re-signs your upload, so the upload key alone is not enough. Miss it and Google Sign-In fails
> on every Play-installed build while email/password keeps working.

---

## Step 3 — Build the signed App Bundle (.aab)
In the project root (PowerShell):
```powershell
flutter clean
flutter pub get
flutter build appbundle --release
```
Output: `build/app/outputs/bundle/release/app-release.aab`

(The keystore in `android/key.properties` signs it automatically.)

---

## Step 4 — Upload to Internal testing
1. Play Console → your app → **Test and release → Testing → Internal testing**.
2. **Create new release** → if prompted, **enable Play App Signing** (accept).
3. Upload `app-release.aab`.
4. Add release notes (e.g. "First test build") → **Save → Review → Start rollout to Internal testing**.
5. Under **Testers**, add your email (`vettriforever@gmail.com`) and copy the **opt-in link**.

> Products (Step 5) only become "available" after a build is uploaded to a track.

---

## Step 5 — Create the 6 in-app products  ⬅️ the important part
Play Console → your app → **Monetize → Products → In-app products → Create product.**

Create **6 products**. For EACH one:
- **Product ID** = exactly as below (cannot be changed later)
- **Name** = anything (e.g. "Course ₹499")
- Set a **price** = the matching amount
- **Activate** the product

| Product ID | Price | Type |
|------------|-------|------|
| `course_tier_499`  | ₹499  | Consumable |
| `course_tier_799`  | ₹799  | Consumable |
| `course_tier_999`  | ₹999  | Consumable |
| `course_tier_1499` | ₹1499 | Consumable |
| `course_tier_1999` | ₹1999 | Consumable |
| `course_tier_2499` | ₹2499 | Consumable |

> ⚠️ **Why Consumable:** several courses can share one price (two ₹499 courses both use
> `course_tier_499`). A consumable can be bought repeatedly; the app consumes it right after
> purchase and records which course was unlocked in Firestore. Do NOT use "one-time" /
> non-consumable — a user could then only ever buy ONE ₹499 course.

> The IDs/prices must match `lib/core/constants/billing_tiers.dart`. To add a new price later:
> add a `PriceTier` there, rebuild, AND create the matching product here.

---

## Step 6 — License testing (so test buys don't charge real money)
1. Play Console → ☰ → **Setup → License testing**.
2. Add `vettriforever@gmail.com` (and any other tester emails).
3. Save. These accounts see a **test card** and are not charged real money.

---

## Step 7 — Install from the testing track and test
1. On the phone, open the **opt-in link** from Step 4 → become a tester.
2. Install **Vettri Learning** from that link (it installs the Play version, not the sideloaded one).
3. Open a paid course (priced at a tier) → **Buy with Google Play** → complete the test purchase.
4. The course should unlock and appear under purchased courses.

> If you see *"product not set up"*: the product isn't Active yet, or the build with that
> product hasn't finished processing on the track — wait a few minutes and retry.

---

## Step 8 — Go to Production (later)
Once internal testing works (purchase + Google Sign-In):
**Production → Create new release → add the build from library → Review → Start rollout.**
First production review can take a few hours to a few days.

---

## Important notes
- **Bump the version** for every new upload: edit `pubspec.yaml` `version:` (e.g. `1.0.0+1` → `1.0.1+2`).
- **Client-side grant only (current):** purchases are granted in the app without server
  verification. This is fine to launch but is spoofable. Hardening = **Phase 3** (a Firebase
  Cloud Function that verifies the purchase token with the Play Developer API).
- **Razorpay user-choice billing = Phase 3** and also needs that backend + enrolling in the
  user-choice program. For now the app uses **Google Play Billing only** in-app, which is
  Play-Store compliant.

## Quick checklist
- [ ] Account identity verified
- [ ] App created in Play Console
- [x] Upload SHA-1 added to Firebase, `google-services.json` refreshed
- [ ] `flutter build appbundle --release` succeeds
- [ ] `.aab` uploaded to Internal testing
- [ ] 6 consumable products created **and Active**
- [ ] License testers added
- [ ] All existing paid courses re-priced to a valid tier in admin
- [ ] Test purchase works on a Play-installed build
- [x] App signing SHA-1 also added to Firebase
