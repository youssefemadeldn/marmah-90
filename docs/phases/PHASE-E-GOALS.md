# Phase E goals: what a real user must be able to do

Written 16 December 2026 for approval before any result is judged against it. Every goal is a start
state, the steps a user takes, and the result that counts as a pass. Keys are named from the keys files
in `player_app/lib/core/keys.dart` and `admin_app/lib/core/keys.dart`; a key that does not exist yet is
listed as to-add in `PHASE-E2-IMPLEMENTATION-PLAN.md` and is a prerequisite gap, not something a walk
works around.

Money rules: none. Nothing in this phase takes a payment, sets a price or spends a credit.

## G-MEDIA-01 A club admin sets the club's logo from the admin app

Start: a club admin signed in on the admin app, for a club with no logo.
Steps: open the club screen, choose Upload logo, pick from the library, crop square, wait for the
progress to finish.
Pass: the header shows the new picture without a reload; the marketplace card shows the same picture to a
player; `Clubs.LogoUrl` is the bucket URL. Keys: `admin.logoUploadButton`, `admin.logoPickLibrary`,
`admin.logoProgress`.

## G-MEDIA-02 A club admin sets a cover and gallery images, and the cap holds

Start: a club admin signed in, club with no cover and no gallery.
Steps: upload a cover, then three gallery images, then try a thirteenth.
Pass: the cover and the three images are drawn in the app; the thirteenth is refused by the UI and, if
forced through the API, by the server with `MEDIA_QUOTA_EXCEEDED`. Keys: `admin.coverUploadButton`,
`admin.galleryAddButton`, `admin.galleryCount`.

## G-MEDIA-03 A player sets their own photo, and other players see it

Start: a player signed in, no photo.
Steps: open the profile, choose the photo, pick, crop, wait.
Pass: the profile shows the photo with initials no longer drawn; a second player looking at the same
club's board sees the photo on the booked slot. Keys: `player.profileAvatar`,
`player.profileAvatarPick`, `player.boardPlayerAvatar`.

## G-MEDIA-04 A staff account sets its own photo

Start: a club admin signed in, account screen showing initials.
Steps: open the account screen, choose the photo, pick, crop.
Pass: the account screen and the users list draw the photo, initials where there is none. Keys:
`admin.avatarUploadButton`.

## G-MEDIA-05 Refusal: a club cannot write another club's picture

Steps: with club A's admin token, presign, then commit a key under club B's prefix.
Pass: 403 `MEDIA_KEY_NOT_OWNED`, no row written, club B unchanged.

## G-MEDIA-06 Refusal: nobody can set another account's photo

Steps: with player A's token, try to commit a key under player B's prefix. There is no route that takes
a user id; confirm that too.
Pass: 403 `MEDIA_KEY_NOT_OWNED`; no endpoint accepts a target user id.

## G-MEDIA-07 Refusal: a file that is not a picture never becomes a logo

Steps: presign claiming `image/png`, upload an HTML or SVG payload, commit.
Pass: 422 `MEDIA_UNSUPPORTED_TYPE`, the object is deleted from the bucket, `Clubs.LogoUrl` unchanged.

## G-MEDIA-08 Refusal: the caps hold

Steps: presign a 5 MB logo, a 17 MB cover, a 9 MB photo; make 21 uploads in an hour.
Pass: 422 `MEDIA_TOO_LARGE` for the first three, 429 `MEDIA_RATE_LIMITED` for the twenty-first.

## G-MEDIA-09 A super admin takes a picture down

Start: a club with a logo, a cover and a gallery.
Steps: in the portal, remove the cover.
Pass: the cover stops rendering in both apps on the next fetch, the row is `Removed`, the object is
still in the bucket for the grace period, and an audit row records who removed it.

## G-MEDIA-10 A player reports a photo and it hides for them

Start: a board card showing another player's photo.
Steps: report the photo.
Pass: the photo is hidden for the reporter immediately and the report is recorded for review.

## G-MEDIA-11 The downscale contract holds

Steps: upload a 4,000 px photo from a phone.
Pass: the object in the bucket is 512 px square, WebP, under 120 KB, and carries no EXIF location.

## What must not change

No screen outside the media surfaces changes shape. A club with no pictures looks exactly as it does
today. Nothing in this phase touches production.
