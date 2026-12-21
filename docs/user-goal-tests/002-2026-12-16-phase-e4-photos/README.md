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

## The walks, written

The layers above that were "not walked" are walked by two goals now, and the outcome of their first run
is recorded in the next section once it lands. They are written so that the picker layer can never hide
inside a green run:

| Goal | Walk | Screen layer (any build) | Upload layer (seam build only) |
| --- | --- | --- | --- |
| G-MEDIA-01, club logo | `admin_app/integration_test/goals/g_media_01_test.dart` | sign in, account tab, logo block present, the pick sheet offers camera and photos | the bundled picture goes up and the header takes it, and the retry button must be absent, because it only draws on a refusal |
| G-MEDIA-03, player photo | `player_app/integration_test/goals/g_media_03_test.dart` | sign in, Profile, the photo control is there | the upload runs to the end, the circle draws the photo instead of initials, and the photo comes back after leaving Profile and returning |

`scripts/build-staging-apk.sh` passes the seam define for every walk build, so the upload layer runs
wherever a walk APK runs. A build without the define records "no seam" as its own step instead of passing
quietly.

Two things these walks do to shared staging state, said here so nobody is surprised by them: G-MEDIA-01
leaves the staging club's logo as the bundled walk picture, and G-MEDIA-03 leaves the staging player
account's photo as the same picture. Both converge on repeat runs because the key carries the file's hash,
and both are the staging club and the staging account, not production.

Still not walked by either, and not claimed: the real system picker, and the second player's view of the
board card, which needs two accounts on one board while a walk holds one.

## The first runs, and what they found

**Run 49817364647, admin app.** G-MEDIA-01 walked steps 1 to 3 and failed at step 4, "Upload offers the
camera and the photos": the pick sheet never appeared. The walk was right and the app was wrong. The seam
was checked at the top of the choose step, so on a walk build the sheet was skipped entirely and the
bundled picture went straight up. That made the one media screen a walk can actually drive invisible on the
only build that walks the upload, and it would have let a green upload hide a sheet that never opened.

Fixed in `29b0411`: the sheet always opens, and the seam now replaces only the system picker behind it.
Tapping camera or library on a walk build uploads the bundled picture instead of opening the camera or the
library, so the screen layer is real again and the stub is the picker alone. The three other admin walks
that failed in that run are not media: G-ADMIN-01 never returned from its driver inside 240 s, G-ADMIN-07
failed at its own step 2, and G-ADMIN-10 found no slot offering "book" on the board it was given.

**Run 49824092549, admin app: G-MEDIA-01 walked green.** All five steps, `flutter drive` exit 0, and all
eleven admin walks green in the same job (`Emulator: harness smoke test=success`). Screenshots, from
`emulator-admin-49824092549-1`:

- `G-MEDIA-01-01-sign-in.png`, `G-MEDIA-01-02-account-tab.png`, `G-MEDIA-01-03-logo-block-still.png`
- `G-MEDIA-01-04-pick-sheet.png`: the sheet on screen, "التقاط صورة" and "اختيار من الصور", over the club
  logo block and the account header.
- `G-MEDIA-01-05-stub-upload.png`: the header and the block both draw the bundled walk picture, which is
  the upload committed and the header updated without a reload.

That run also settled the three admin walks that had failed in 49817364647: G-ADMIN-01, G-ADMIN-07 and
G-ADMIN-10 all passed here with the same code, so their failures were the state the earlier cancelled runs
left on the staging board and one driver timeout, not the media work.

**Run 49824092549, player app: G-MEDIA-03 failed at its upload step, and the walk was wrong this time.**
Steps 1 to 3 passed (`G-MEDIA-03-01-signed-in.png`, `-02-profile.png`, `-03-photo-control-still.png`), then
step 4 threw a finder assertion: `'_found != null': No results have been found yet`. The walk built its
"circle" finder as `find.ancestor(...).first` and then used it inside `find.descendant`, and a `.first`
finder has no results until it is evaluated, so the descendant lookup asserted instead of searching.

Two fixes in the same commit: the `.first` is gone, and the walk now registers its own account instead of
signing in as the shared staging player. The goal starts with no photo and initials on screen, and the
shared account keeps whatever photo the previous run gave it, so on the second run "initials replaced by
the photo" would have said nothing. It now asserts the circle draws no picture first, then waits for the
picture, which can only come from the URL the commit returned.


## Run 49831274074: the picture was on the screen, the walk looked in the wrong place

The player walk failed at step 4 again, and this time the failure is mine twice over. Seventeen of eighteen
player walks passed in that run; only G-MEDIA-03 failed.

The screenshot `G-MEDIA-03-04-upload-failed.png` shows the circle drawing the bundled walk picture with the
camera button back and no error text: the upload went through, the commit landed and the block drew the
result. What failed was the assertion that looks for it. The avatar block is a `Stack` whose children are
the circle and the button, so the button's `ClipOval` ancestor does not exist - the two are siblings - and
`find.descendant` of nothing finds nothing. The walk reported "the circle still draws initials" about a
screen that was drawing the photo.

Fixed by anchoring on the block's `Stack` instead of the circle: the ancestor that contains both the button
and the picture. Same commit keeps the fresh account and the "no picture first, then the picture" shape.

## Run 49845610923: G-MEDIA-03 walked green

Five steps, `flutter drive` exit 0, and 18 of 18 player walks green in the same job. The run is red overall,
and the only red in it is the push goal on the Play-services image; the admin job was green too, 11 of 11
with G-MEDIA-01 green again. Nothing in that run was cancelled.

Screenshots, from `emulator-player-49845610923`:

- `G-MEDIA-03-01-signed-in.png`, `G-MEDIA-03-02-profile.png`, `G-MEDIA-03-03-photo-control-still.png`
- `G-MEDIA-03-04-upload-still.png`: the circle drawing the bundled walk picture, the camera button back.
- `G-MEDIA-03-05-reload-still.png`: the same picture after leaving Profile and coming back, which is the
  server's photo rather than the widget's own state.

The two "-still" names are the harness saying the key set on the screen did not change between the step and
the one before it, not that the step did nothing: the picture arrives in an `Image` that carries no key.

What this run does not prove, and no run has: the system picker (a person picking a real photo on a device,
which is his check), and the second player's view of the board card. The board card now has its own walk,
`player_app/integration_test/goals/g_media_04_test.dart`, written and not yet run.

## One finding worth carrying to the domain decision

While fetching the avatar, the bucket's `r2.dev` URL answered **403** on the first request and 200 on the
next one a few seconds later, with the object present in the bucket the whole time. That is the
rate-limiting the design warns about: `r2.dev` is not meant for real traffic, and a burst gets refused.
It is another argument for the custom domain, and it is the first time we have seen it happen.

## Run 49897091154: the board card walked green

The second half of G-MEDIA-03 is now walked: a second player, on the same club's board, sees the first
player's photo on the slot they booked. `player_app/integration_test/goals/g_media_04_test.dart` runs it,
six steps, `flutter drive` exit 0, and the player job is green with 19 of 19 walks. The run as a whole is
red, and the only red in it is the admin job, which is G-ADMIN-10 and not a media goal.

The steps, from the job log: the first player signs in (21:07:23Z), sets a photo (21:08:02Z), holds a slot
and confirms it (21:08:06Z), signs out (21:08:12Z), a second account signs in (21:08:15Z), and the slot
draws the first player's photo (21:08:27Z).

Screenshots, from `emulator-player-49897091154`:

- `G-MEDIA-04-01-first-account.png`, `G-MEDIA-04-02-first-photo.png`: the first account and the photo it set.
- `G-MEDIA-04-03-hold.png`: the hold screen, which is where the earlier attempts stopped.
- `G-MEDIA-04-04-sign-out.png`: the sign-out that `e30844e` made reachable by scrolling to the row first.
- `G-MEDIA-04-05-second-account.png`, `G-MEDIA-04-06-board-card.png`: the second account's board, with the
  booked slot drawing the first player's picture next to their name.

Looked at, not just named: `G-MEDIA-04-06-board-card.png` shows the board on 16 December with two slots
marked booked, `walk269911` and `walk751728`, each with a round picture beside the name. The picture is the
bundled walk asset, a colour gradient, which is why it is a gradient and not a face. The card draws nothing
when the image fails - its `errorBuilder` shrinks - so a picture on screen is the image having loaded, not a
placeholder.

What this run still does not prove: the system picker, as before, and the staff half of the photos work.
G-MEDIA-04, a staff account setting its own photo, has no walk yet: the admin walk list carries G-MEDIA-01
and G-MEDIA-02 only. The hold is left to expire on its own rather than cancelled, which costs the club
nothing and is what the walk says it does.

## Run 50041987291: the staff half of G-MEDIA-04 is walked

The gap the section above records is closed. `admin_app/integration_test/goals/g_media_04_test.dart` is in
the admin walk list, and run `50041987291` (job "Admin app on the emulator", job id 154266446732, head
`3426ae8`) walked it green: four steps, `flutter drive` exit 0, 4 screenshots, and the job ended
`walks: every admin walk passed (13 of 13)`, which includes G-ADMIN-10 that had gone red in the run before.

From the job log, in order:

- `G-MEDIA-04 account circle before the upload: photo 0, initials 1` - the account circle drew exactly one
  of the two, the initials, on an account with no photo.
- The seam upload ran: `POST /me/avatar/commit` answered 200 OK, and the walk then required the circle to
  draw the photo **and** the initials to be gone. Both held.
- `G-MEDIA-04 users list, unfiltered: 4 of 4 draw initials` - every member card drew exactly one of the two,
  and the fallback is proven on a list that has no photos on it.
- The list searches on submit, so the walk types the player account into the search field and sends
  `TextInputAction.search`; `GET /admin/users?q=...` answered 200 and the walk then required exactly one
  member card, that card drawing `UsersKeys.avatarPhoto(id)` and not `UsersKeys.avatarInitials(id)`.

Screenshots, from `emulator-admin-50041987291-1`:

- `G-MEDIA-04-01-sign-in.png`, `G-MEDIA-04-02-account-circle.png`: the sign-in and the account circle.
- `G-MEDIA-04-03-photo-up-still.png`: the circle after the seam upload.
- `G-MEDIA-04-04-users-list.png`: the users list filtered to the player account.

Looked at, not only named: `G-MEDIA-04-04-users-list.png` shows the search field holding
`staging.player@marmah90.com` and one member card, "Staging Player", with the round gradient picture at the
right of the name and no initials under it. `G-MEDIA-04-02-account-circle.png` shows the account tab with
the circle drawn from the same bundled picture. The picture is a colour gradient because the bundled walk
asset is one; that is the seam's picture, not a person's.

What this run does not prove: the system picker and the cropper, exactly as before - the seam replaces only
the pick, and the sheet and the cropper are still outside the Flutter tree.

## The picker and the cropper on a real device, by him (recorded 21 December 2026)

Every section above ends the same way: the system picker and the cropper sit outside the Flutter tree, so
the walks replace them with a bundled picture, and neither is proven by a walk. That check has now been
made, by Emad, on a real device: he picked a real photo through the system picker and put it through the
crop, and it passed. Recorded here on his word; it is his check, not a run of ours.

What that settles: the one layer no walk in this repository can reach. The pick-and-crop step of
G-MEDIA-03, and the same step in G-MEDIA-04, are proven on a device by the person who owns the product,
and the next reader should not list them as unproven.

What it does not change:

- **The walks still run on the seam, and that stays the automated evidence.** His check is manual and
  will not run again on every push; the seam layer is what a red build can fail on. Neither one replaces
  the other, and this document keeps them apart as before.
- **It is not a per-app claim.** He did not say which app or which surface he used, so this record says
  the pick-and-crop step passed on a device, not that each app was checked separately. If a per-app
  statement is ever needed, that is the sentence to correct, not this one.
- **Where the crop happens is unchanged.** The admin app crops with the system cropper. The player app
  has no crop screen - the pick comes in at full size and the app center-crops to a square before the
  encode (phase E11, `c3f4547`) - so on that screen "cropped" means the app did it, not a cropper the
  person drove.
