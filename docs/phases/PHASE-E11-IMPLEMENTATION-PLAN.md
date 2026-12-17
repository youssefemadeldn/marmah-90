# Phase E11 implementation plan: the downscale contract holds

Written 17 December 2026, before any code, as the development workflow requires. It covers G-MEDIA-11 of
`PHASE-E-GOALS.md`.

## What the goal says

> Steps: upload a 4,000 px photo from a phone.
> Pass: the object in the bucket is 512 px square, WebP, under 120 KB, and carries no EXIF location.

Four conditions on one object in the bucket. Not on what the app shows, and not on what the API reports:
the object. So this goal is proved by fetching the stored file and looking at it, and the plan has to say
where that happens, because a walk on an emulator cannot open the bucket.

## What exists, and what it is worth

`player_app/lib/core/media/downscale.dart` resizes and re-encodes on the device before the upload starts,
with `keepExif: false`, and the admin app has the same seam for the club's pictures. The player's photo
goes through `avatarTarget` (512 x 512, quality 80). Nothing in the API transforms pixels, by design: with
no server-side transforms, what the phone sends is what every screen downloads.

Three of the four conditions are therefore already intended. The fourth is the one that worries me, and
this plan says so before the work rather than after:

**"512 px square" is probably not true today.** `flutter_image_compress` scales by `minWidth`/`minHeight`
keeping the aspect ratio, and "at least" is the word in its own contract. A 4,000 x 3,000 photo with a
512 x 512 target comes out 683 x 512: the long edge is 683, not 512, and the shape is 4:3, not square. The
circle that draws it hides that, because it clips. The bucket does not.

So the work has two halves: prove the four conditions with an object fetched from the bucket, and make the
square true if it is not.

## The fixture

One test picture, `scripts/fixtures/g-media-11-4000.jpg` (staged into the player assets only for the focused walk): 4,000 px on the long edge, 4:3, with a valid
EXIF GPS directory containing a synthetic location. The fixture contains no real location or person. The
input dimensions and the GPS directory must be checked on the fixture itself before the walk.

It is committed as a test asset, not generated at run time: a generated picture could be produced by the
same code that is under test, which is the one thing a fixture must never do.

## The walk

The seam already exists: `--dart-define=WALK_PICKER_ASSET=<asset>` makes the photo flow run on a bundled
picture instead of the system picker, and G-MEDIA-04 already walks that path. G-MEDIA-11 reuses it with the
4,000 px fixture and adds one thing: the committed asset's identity, printed the way the harness prints the
slots it creates, so the check that follows knows exactly which object to fetch.

```
== harness: G-MEDIA-11 committed avatar <asset url>
```

The walk itself asserts what a walk can: the picture went up, the account draws it. It does not assert
dimensions, because the app cannot see the bucket and an app that reported its own output would be marking
its own homework.

## The check, and where it runs

`scripts/check-media-object.py` (Python standard library only, because the runner has no image tools):
fetch the URL the walk printed, then answer four questions from the bytes.

| Condition | How it is answered |
| --- | --- |
| WebP | the `RIFF....WEBP` header |
| 512 px square | the canvas size in the `VP8X` chunk (or `VP8 ` / `VP8L` when there is no extended header) |
| under 120 KB | the byte count of the object, strictly under 120,000 bytes |
| no EXIF location | no EXIF or XMP metadata chunk or corresponding WebP flags; no byte substring heuristic |

It exits non-zero and names the condition that failed. The dedicated `player-g-media-11` workflow runs it after a successful device walk. Missing or
ambiguous upload evidence, a fetch failure, or bytes that break the contract fail the check. A fetch failure
is recorded separately from a failed byte check.

This is the part of the goal no walk can prove, so it is not dressed up as a walk. It is a check on the
bucket, and the walk document says which half came from where.

## If the square is not square

The fix is in the app, not in the API and not in the cap: crop to a square before the encode, then scale to
512. `downscaleBytesToWebp` gets a crop step, and the target gains nothing new - a square target that is
actually honoured. The same seam serves the club's logo and cover, so the cover keeps its 16:9 target and
only the square surfaces crop.

If the 120 KB ceiling turns out to be the binding constraint at quality 80 on a busy photo, the answer is a
lower quality for the avatar surface, not a larger cap: the cap is his number and this phase does not move
it.

## What this phase does not do

No server-side transform, no new cap, no change to a status or to the takedown, nothing on production. A
club with no pictures looks exactly as it does today.
