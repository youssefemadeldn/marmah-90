# Phase E2: the media table and the commit-verified upload

Written 16 December 2026, after the v3 design was approved. This is the plan the development workflow
asks for, with the tests named before the code, the verification on staging, and the rollback.

## What E2 is

The storage half (E1) is live: club logos in an R2 bucket, verified byte for byte. E2 turns that into a
system that holds more than one picture per club and per person: one table that records ownership, one
presigned upload path so a phone never streams megabytes through the API, and a commit call that checks
what landed before anything is published.

Out of scope for E2: the screens (E3, E4, E5) and the takedown and report surfaces (E6).

## Schema

`MediaAssets`, one row per stored picture: `Id`, `OwnerType` (Club, User), `OwnerId`, `ClubId` (null for
a person's photo, so the tenancy filter covers club rows the way it covers every other club table),
`Surface` (ClubLogo, ClubCover, ClubGallery, UserAvatar), `Key` (unique), `ContentType` (from the magic
number, never the file name), `Bytes`, `SortOrder`, `Status` (Active, Removed), `CreatedByUserId`,
`CreatedAt`, `RemovedAt`, `RemovedByUserId`. Index on `Key` (unique) and on
`(OwnerType, OwnerId, Surface, Status)`.

`AppUser.AvatarUrl` (varchar 300, null) joins `Clubs.LogoUrl` as the pointer column. Both stay
denormalised on purpose: the profile query is one row, and the bucket is never the only record of what a
club or a person looks like.

Migration: `20261216121827_AddMediaAssets`.

## API

| Route | Policy | Behaviour |
| --- | --- | --- |
| `POST /api/v1/admin/club/logo/presign` | ClubAdmin | body `{contentType, bytes, sha256}`; refuses a non-picture type, a size over 4 MB, a missing or malformed hash, more than 20 uploads in an hour, a club over 80 MB. Answers `{uploadUrl, key, expiresAt, maxBytes}` |
| `POST /api/v1/admin/club/logo/commit` | ClubAdmin | body `{key}`; refuses a key outside `clubs/{thisClubId}-`, refuses a missing object, refuses and deletes a non-picture, writes the row, sets `Clubs.LogoUrl`, audits `club.logo.changed` |
| `DELETE /api/v1/admin/club/logo` | ClubAdmin | marks the active row Removed, clears `Clubs.LogoUrl`, audits |
| `POST /api/v1/me/avatar/presign`, `/commit`, `DELETE` | authenticated | the same, for `users/{thisUserId}-avatar-`; the route takes no user id, which is the rule that stops anyone setting a picture on another account |

Caps, all refused at presign so a wrong client fails before it sends anything: logo 4 MB, account photo
8 MB, cover or gallery image 16 MB, 12 gallery images per club, 80 MB per club, 20 uploads an hour.

**Deviation from v3, recorded:** v3 says the commit answers the updated profile or club DTO. It answers
`MediaAssetDto` (`id`, `url`, `surface`, `contentType`, `bytes`, `sortOrder`) and the client refetches
the profile. Reason: returning the profile from the media service would make it depend on every owning
service, and the app already refetches after a save.

## Tests, written with the code

`backend/Marmah90.WebAPI.Tests/Unit/MediaServiceTests.cs`, eight tests:

1. a logo ticket names a key under the club's own prefix;
2. a picture over the cap is refused at presign (422 `MEDIA_TOO_LARGE`);
3. a type that is not a picture is refused at presign (422 `MEDIA_UNSUPPORTED_TYPE`);
4. a key belonging to another club cannot be committed (403 `MEDIA_KEY_NOT_OWNED`);
5. bytes that are not a picture are refused at commit **and the object is deleted**;
6. a committed logo sets `Clubs.LogoUrl`, writes the media row and audits;
7. a photo can only be committed for the account that uploaded it (403);
8. the twenty-first upload in an hour is refused (429 `MEDIA_RATE_LIMITED`).

Plus the existing `MigrationSmokeTests`, which applies the real migration to a real PostgreSQL in CI.

## Keys contract

The contract already exists in both apps, from earlier phases, and this phase extends it rather than
introducing it:

- `player_app/lib/core/keys.dart` and `admin_app/lib/core/keys.dart`: one class per screen, one source of
  truth, every key listed in `all`.
- `player_app/test/widget_keys_test.dart` and `admin_app/test/widget_keys_test.dart`: the guard. It
  pumps each screen and fails when a declared key is not on its widget or a key is duplicated.
- `flutter test` runs in CI in `.github/workflows/build-apks.yml` (lines 63 and 209, one per app) and in
  `ios.yml` (line 167), so a missing or stale key fails a pull request rather than a later walk.

Keys E3 to E5 must add, named here so the widgets cannot ship without them: `admin.logoUploadButton`,
`admin.logoPickCamera`, `admin.logoPickLibrary`, `admin.logoProgress`, `admin.logoRetry`,
`admin.coverUploadButton`, `admin.galleryAddButton`, `admin.galleryCount`, `admin.avatarUploadButton`,
`player.profileAvatar`, `player.profileAvatarPick`, `player.boardPlayerAvatar`. The portal gets
`data-testid` attributes in `portal/src/app/core/test-ids.ts`.

## Verification on staging

Against the real bucket and the real API, with a club admin account:

1. refusals first, so a failure cannot disturb a club's real logo: PDF presign, 5 MB presign, foreign-key
   commit, each with its expected code;
2. a probe PNG through presign, PUT to the bucket, commit, then read back `Clubs.LogoUrl`, the
   `MediaAssets` row and the audit row;
3. the club's real logo re-uploaded through the same path, so the club ends correct and the new path is
   proven with the real asset;
4. the public URL fetched anonymously, bytes compared to the file that was uploaded.

## Rollback

The endpoints are additive and the pointer columns keep their old meaning. Rolling back is redeploying
the previous image: the table stays, unused, and `Clubs.LogoUrl` keeps pointing at whatever it pointed
at. Nothing in the bucket is deleted by a rollback.
