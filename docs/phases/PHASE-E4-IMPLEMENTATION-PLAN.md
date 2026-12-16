# Phase E4: player and staff photos

Written 16 December 2026, before the code. Design: v3 sections 2 (S3, S4), 5.2 and 7.3. The API half
already exists from E2 (`/me/avatar/presign|commit|DELETE`), so this phase is the payload and the
screens.

## What E4 delivers

A player sets their own photo from the player app and sees it on their profile; other players see it on
the board card next to the nickname the slot already carries. A staff account sets its own photo from
the admin app and sees it in the account screen and the users list. Initials remain the fallback
everywhere, which is what both apps draw today.

Out of scope: the cover and gallery (E5), report and takedown (E6).

## Payload

Additive, so the apps can ship in either order:

| DTO | Field | Where |
| --- | --- | --- |
| `UserProfileDto` | `avatarUrl` | player profile, login response |
| `SuperAdminUserDto` (portal admins list) | `avatarUrl` | portal |
| admin users list item | `avatarUrl` | admin app users screen |
| `AdminBookingProfileDto` | `avatarUrl` | admin booking detail |
| `SlotDto` | `avatarUrl` | the board card, next to `nickname` |

The media service already writes `AppUser.AvatarUrl` on commit, so the DTOs read that column; no new
query.

## Screens

**Player app.** `player_app/lib/core/media/` gains the same three pieces the admin app has: the
downscale targets, the media client (presign/commit for the avatar) and the upload controller. The
profile screen gains the photo above the name, with initials as the fallback and a tap to change it.
The board card draws the photo at 24 dp next to the nickname.

**Admin app.** The account screen's existing 40 dp circle becomes the staff photo when there is one, and
tapping it uploads one through the same block E3 built with `avatarTarget` instead of `clubLogoTarget`.
The users list draws each player's photo at 40 dp with initials as the fallback.

## Keys

`player_app/lib/core/keys.dart` gains `ProfileKeys.avatarButton` and `ProfileKeys.avatarProgress`, and
`BoardKeys.playerAvatar`. `admin_app/lib/core/keys.dart` gains `AccountKeys.avatarUploadButton` and
`UsersKeys.userAvatar`. Each is added with its widget, in the same commit, because a declared key
without its widget fails `widget_keys_test.dart` in both apps.

## Tests

- Backend: `AvatarTests` in `Marmah90.WebAPI.Tests` — the avatar commit sets `AppUser.AvatarUrl` and is
  audited; a key belonging to another account is refused (already covered by `MediaServiceTests`); the
  profile payload carries the field.
- Flutter: the keys guard gains the new keys; a widget test for the profile avatar block's states with a
  fake media client.

## The walk, and the limit E3 found

G-MEDIA-03 and G-MEDIA-04. The same limit applies as in E3: the system photo picker is outside the
Flutter tree, so an integration test cannot tap it. The walk covers the screen, the sheet and the
refusal path; the bytes-to-bucket path is proven against the real bucket by the API walk. The question
is with the owner.

## Rollback

Additive fields and additive screens. Reverting the app builds leaves the API and the rows untouched.

## Deviations, as they happened

- **The player app has no separate crop screen.** `image_cropper`'s Android module is compiled against
  an older SDK than the player app's dependency graph allows and Gradle refuses the build
  (`androidx.annotation:annotation-experimental:1.4.0 requires 34 or later`, `:image_cropper is
  compiled against android-33`). The admin app's smaller graph builds with the same plugin, so the fix
  is not a version bump for both. The player app picks at 512 px and the circle crops by drawing. The
  upload is still 512 px and still re-encoded, so the contract's size half holds; the square half is
  done by the slot rather than by a crop screen. If a real crop is wanted in this app, the way is a
  Gradle subproject override for the plugin's compileSdk, which is a build change and its own decision.

## The public slot payload gains one field, on his instruction

`GET /api/v1/slots` now answers `bookedByAvatarUrl` beside the `bookedByName` it already carried. This is
the only change to the frozen public shape in this phase, and it was made deliberately rather than by
loosening the guard:

- **Who asked:** Emad, 16 December, answering the question this plan raised. A player's photo is visible
  to every user type, and the board card is the one place a player sees another player, so without the
  field the decision had no screen.
- **How the guard was updated:** the fixture `backend/Marmah90.WebAPI.Tests/Fixtures/api-shape/slots.json`
  was regenerated with `CAPTURE_API_SHAPE=1`, and the diff was inspected field by field before it was
  committed: seven slots, one added key each, value `null`; nothing else changed except the response
  timestamp, which the test normalises away. The comparison itself is unchanged and still byte for byte.
- **What it costs:** a client that does not know the field ignores it, which is why this is additive and
  not a version bump. The shipped player app keeps working.

## The walks, and what the seam build proves

Two goals from `PHASE-E-GOALS.md` are walks now: `G-MEDIA-01` (club logo, admin app) and `G-MEDIA-03`
(player photo, player app), in `admin_app/integration_test/goals/g_media_01_test.dart` and
`player_app/integration_test/goals/g_media_03_test.dart`, both registered in `scripts/walk-list.sh`.

Each is written as two layers, and the walk document keeps them apart so a green stub is never read as a
proven picker:

- **The screen layer** runs on any build: the control is where the goal says it is, and tapping it starts
  the flow.
- **The upload layer** runs only on a build compiled with
  `--dart-define=WALK_PICKER_ASSET=assets/walk/walk-photo.png`. It walks downscale, presign, PUT, commit,
  the picture landing on screen, and (player) the picture coming back after leaving Profile and returning,
  which is what makes it the server's photo rather than widget state.

`scripts/build-staging-apk.sh` now passes that define for every walk build, so the layer runs wherever a
walk APK runs. A build without the define says so in its own step instead of silently skipping.

The picker itself is still unproven by any walk: the system picker is outside the Flutter tree. That layer
is a person picking a real photo on a device, which is how it is recorded.

## The host a picture draws from, and why it left the rows

Decided 16 December, on the instruction that the bucket moves to `marmah-media-staging.vetlinkapp.com` and
`marmah-media.vetlinkapp.com`: **resolve at read, do not rewrite rows.**

The problem it solves is not the move itself, it is that `Clubs.LogoUrl` and `AppUser.AvatarUrl` store the
whole public URL, written at commit time. The host was therefore frozen into every row, and every future
domain change would be a data migration with a window in which some rows point at the old host.

`MediaUrlResolver` (one class, `Storage:R2:PublicBaseUrl` as its only input, registered once) now sits at
the read boundary and returns the URL a client should draw:

- an object key (`clubs/...`, `users/...`) is composed against the current base;
- an absolute URL whose path is a media key and whose host is a media host (any `*.r2.dev`, or the host
  configured right now) is rebuilt on the current base, so a row written on `r2.dev` draws from the new
  host without the row changing;
- anything else - a path the disk store serves, a URL typed into the portal, a foreign host - is returned
  untouched. A value the resolver does not recognise is stale at worst, never broken.

It is applied where a stored URL becomes a response: `BookingMapper` (club logo on a booking),
`SlotMapper` (`bookedByAvatarUrl` on the board), `UserMapper` (profile and user details), `AuthService`
(the club summary in the auth payload) and `SuperAdminService` (the portal's club list).

Proven on the real staging rows, with a new host as configuration and the rows left alone: both stored club
logos and the stored avatar resolve to `https://marmah-media-staging.vetlinkapp.com/...` from the values in
the database, and five unit tests cover the old host, the new host, a bare key, the pass-through shapes and
no base configured at all.

What this deliberately does not do: it does not flip `Storage__R2__PublicBaseUrl`. That waits until the
hostname actually serves an object; both hostnames still answer 403 with Cloudflare error 1014, which means
the zone and the bucket are in different Cloudflare accounts.
