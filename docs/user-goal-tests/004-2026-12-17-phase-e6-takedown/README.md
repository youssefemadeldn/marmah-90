# User-goal walk 004: phase E6, the takedown

Written 17 December 2026, against `docs/phases/PHASE-E-GOALS.md` G-MEDIA-09 and
`docs/phases/PHASE-E6-IMPLEMENTATION-PLAN.md`. This is the record of what the walk walks, what it leaves
behind on staging, and which parts are the API's and which are the screen's.

## What the goal says

> Start: a club with a logo, a cover and a gallery.
> Steps: in the portal, remove the cover.
> Pass: the cover stops rendering in both apps on the next fetch, the row is `Removed`, the object is still
> in the bucket for the grace period, and an audit row records who removed it.

Four facts, and the walk covers the one no API test can: the cover stops rendering in both apps on the next
fetch. The row, the audit row and the object's survival are `SuperAdminMediaTests` and `MediaServiceTests`;
the thirty-day deletion is the grace-period job's own test, both ways (removed 31 days ago loses its object
and row, removed yesterday stays).

## The pair, and why it is a pair

| Walk | App | Asserts |
| --- | --- | --- |
| `g_media_09_present_test.dart` | admin | the cover block draws the club's cover (`clubMedia.coverImage`), and offers its remove control |
| `g_media_09_present_test.dart` | player | a club card draws its cover (`clubs.coverImage`) |
| `g_media_09_absent_test.dart` | admin | after the takedown: no cover image, no remove control, and the block still offering an upload |
| `g_media_09_absent_test.dart` | player | after the takedown: no club card draws a cover |

An absent half on its own would say nothing: a screen that never drew a cover passes it. The present half is
what makes the absence mean something, and the two halves are ordered by the takedown, not by the run.

## The order, made mechanical

No job can hold a browser step between two walks, so the order is two dispatches with the portal step
between them:

1. `gh workflow run emulator-goal-walks.yml --ref staging -f media_phase=before`
2. the takedown, driven in a cloud browser against the staging portal as the super admin
3. `gh workflow run emulator-goal-walks.yml --ref staging -f media_phase=after`

`scripts/walk-list.sh` carries `player-media-before`, `player-media-after`, `admin-media-before` and
`admin-media-after`, and the workflow's `media_phase` input swaps the role for both the APK build and the
walk, so a build and a walk cannot drift apart. An ordinary push runs the ordinary lists, which do not carry
the takedown walks.

## Repeatable without a person: which half restores, and why

The pair changes state. After the absent half the staging club has no cover, so a present half that only
observed would fail on the next cycle - the same non-repeatable-walk problem that cost three attempts on
G-MEDIA-02.

**Chosen: the admin present half restores.** When the block draws no cover, the walk uploads one through the
club admin's own upload control - the same button, the same presign, PUT and commit that G-MEDIA-02 walks -
with the seam standing in for the system picker, which is the only thing the seam touches. On a build without
the seam it fails with that reason rather than passing on a cover it did not put there.

The player present half cannot restore anything: a player has no way to give a club a cover. Its job starts
at the same moment as the admin job, so it waits for the restore to reach its own fetch - ninety seconds,
then one re-entry of the list to ask the server again - and logs which of the two happened. If the cover
never appears, its failure names that dependency instead of blaming the card.

Restoring at the end of the absent half was the other option and was not taken: the two apps' absent jobs run
in parallel, so a restore from the admin absent half could land while the player absent half was still
looking, and the player would then fail for a cover that was put back after the takedown it is checking.

## What the pair leaves behind on staging

Written down rather than discovered:

- the staging club has no cover;
- the cover's `MediaAssets` row is `Removed`, with `RemovedAt` and `RemovedByUserId` set;
- the object is still in the bucket, and stays there until the grace-period job's next cycle deletes it
  (every six hours and at start);
- an audit row `club.media.takedown` names the actor and the asset key;
- the club's logo and gallery are untouched - the goal is about the cover.

The next present half uploads a new cover, which is a new object under a new key and a new row.

## The portal step

The portal is an Angular app on staging with a real sign-in, so the takedown is driven the way a person does
it: sign in as the staging super admin, open the club, find the cover in the pictures section, press remove,
read the confirm, and see the section redraw without it. That browser session is the portal's layer. If the
route is blocked - a sign-in that cannot be completed, a portal that will not load - this document says which
step is unwalked and why rather than calling an API request the portal.

## Run record

### Before: run 50051765882, dispatch `media_phase=before`, head `a780a10`

- Admin job (154299955077): `walks: every admin-media-before walk passed (1 of 1)`, `flutter drive` exit 0,
  3 screenshots. The walk logged `the block drew a cover before this step: true`, so the restore path was
  not needed and the half observed the cover it asserts, then
  `the cover block draws https://pub-d34c1d4d648a4f5aacfdddcf1f380a15.r2.dev/clubs/3f7c1a529b4e4d3a8c116a0b5e2d7001-cover-faed4c0d0cc5cdd0.webp`.
- Player job (154299954955): green, `1 of 1`. The club card drew its cover on the first load, so the
  re-entry the walk allows for was not used.
- The run's overall conclusion is `failure`, and the only red in it is the push job, which is not part of
  this pair: it could not get a Firebase token (`AUTHENTICATION_FAILED`), so `player-G-PLAYER-20` found no
  notification. That is an environment result and is recorded here rather than left to be read as media.

### The takedown, in the portal

Driven in a cloud browser against the staging portal as the staging super admin, signed in from the saved
session. The club page's pictures section listed the club's pictures with their state; the drawn cover's
Remove opened a confirm that names the picture and says it stops rendering in both apps immediately and the
file is deleted after 30 days. After confirming, the section redrew with that row reading `Taken down` and
no cover left drawn. Screenshot of the section right after the removal:
`cloud-browser-20261217-123504.png`.

Checked against the database, not only the screen:

- `Clubs.CoverUrl` is null for `Kafr El Regalt Club` (`3f7c1a52-9b4e-4d3a-8c11-6a0b5e2d7001`);
- the newest `ClubCover` row is `Status = 1` (Removed) with `RemovedAt` and `RemovedByUserId` set;
- an audit row `club.media.takedown` at `2026-12-17 12:34:55.853427+00`.

The object was not deleted: the row's key is still the one the present half drew, and the grace-period job
owns the deletion.

### After: run 50054134352, dispatch `media_phase=after`, head `a780a10`

- Admin job (154307934194): `walks: every admin-media-after walk passed (1 of 1)`, 2 screenshots.
  `G-MEDIA-09-absent-02-cover-absent.png` shows the cover block drawing its empty placeholder, the cover's
  remove control gone, and the club's logo still drawn in the header and in the logo block - the goal is
  about the cover, and the logo is untouched.
- Player job (154307934030): `walks: every player-media-after walk passed (1 of 1)`, 2 screenshots, and the
  log line `G-MEDIA-09 absent: 0 club card(s) still draw a cover: []`.
  `G-MEDIA-09-absent-01-signed-in.png` shows the club list with both clubs drawing their logos and no cover
  banner on either.
- Same environment red in the push job as in the before run.

Both screenshots were looked at, not only named.

### What is now left on staging

Exactly what the section above predicted: the club has no cover, the cover's row is Removed with who and
when, the object is still in the bucket until the purge job's next cycle, the takedown audit row is there,
and the logo and gallery are untouched.

### Restoring the cover: run 50056707513, dispatch `media_phase=before`, head `f22c591`

The pair leaves the club with no cover, so the next `before` dispatch is both the restore and the proof that
the ensure step works. The admin job (154316807630) walked it on exactly that board:

- `G-MEDIA-09 present: the block drew a cover before this step: false` - the block drew none, which is the
  state the after run left;
- `G-MEDIA-09 present: restored the cover to
  https://pub-d34c1d4d648a4f5aacfdddcf1f380a15.r2.dev/clubs/3f7c1a529b4e4d3a8c116a0b5e2d7001-cover-110ad39ea335d308.webp`
  - uploaded through the club admin's own control, with the seam standing in for the picker;
- `G-MEDIA-09 present: the cover block draws .../cover-110ad39ea335d308.webp` - the drawn cover, asserted;
- `walks: every admin-media-before walk passed (1 of 1)`.

The database agrees: `Clubs.CoverUrl` for the staging club is that URL again.

The player job (154316808010) walked the same restored board and passed: `G-MEDIA-09 present: 1 club
card(s) draw a cover: [3f7c1a52-9b4e-4d3a-8c11-6a0b5e2d7001]`, which is the club the admin half had just
given a cover to. It did not need the re-entry the walk allows for, so the admin half's restore had reached
the player's own fetch by the time it loaded.

So present, absent, present is repeatable without a person restoring anything, and the restore is the same
code path a club admin uses. The cover now on staging is the one this run uploaded; the one the takedown
removed is a different object under a different key, still in the bucket until the grace-period job's next
cycle.
