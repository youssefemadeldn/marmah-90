# Phase E6 implementation plan: a super admin takes a picture down

Written 16 December 2026, before any code, as the development workflow requires. It covers G-MEDIA-09 of
`PHASE-E-GOALS.md`: a super admin removes a club's cover in the portal, and it stops rendering in both apps
on the next fetch.

## What the goal says, and what it asks of the system

> Start: a club with a logo, a cover and a gallery.
> Steps: in the portal, remove the cover.
> Pass: the cover stops rendering in both apps on the next fetch, the row is `Removed`, the object is still
> in the bucket for the grace period, and an audit row records who removed it.

Four facts, four pieces of work: the route, the pointer, the row, the audit. The apps need nothing new -
both already draw the cover only when the payload carries one, and the payload is resolved at read.

## Backend

**One route**, on the super-admin surface, beside the club edit that already exists:

| Route | Does |
| --- | --- |
| `GET /super-admin/clubs/{clubId}/media` | the club's pictures with their state: cover, gallery, logo, each with `id`, `surface`, `status`, `inUse`, `url` |
| `DELETE /super-admin/clubs/{clubId}/media/{assetId}` | takes one picture down |

The route takes the asset id, not a surface name, because a gallery has many and a surface name would be
ambiguous the moment a club holds two pictures of the same kind. It resolves the asset, refuses when the
asset does not belong to the club in the route (the tenancy rule, applied to a platform route), and:

- sets `MediaAssets.Status = Removed`, `RemovedAt`, `RemovedByUserId`;
- clears the owning pointer: `Clubs.CoverUrl`, `Clubs.LogoUrl`, or the row's place in the gallery;
- writes an audit row naming the actor and the asset key;
- leaves the object in the bucket.

**The grace period.** A picture taken down is not deleted from the bucket. `MediaAssets.RemovedAt` starts the
clock, and a background job deletes the object after 30 days. That job is part of this phase and is the
reason a takedown is reversible by an admin within the window: the row can be set back to `Active` and the
object is still there.

**Refusals**: `404` for an asset that is not this club's or not found; `409` for an asset already `Removed`;
`403` for a club admin who reaches the platform route (the policy already refuses that).

**`inUse` is read from the pointer, never from `Status`.** `Active` means the object exists and nobody removed
it; it does not mean the club draws it, because a picture that was replaced keeps its row and stays `Active` -
the row is the record of what a picture replaced. The staging club had three `Active` logos after three uploads
(run 49897091154), all equally present to a reader that filtered on status. So the list answers "is this drawn"
from `Clubs.LogoUrl`, `Clubs.CoverUrl` or, for the gallery, from the row being `Active`, and compares on the key
at the end of the URL so a change of public base cannot break it. Every reader after this one does the same,
and the walks assert on the drawn screen and the pointer, never on a count of `Active` rows.

## The portal

The club detail screen gains a pictures section: the cover, the gallery and the logo as they are, each with
the state and a remove control, and a confirmation that names the picture and says it stops rendering
immediately and is deleted after 30 days. Arabic first, English too, in the portal's own design system.

## Tests

- `SuperAdminMediaTests`: removing a cover clears `Clubs.CoverUrl`, sets the row `Removed`, writes the audit
  row, and leaves the object (the store's fake records no delete); a second removal is `409`; another club's
  asset is `404`; a club admin's token is refused by the policy.
- `MediaUrlResolver` already returns null for a cleared pointer, so the payloads need no change; one test
  pins that a club with a removed cover answers `coverUrl: null` on the public card.
- The grace-period job: a row removed 31 days ago is deleted from the store, a row removed yesterday is not.

## The walks, and the portal step

G-MEDIA-09 says the cover stops rendering **in both apps**. Both apps have an emulator harness, so both are
walked; the portal is the one part without a harness, and it is driven in a browser rather than replaced by
an API call.

**Two walks per app, and one ordering rule.** Each app gets a pair:

- `g_media_09_present` - the club card (player app) or the cover block (admin app) draws the cover. The
  assertion is the picture itself: a key on the drawn image, not a placeholder.
- `g_media_09_absent` - the same screen, after the takedown, draws no cover at all, and the club with no
  pictures looks exactly as it does today.

The pair is ordered by the takedown, not by the run: the present walks run against a board where the cover
is set, the takedown happens in the portal, and the absent walks run after it. `scripts/walk-list.sh` gains
a `media-takedown-before` and a `media-takedown-after` group so the ordering is a property of the workflow
rather than of a person remembering, and the workflow gains the step between them that drives the portal.

**The portal step.** The portal is an Angular app on staging with a real sign-in, and there is a cloud
browser available, so the takedown is driven the way a person does it: sign in as the staging super admin,
open the club, find the picture, press remove, confirm, and see the section redraw without it. That browser
session is the portal's layer. If the browser route is blocked - a sign-in that cannot be completed, a
portal that will not load - the phase stops there and says which step is unwalked and why, rather than
calling an API request the portal.

**What the walks assert, and what they do not.** They assert that each app stops drawing the cover after
the takedown. They do not assert the thirty-day deletion, which is a job and is tested as one, and they do
not assert the audit row, which is the API test.

## Tests

- `SuperAdminMediaTests`: removing a cover clears `Clubs.CoverUrl`, sets the row `Removed`, writes the audit
  row, and leaves the object (the store's fake records no delete); a second removal is `409`; another club's
  asset is `404`; a club admin's token is refused by the policy.
- `MediaUrlResolver` already returns null for a cleared pointer, so the payloads need no change; one test
  pins that a club with a removed cover answers `coverUrl: null` on the public card.
- The grace-period job: a row removed 31 days ago is deleted from the store, a row removed yesterday is not.
- The portal component test: the pictures section redraws without the removed picture.

## What this phase does not do

Reporting a picture (G-MEDIA-10), the downscale contract (G-MEDIA-11) and the refusals (G-MEDIA-05 to 08)
are the phases after this one. Nothing here touches production.
