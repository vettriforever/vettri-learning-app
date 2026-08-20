# Seeding development admin & user accounts

Creates throwaway logins in Firebase Auth **and** their Firestore profiles (so the
admin actually gets `role: 'admin'`, which is what unlocks the `/admin` dashboard).

| Role  | Email           | Password   |
| ----- | --------------- | ---------- |
| Admin | `admin@rrb.com` | `admin123` |
| User  | `user@rrb.com`  | `user123`  |

> ⚠️ **These are development-only credentials and do not exist in the live
> project.** The real admin on `vettri-academy-v2` is **`admin@vettriacademy.com`**
> (password-only, no Google provider linked). It is not managed by this script.

Seeding these into the live project would give anyone who guesses `admin123` full
write access to courses and quizzes plus read access to every user's purchases and
results. The script therefore **refuses to run against `vettri-academy-v2`** unless
you pass `--allow-live-project`. Use it against a dev/staging project instead.

## One-time setup

1. **Get a service account key**
   Firebase Console → ⚙ Project Settings → **Service accounts** →
   **Generate new private key**. Save the downloaded file as:

   ```
   scripts/serviceAccountKey.target.json
   ```

   (Already git-ignored — never commit it.)

   > `scripts/serviceAccountKey.json` is the **retired** key for the old
   > `rrb-preparation-app` project. That project's service account no longer
   > resolves (`invalid_grant: account not found`), so it is no longer the
   > default. See `MIGRATION.md` for the move to `vettri-academy-v2`.

2. **Install dependencies**

   ```powershell
   cd c:\RRB\scripts
   npm install
   ```

## Run it

```powershell
cd c:\RRB\scripts
node seed_accounts.js
```

To point at a different project, set `GOOGLE_APPLICATION_CREDENTIALS` to that
project's key file.

The script is **idempotent**: re-running it resets the passwords/roles to the
documented defaults and preserves each user's `purchasedCourses`.

## How admin works in this app

- `users/{uid}.role == 'admin'` → app routes to `/admin` (see
  `lib/core/services/firestore_service.dart` and `lib/core/di/providers.dart`).
- The client app never writes `role: 'admin'` itself, so admins **must** be
  provisioned this way (or edited directly in the Firestore console).
- `firestore.rules` gates every privileged read/write on that same field, so the
  role is the whole of the admin security boundary — treat admin passwords
  accordingly.
