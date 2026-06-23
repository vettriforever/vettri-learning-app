# Seeding default admin & user accounts

Creates the documented default logins in Firebase Auth **and** their Firestore
profiles (so the admin actually gets `role: 'admin'`, which is what unlocks the
`/admin` dashboard).

| Role  | Email           | Password   |
| ----- | --------------- | ---------- |
| Admin | `admin@rrb.com` | `admin123` |
| User  | `user@rrb.com`  | `user123`  |

> ⚠️ These are **development defaults**. Change the passwords (and ideally the
> emails) before shipping to production — edit `ACCOUNTS` in `seed_accounts.js`.

## One-time setup

1. **Get a service account key**
   Firebase Console → ⚙ Project Settings → **Service accounts** →
   **Generate new private key**. Save the downloaded file as:

   ```
   scripts/serviceAccountKey.json
   ```

   (Already git-ignored — never commit it.)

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

The script is **idempotent**: re-running it resets the passwords/roles to the
documented defaults and preserves each user's `purchasedCourses`.

## How admin works in this app

- `users/{uid}.role == 'admin'` → app routes to `/admin` (see
  `lib/core/services/firestore_service.dart` and `lib/core/di/providers.dart`).
- The client app never writes `role: 'admin'` itself, so admins **must** be
  provisioned this way (or edited directly in the Firestore console).
