# Phase E3: the club logo screen in the admin app

Written 16 December 2026, before any E3 screen code, as the workflow requires. The design is v3, section
2 (S1) and 5.2. This plan covers the first upload surface in either Flutter app.

## What E3 delivers

A club admin sets their own club's logo from the admin app: pick from the library or the camera, crop
square, see real progress, retry on failure, and the header shows the new picture without a reload. The
upload goes straight to the bucket on a presigned URL; the API commits it and checks the bytes.

Out of scope: the cover and the gallery (E5), the player and staff photos (E4), and the report and
takedown surfaces (E6).

## What already exists, and what 9c7f366 got right

Commit `9c7f366` on `phase-e3/admin-logo` adds `admin_app/lib/core/media/downscale.dart` (the upload
contract as code: 512 px square for a logo, quality 82, WebP, EXIF dropped by the re-encode) and
`admin_app/lib/core/media/media_api.dart` (the presign and commit calls, and the upload to the signed URL
on its own Dio instance so the bucket never receives the app's bearer token).

This plan keeps both. One thing changes: `media_api.dart` currently returns `Either<Failure, T>` through
`ApiManager`, which is right, but it also carries an avatar pair of calls that belongs to E4. Those stay
in the file because they are the same client, and E4 adds their screens; nothing calls them until then,
and no test depends on them.

## The screen

Placement: the Account tab, above the existing tiles, as a "Club" block. Reasons: the club's identity is
what that tab is about, the header already draws the logo from the same `ClubSummary`, and it avoids
adding a sixth tab or a new route. The club screen itself (`/admin/club`) is a GET only in this app today.

Files:

| File | What it does |
| --- | --- |
| `lib/features/club/presentation/widgets/club_logo_block.dart` (new) | draws the current logo or the brand tile, the Upload button, the pick sheet (camera / library), the crop step, the progress bar and the retry state; calls the media client; refreshes the header on success |
| `lib/features/auth/presentation/pages/account_screen.dart` | includes the block at the top of the list |
| `lib/core/media/media_upload_controller.dart` (new) | the flow in one place: pick, crop, downscale, hash, presign, put, commit, and the states `idle, picking, uploading(progress), failed(message), done` |
| `lib/core/keys.dart` | `ClubMediaKeys`: `logoUploadButton`, `logoPickCamera`, `logoPickLibrary`, `logoProgress`, `logoRetry`, all listed in `all` |
| `android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist` | the photo library and camera permission strings, which neither app has today |

Packages, already added in `9c7f366`: `image_picker`, `image_cropper`, `flutter_image_compress`,
`crypto`.

## The flow, exactly

1. Tap Upload. A sheet offers Camera and Library, both keyed.
2. Pick. `image_picker` returns a file; a cancelled pick returns to idle with nothing changed.
3. Crop. `image_cropper` with a square aspect, no rotation UI, 512 px output.
4. Downscale. `downscaleToWebp(path, clubLogoTarget)`; the bytes are the picture from here on.
5. Hash and presign. `sha256` of the bytes, then `POST /admin/club/logo/presign`.
6. Upload. `PUT` to the signed URL with `onSendProgress` driving the bar.
7. Commit. `POST /admin/club/logo/commit`. On success the block draws the returned URL and the shell
   refreshes `ClubSummary`.
8. Failure at any step: the old picture stays, the message says what to do, and Retry repeats from the
   step that failed without re-picking. A presign refusal (type, size, rate, quota) shows the server's
   message, because those are the messages a club admin will actually meet.

## Tests, written with the code

- `admin_app/test/widget_keys_test.dart`: the guard gains the club logo block with fakes for the media
  controller, asserting the five `ClubMediaKeys` are on the widget. A declared key without its widget
  fails here, which is why the keys and the widget ship in one commit.
- `admin_app/test/features/club/club_logo_block_test.dart` (new): the controller's states, with a fake
  media client: idle to uploading with progress to done; a presign refusal surfaces the server message
  and keeps the old logo; retry after a failed PUT reuses the same picked bytes and does not re-crop.

## Verification on staging, in the user-goal-tests form

Goals for this phase are G-MEDIA-01 and G-MEDIA-05 in `PHASE-E-GOALS.md`, plus the new
G-MEDIA-12 (the admin app refuses a picture that is not an image before it uploads anything). The walk
runs through the admin app on a device or emulator (the emulator-goal-walks workflow), across roles: the
club admin uploads, a player sees the new logo in the marketplace, and the super admin sees it in the
portal. Five layers per goal: reached through the screen, screen health (no console errors, no failed
calls, no raw keys, no mixed languages), numbers against the approved answer key (none in this phase, and
that is recorded rather than skipped silently), the database read back, and the other roles seeing it.

Evidence lands in `docs/user-goal-tests/002-2026-12-16-phase-e3-admin-logo/`.

## Rollback

The screen is additive: the previous build has no block and the app behaves as it does today. Server side
nothing changes in E3. If the picker packages cause trouble on a device, the block can be hidden behind a
build flag while the rest of the phase stays.
