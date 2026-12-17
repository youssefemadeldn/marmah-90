# Walk 003: the cover and the gallery, 16 December 2026

The user-goal walk for E5's G-MEDIA-02, and the record of what it walked, what it could not, and what a
green in it does and does not mean.

## The goal, as he accepted it

From `docs/phases/PHASE-E-GOALS.md`, G-MEDIA-02:

> Start: a club admin signed in, club with no cover and no gallery.
> Steps: upload a cover, then three gallery images, then try a thirteenth.
> Pass: the cover and the three images are drawn in the app; the thirteenth is refused by the UI and, if
> forced through the API, by the server with `MEDIA_QUOTA_EXCEEDED`.

## The walk

`admin_app/integration_test/goals/g_media_02_test.dart`, registered in `scripts/walk-list.sh`. Six steps:

1. the club admin signs in;
2. the account tab opens;
3. the cover block offers an upload;
4. the gallery block offers an add tile and shows a count;
5. the bundled picture becomes the cover, and the remove control appears, which only exists when a cover
   does;
6. three adds, each waiting for the count to rise by one, then the count has risen by three and the grid
   draws three more tiles than it did before.

The seam carries three distinct pictures - a green, a blue and a pink square, generated deterministically -
because the object key carries the hash of the bytes: the same file three times is one object and one row,
and would prove nothing about a second picture.

## What this walk cannot do

- **The thirteenth refusal is not walked.** Twelve distinct pictures would be twelve uploads of minutes
  each. The cap is proven where it lives: `MediaServiceTests` makes twelve pictures and forces the
  thirteenth, and the block refuses at the cap in the UI.
- **The system picker is not walked.** The seam replaces it on a walk build. A person picking a real photo
  on a device is his check, and it stays his.
- **The gallery is admin-side only.** No accepted goal draws it for a player, so the public payload does not
  carry it.

## Results

**Run 49865380790, admin app: G-MEDIA-02 walked green.** Six steps, `flutter drive` exit 0. Screenshots:

- `G-MEDIA-02-01-sign-in.png`, `G-MEDIA-02-02-account-tab.png`, `G-MEDIA-02-03-cover-block-still.png`
- `G-MEDIA-02-04-gallery-block.png`: both blocks on the account tab, with the cover upload, the gallery add
  tile and the count reading "0 of 12".
- `G-MEDIA-02-05-cover-upload.png`: the cover strip drawn in the block with the upload button beside it, so
  the cover went up and the block draws it.
- `G-MEDIA-02-06-gallery-three.png`: taken after the three adds. The assertions for this step passed - the
  count rose by three and the grid drew three more tiles - but the screenshot shows the list scrolled to the
  add button rather than the grid, because the adds scrolled it. The step now brings the count into frame
  before the picture is taken, so the next run's screenshot shows the three pictures themselves.

The same run's other numbers: 12 of 12 admin walks ran, and the only failure was G-ADMIN-10, which is not
media - it needs an Available slot at the moment it walks, and the seed that was meant to provide one is
still not landing where that walk looks. The player job in the same run failed at its build on Gradle
network errors after three attempts, so G-MEDIA-04 was not walked there.

## Where the cover is drawn for a player

`ClubCardDto` carries `coverUrl`, and the player app's club card draws it above the row when the club has
one. A club with no pictures looks exactly as it did before this phase. That is the half of G-MEDIA-09 that
needs the player app to draw a cover at all; the takedown itself is the next phase.

## Run 49934267373: the gallery step finally counts what it uploads

The earlier pass in this file was not worth having: the walk was green while changing nothing, because the
seam uploaded the same three files every run and the key carries the hash of the bytes, so the adds were the
same three objects reused and the count never moved. Three fixes went in after that, and this run is the
first that exercised all of them.

From the job log, in order:

- `reset-gallery`: "the gallery holds 0 picture(s) before the reset", "removed 0 picture(s); the gallery now
  holds 0". The reset runs through the club admin's own `DELETE /admin/club/gallery/{id}` and is quiet when
  there is nothing to do.
- `G-MEDIA-02 gallery before: count 0, tiles 0`, then `after upload 1: count 1, tiles 1`, `after upload 2:
  count 2, tiles 2`, `after upload 3: count 3, tiles 3`. The seam's per-run bytes (`WALK_RUN_NONCE`, from the
  workflow's run id) made three new objects instead of three reused ones.
- The strict assertions held: the count rose by exactly three, the grid drew three more tiles, and the three
  tiles draw three different URLs.
- `walks: walked 12 of 12 admin walks; failed: admin-G-ADMIN-10`.

The screenshot `G-MEDIA-02-06-gallery-three.png` from `emulator-admin-49934267373` was looked at, not only
named: the club's pictures block with the gallery heading and the count "3 من 12", three distinct pictures -
pink, blue and green - each with its own remove control, and the add button beneath them.

What this run does not carry: G-ADMIN-10 went red in the same job. The seed worked ("seeding 2026-12-18, 13
Available, nothing to add"), the walk opened that day, and `POST /admin/bookings` answered 201 Created, but
the slot card did not show the customer's name within 25 seconds. The booking exists on the server and the
board did not draw it - recorded here because it is the same day-and-board disagreement the player walks hit
after midnight, not because it is media.

## Run 50041987291: the same walk, with G-ADMIN-10 green beside it

Run `50041987291` (job "Admin app on the emulator", job id 154266446732, head `3426ae8`) walked
`admin-G-MEDIA-02` green again: six steps, `flutter drive` exit 0, 6 screenshots, and this time the job's
summary is `walks: every admin walk passed (13 of 13)` - the G-ADMIN-10 failure recorded above is gone,
because the seed now tops up the Cairo date the walk reads.

The numbers are the same shape as the run above and worth recording again because they are per-run:
`reset-gallery` signed in and found "the gallery holds 0 picture(s) before the reset"; the walk then logged
`gallery before: count 0, tiles 0`, `after upload 1: count 1, tiles 1`, `after upload 2: count 2, tiles 2`,
`after upload 3: count 3, tiles 3`, with the strict assertions holding - three new objects, three new tiles,
three different URLs.

`G-MEDIA-02-06-gallery-three.png` from `emulator-admin-50041987291-1` was looked at again: the pictures
block with "3 من 12", three distinct tiles - pink, blue and green - each with its own remove control, the
add button beneath, and the cover drawn in the header.
