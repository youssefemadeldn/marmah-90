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

To be written when the two dispatches and the portal step have run.
