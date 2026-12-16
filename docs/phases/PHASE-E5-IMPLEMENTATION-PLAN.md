# Phase E5 implementation plan: the cover and the gallery

Written 16 December 2026, before any code, as the development workflow requires. It covers G-MEDIA-02 of
`PHASE-E-GOALS.md` only: a club admin uploads a cover and three gallery images, and the cap holds.

## What exists already, so this plan does not rebuild it

The storage half is done and live on staging. `MediaService` already takes a surface, and three of the four
surfaces it knows are club surfaces: `ClubCover` and `ClubGallery` sit beside `ClubLogo` in
`MediaSurface`, with their caps, their key prefixes and their quota checks already written:

- logo 4 MB, cover and gallery image 16 MB, a person's photo 8 MB;
- 12 gallery images per club, 80 MB per club, 20 uploads an hour.

`MediaAssets` already carries `Surface`, `Key`, `SortOrder`, `Status`, `Bytes`, `ContentType`, the owner and
the uploader. There is nothing to add to the table for the gallery.

What is missing is the pointer for the cover, the routes, the screens, and the reads that hand a cover and
a gallery to a client.

## Backend

**One column.** `Clubs.CoverUrl`, nullable, the same shape as `Clubs.LogoUrl`, with the migration that adds
it. The gallery needs no column: the rows in `MediaAssets` are the gallery, ordered by `SortOrder`, and the
pointer the apps read is a list built from them.

**Routes**, beside the logo's, same shape and same refusals:

| Route | Does |
| --- | --- |
| `POST /admin/club/cover/presign` | ticket for a cover, capped at 16 MB |
| `POST /admin/club/cover/commit` | checks the bytes landed, writes `Clubs.CoverUrl`, records the `MediaAssets` row |
| `DELETE /admin/club/cover` | clears the pointer, marks the row `Removed` |
| `POST /admin/club/gallery/presign` | ticket for one gallery image, capped at 16 MB, refuses the thirteenth |
| `POST /admin/club/gallery/commit` | writes the row with the next `SortOrder` |
| `DELETE /admin/club/gallery/{id}` | removes one image |
| `PUT /admin/club/gallery/order` | the order the admin dragged |

**Reads.** `ClubProfileDto` (the admin's own club) gains `CoverUrl` and `GalleryImages` (id, url, order).
The player's club card gains `CoverUrl` only if a screen draws it, and that is a decision inside this phase,
not a later one: if nothing draws it, the field does not go into the frozen public shape.

Every URL these return goes through `MediaUrlResolver`, the same as the logo and the photo.

**Refusals, and the codes already written:** `MEDIA_TOO_LARGE` (422), `MEDIA_QUOTA_EXCEEDED` (422) for the
thirteenth image and for the club's 80 MB, `MEDIA_RATE_LIMITED` (429) for the twenty-first upload in an
hour, `MEDIA_KEY_NOT_OWNED` (403), `MEDIA_UNSUPPORTED_TYPE` (422). A refusal counts only when it is shown
in the UI and forced through the API, both.

## The admin app

The club screen gains two blocks under the logo, both using the picker seam the logo already has
(`WALK_PICKER_ASSET`), so the walks can drive them without the system picker:

- **Cover**: one wide picture, upload and remove, a progress bar, retry on failure.
- **Gallery**: a grid of the images in order, an add tile, a remove on each, and the count the goal names,
  "3 of 12", drawn from the server's answer rather than from a local counter.

Keys to add in `admin_app/lib/core/keys.dart`, in `ClubMediaKeys`, in the same commit as the widgets that
carry them (the keys guard fails otherwise): `coverUploadButton`, `coverRemoveButton`, `coverProgress`,
`galleryAddButton`, `galleryCount`, `galleryTile`, `galleryRemoveButton`.

## Tests

- `MediaServiceTests`: a cover commit writes the pointer; the thirteenth gallery image is refused with
  `MEDIA_QUOTA_EXCEEDED`; a 17 MB cover is refused with `MEDIA_TOO_LARGE`; the club total holds at 80 MB;
  a gallery key belonging to another club is refused with `MEDIA_KEY_NOT_OWNED`; a removed image stops
  being served in the list.
- The keys guard, for the seven new keys.
- `ApiShapeTests`: the public shape changes only if the player card actually draws a cover. If it does, the
  fixture is regenerated with `CAPTURE_API_SHAPE=1` and the diff inspected field by field, the same
  deliberate act as `bookedByAvatarUrl`, never a loosened guard.

## The walk

`G-MEDIA-02` in `admin_app/integration_test/goals/g_media_02_test.dart`, registered in
`scripts/walk-list.sh`, written in the same two layers as the logo walk:

- the screen layer: the cover block and the gallery grid are on the club screen, the add tile opens the
  picker sheet, the count reads what the server says;
- the upload layer, on a seam build: a cover and three gallery images go up and are drawn, the add tile is
  refused at the cap, and the count reads "12 of 12" before the refusal.

The walk carries three distinct bundled pictures, one per add, because the key carries the hash of the bytes
and the same file twice would be the same object and the same row. Three adds are therefore three objects,
and the walk asserts the count rose by three and the grid drew three more tiles.

The thirteenth-image refusal is asserted in the walk only if the run's own uploads reach it; otherwise the
walk says it stopped at three and the cap is proven by the API test and by the UI refusing at the cap. It
does not claim what it did not do.

## Rollback

The column is additive and nullable, the routes are new, and nothing existing changes shape. Rolling back
is the migration down plus the app build that came before; no stored picture is lost, because the objects
and their `MediaAssets` rows stay, and only the pointer is dropped.

## What this phase does not do

Takedown from the portal (G-MEDIA-09), reporting (G-MEDIA-10) and the downscale contract (G-MEDIA-11) are
the phases after this one, in that order. Nothing here touches production.
