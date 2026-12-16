# User-goal walk 002: phase E4, player and staff photos

Run on 16 December 2026 against staging. This walk covers the layers that can be walked today and says
plainly which ones cannot, because the harness for media goals does not exist yet and the system photo
picker is outside the Flutter tree.

## Environment

- API https://marmah-staging-api.169.58.64.110.sslip.io, portal
  https://marmah-portal.169.58.64.110.sslip.io, staging database read through the container, bucket read
  with the same credentials the API uses.
- Roles used: the staging player account, through the API the player app calls.
- No money rules in this phase, and that is recorded rather than skipped silently.

## Goals judged

**G-MEDIA-03, a player sets their own photo and it reaches their profile.**

- **Layer 1, reached through the screen: NOT WALKED.** The player app's photo button exists and is
  keyed (`ProfileKeys.avatarButton`), and the walk seam is built, but no integration test for a media
  goal exists in the harness yet. Recorded as a prerequisite gap, not worked around.
- **Layer 2, screen health: NOT CHECKED.** Same reason.
- **Layer 3, numbers: NONE.** No money rule. The size numbers below are evidence, not a rule.
- **Layer 4, the data: PASS.** With the player's own token: `POST /me/avatar/presign` answered 200 with
  key `users/cde9682336d449b6a8403878dab2d72d-avatar-8a9f31c8cae0a739.png`; the PUT to the signed URL
  answered 200; `POST /me/avatar/commit` answered 200 and returned the bucket URL; `GET /me` then carried
  the same URL in `avatarUrl`. The database holds one `MediaAssets` row for that key and one account with
  an avatar set. The public URL answers 200, `image/png`, 18,413 bytes, and its sha256
  `8a9f31c8cae0a73918eb9087e8c3f04644b83e8fb72ad16efb0d2347a882f334` matches the hash in the key, so
  the bytes that were uploaded are the bytes that are served.
- **Layer 5, another role sees it: PARTIAL.** `GET /api/v1/slots` now carries `bookedByAvatarUrl` and
  the player app's slot card draws it at 24 dp next to the nickname. The payload is proven; the screen
  is not walked.

**G-MEDIA-04, a staff account sets its own photo.**

- **Layers 1, 2 and 5: NOT WALKED**, for the same harness reason. The admin app's button exists and is
  keyed (`AccountKeys.avatarUploadButton`), and the admin app builds and passes its keys guard.
- **Layer 4: NOT CHECKED for a staff account specifically.** The route is the same one proven above for a
  player; a staff account is an `AppUser` with a role, and the route takes no role and no user id. That is
  reasoning, not a walk, and it is written down as such.

## The stubbed pick, and what it does not prove

`--dart-define=WALK_PICKER_ASSET=assets/walk/walk-photo.png` makes both apps run the pick step on a
bundled picture. When a media walk is written, that define proves the plumbing end to end: downscale,
presign, PUT, commit, screen update. **It proves nothing about the system picker.** The picker is proven
only by a person picking a real photo on a device, and that check is his.

## One finding worth carrying to the domain decision

While fetching the avatar, the bucket's `r2.dev` URL answered **403** on the first request and 200 on the
next one a few seconds later, with the object present in the bucket the whole time. That is the
rate-limiting the design warns about: `r2.dev` is not meant for real traffic, and a burst gets refused.
It is another argument for the custom domain, and it is the first time we have seen it happen.
