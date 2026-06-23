# AWS S3 + Cognito setup (replaces Cloudinary)

The app uploads profile images, course PDFs and videos to **S3**. It authenticates
with **temporary credentials** from a **Cognito Identity Pool** (guest access) — so
no long-term AWS secret is shipped in the APK. Uploaded objects are **public-read**
so the stored `https://…s3…/key` URLs load directly (PDF viewer, video, image).

You need to create 3 things, then put 3 values into `.env`.

---

## 1. Create the S3 bucket
1. AWS Console → **S3** → **Create bucket**.
2. **Bucket name:** e.g. `vettri-learning-media` (must be globally unique).
3. **Region:** pick one near your users, e.g. **`ap-south-1`** (Mumbai). Remember it.
4. **Block Public Access:** **uncheck "Block all public access"** (we serve media by URL).
   Acknowledge the warning. Create the bucket.

### 1a. Make objects public-read (bucket policy)
Bucket → **Permissions** → **Bucket policy** → paste (replace `YOUR_BUCKET`):

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "PublicReadObjects",
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:GetObject",
      "Resource": "arn:aws:s3:::YOUR_BUCKET/*"
    }
  ]
}
```

### 1b. (Only if you also run the web build) CORS
Native Android/iOS doesn't need this. For Flutter **web**, add under
**Permissions → CORS**:

```json
[
  { "AllowedHeaders": ["*"], "AllowedMethods": ["GET","PUT"], "AllowedOrigins": ["*"], "ExposeHeaders": [] }
]
```

---

## 2. Create the Cognito Identity Pool
1. AWS Console → **Cognito** → **Identity pools** → **Create identity pool**.
2. **Enable "Guest access"** (unauthenticated identities) — this is what lets the
   anonymous app get temporary credentials.
3. Name it e.g. `vettri-learning-pool`.
4. When prompted for roles, let it **create a new IAM role** for the
   **unauthenticated (guest)** role. Finish creating the pool.
5. Copy the **Identity pool ID** — looks like `ap-south-1:xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx`.

---

## 3. Allow the guest role to upload
The guest role needs permission to write to the bucket.

1. AWS Console → **IAM** → **Roles** → open the pool's **Unauth/Guest** role
   (name contains `Unauth`).
2. **Add permissions → Create inline policy → JSON** → paste (replace `YOUR_BUCKET`):

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AppUploads",
      "Effect": "Allow",
      "Action": "s3:PutObject",
      "Resource": "arn:aws:s3:::YOUR_BUCKET/*"
    }
  ]
}
```

3. Save. (Write-only by design — no list/delete/read, so a leaked pool id can't
   enumerate or delete your media; reads go through the public bucket policy.)

---

## 4. Put the values in `.env`
Edit `C:\RRB\.env`:

```
AWS_REGION=ap-south-1
AWS_S3_BUCKET=vettri-learning-media
AWS_COGNITO_IDENTITY_POOL_ID=ap-south-1:xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
```

Then rebuild the app. Test an upload from the **Admin** screens (PDF/video) and a
**profile image** — the returned URL should be `https://<bucket>.s3.<region>.amazonaws.com/...`
and open in a browser.

---

## Security notes
- **Guest write access:** anyone who extracts the Identity Pool id could upload to
  the bucket (not read-list, not delete). Acceptable for launch; if abuse appears,
  tighten by federating Firebase Auth → Cognito (developer-authenticated identities)
  so only signed-in users can upload.
- **Public media:** like Cloudinary before, anyone with a file URL can view it.
  Paid course videos are therefore not DRM-protected — same as the previous setup.
- **Costs:** S3 charges for storage + egress. Set a billing alarm.
