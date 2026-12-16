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
| `GET /super-admin/clubs/{clubId}/media` | the club's pictures with their state: cover, gallery, logo, each with `id`, `surface`, `status`, `url` |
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

## The walk

The portal has no emulator harness, so G-MEDIA-09 is walked in two layers rather than one:

- **The portal layer**: an Angular component test that removes a picture and asserts the section redraws
  without it, and a Cypress-style end-to-end run against staging if the portal's CI already has one. If it
  does not, this phase does not invent one; the component test plus the API test is what is claimed.
- **The apps layer**: the existing player and admin walks already draw a cover only when the payload carries
  one, so the honest check is a `curl` against staging before and after the takedown, recorded in the walk
  document with both payloads. That is evidence, and it is labelled as a payload check rather than a walk.

## What this phase does not do

Reporting a picture (G-MEDIA-10), the downscale contract (G-MEDIA-11) and the refusals (G-MEDIA-05 to 08)
are the phases after this one. Nothing here touches production.
