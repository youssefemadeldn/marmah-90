# Phase E1 on staging: the club logo in an R2 bucket

Run on 16 December 2026 against https://marmah-staging-api.169.58.64.110.sslip.io and
https://marmah-portal.169.58.64.110.sslip.io/. Written as it happened, including the attempt that
failed.

Phase E1 is one slice of the media work: the club logo moves from the Docker volume to a Cloudflare R2
bucket, behind the `IClubLogoStore` interface phase D put in place. Same endpoint, same 2 MB cap, same
magic-byte check, same `Clubs.LogoUrl` column. The plan is `marmah-90-phase-e1-r2-store-plan.md`;
this is what actually happened.

**1. The code.** `R2ClubLogoStore` is a second implementation of `IClubLogoStore`, chosen by
`Storage:Provider` (`disk` when absent, so a container with no bucket settings behaves exactly as it
did). The store keeps the disk store's contract: the key is the club id and a hash of the bytes, so
the same picture uploaded twice is one object and a replaced logo gets a new key. It answers an
absolute URL on the bucket's public base, and the host mounts the `/media/clubs` static route only when
the store has a local root. Branch `phase-e/r2-store`, CI green in runs 49783424942 and 49784501718,
merged to staging at `14b2a83`.

**2. The settings.** Six variables on the staging API, one of each after cleanup: `Storage__Provider`,
`Storage__R2__AccountId`, `Storage__R2__AccessKeyId`, `Storage__R2__SecretAccessKey`,
`Storage__R2__Bucket` (marmah90-media-staging), `Storage__R2__PublicBaseUrl`. The token was checked
against the bucket first: both buckets reachable, staging empty, and the token refused to list buckets,
which is the scope we want. The public base is the bucket's `r2.dev` URL by his decision, until he buys
a domain; swapping to a custom domain later is that one variable.

Two deploys of the same code were made before any upload: one with the provider on `disk`, to prove
nothing changed, then one with it on `r2`. Health 200 both times.

**3. The upload that failed.** The first logo upload through the portal returned 500. The log named
it: `Amazon.S3.AmazonS3Exception: STREAMING-AWS4-HMAC-SHA256-PAYLOAD not implemented`. The AWS SDK
signs a PUT with a chunked streaming payload unless told otherwise, and R2 does not implement that
form. Fixed in `2b6a14c` by signing an unsigned payload over TLS, which is what R2 wants. No unit test
could have found this; it took the bucket.

**4. The byte-for-byte check, after the fix.**

- A 64x64 PNG was generated for the purpose, `sha256 515a9b17edac1e580fbd9f711659cb619b741ce7b5e5ba92d7ead150b004e23b`,
  10,362 bytes, recorded before anything touched the bucket.
- It was uploaded through the portal as the logo of `Audit Probe 1797235673` (inactive, no logo
  before), on the club's own screen, with the club form's Save.
- `Clubs.LogoUrl` came back as
  `https://pub-d34c1d4d648a4f5aacfdddcf1f380a15.r2.dev/clubs/ee69757fb0e24fafac91892f317cc229-515a9b17edac1e58.png`,
  not a `/media/clubs` path.
- Two anonymous fetches of that URL: 200, `image/png`, `Content-Length: 10362`,
  `Cache-Control: public, max-age=31536000, immutable`, and both byte-identical to the original file.
- The bucket holds exactly one object under that key, 10,362 bytes, same content type and cache
  header, read with the same credentials through an S3 client.
- `/media/clubs/<the same name>` answers 404: the static route is not mounted when the store is a
  bucket.
- The portal's club header, which showed the "90" initials, now shows the uploaded image.

**5. The rollback rehearsal.** With the store switched back to `disk` and redeployed, the same PNG
uploaded again landed on the volume: `LogoUrl` became `/media/clubs/…png`, and the API served it with
identical bytes (same sha256). Then the provider went back to `r2`, the API was redeployed, and the
logo was uploaded once more, so the club now points at the bucket URL again. Three
`club.logo.changed` audit rows, one per upload. Both shapes coexist during a switch: rows written
while on disk keep their path and keep working, because R2 objects are never deleted on rollback.

**6. Two things found along the way.**

- The Coolify API duplicates environment variables on `POST`: the six variables each came back twice,
  with identical values. The duplicate set was deleted and the list confirmed at one of each. Worth
  remembering for the production move, because a duplicate carrying a stale value silently wins.
- The disk store writes file names with a double dot (`…515a9b17edac1e58..png`) because it appends
  `.` to an extension that already has one. Harmless, pre-existing, and left alone rather than
  widened into this phase; the bucket store trims the dot, so object keys are clean.

**7. What is not done.** Production has no bucket settings and is untouched. The media table,
presigned direct upload, player avatars, club covers and galleries, and image transforms are all still
ahead. Club images are not yet behind a pending/approval state, which the proposal recommends before
club admins can upload.
