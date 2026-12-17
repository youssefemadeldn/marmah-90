# Phase E7 implementation plan: the refusals

Written 17 December 2026, before any code, as the development workflow requires. It covers G-MEDIA-05,
G-MEDIA-06, G-MEDIA-07 and G-MEDIA-08 of `PHASE-E-GOALS.md`: four refusals that must hold, each with the
code the goal names and no state changed behind them.

## What exists already, so this plan does not rebuild it

The rules are written and live on staging. `MediaService` refuses at presign and at commit:

| Rule | Where | Code and status |
| --- | --- | --- |
| a key under another club's prefix | `CommitAsync`, prefix per surface and owner | `MEDIA_KEY_NOT_OWNED`, 403 |
| a key under another person's prefix | `CommitAsync`, same check with the token's user id | `MEDIA_KEY_NOT_OWNED`, 403 |
| bytes that are not a picture | `CommitAsync`, magic number, object deleted | `MEDIA_UNSUPPORTED_TYPE`, 422 |
| over the surface's cap | `PresignAsync` and `CommitAsync` | `MEDIA_TOO_LARGE`, 422 |
| the twelfth gallery picture, 80 MB a club | `PresignAsync` | `MEDIA_QUOTA_EXCEEDED`, 422 |
| the twenty-first upload in an hour | `PresignAsync`, rows by actor in the last hour | `MEDIA_RATE_LIMITED`, 429 |

`MediaServiceTests` pins most of them already: another club's key, bytes that are not a picture with the
object removed, the cap at presign, the thirteenth gallery picture.

The routes are the second half of G-MEDIA-06: every media route on the player and club surfaces is
`/me/avatar/...` or takes the club from the token, and there is no route that accepts a target user id. That
is a property of the route table, not of a handler, and nothing pins it today.

## What this phase adds

**1. The refusal reaches the screen in the app's language.** Both apps already have one mapper,
`failureToMessage`, and for a 422 it shows the server's own message, so a refusal does reach the screen
today. The gap is the words: `MediaService`'s messages are English, and both apps are Arabic-first, so an
Arabic screen answers an Arabic-speaking admin with "That is 20 uploads in the last hour. Try again later."
Each app's mapper gains the four media codes - `MEDIA_TOO_LARGE`, `MEDIA_QUOTA_EXCEEDED`,
`MEDIA_RATE_LIMITED`, `MEDIA_UNSUPPORTED_TYPE` (and `MEDIA_KEY_NOT_OWNED`, which a person should never see) -
so the sentence comes from the app in both languages and does not depend on the server's English. The code
wins over the server's message only for these five; everything else keeps the server's words, because the
server's message is often the only place a specific refusal is explained. No new screen and no new key: the
existing error line carries the words.

**2. A test that pins the route table.** A test walks the API's route table and fails if any route on a
media surface takes a user id, so "there is no route that sets someone else's photo" is checked rather than
remembered.

**3. Walk 005, the refusals, against staging.** A document with the evidence for each goal, gathered by
driving the real routes with real tokens - the same shape as walk 002's data layer, because these goals are
about what the server does, not what a screen draws:

- **G-MEDIA-05:** with the staging club admin's token, presign a logo, then commit a key under another
  club's prefix (the prefix carries a club id, and a club id is public on the marketplace). Expect 403
  `MEDIA_KEY_NOT_OWNED`, no `MediaAssets` row for that key, and the other club's `LogoUrl` unchanged.
- **G-MEDIA-06:** with the staging player's token, commit a key under another player's prefix. Expect 403
  `MEDIA_KEY_NOT_OWNED`, no row, the other account's `AvatarUrl` unchanged. Then the route-table test above
  is what says no endpoint could have been used instead.
- **G-MEDIA-07:** presign claiming `image/png`, upload an HTML payload to the signed URL, commit. Expect 422
  `MEDIA_UNSUPPORTED_TYPE`, the object gone from the bucket (its public URL answers 404), and `Clubs.LogoUrl`
  unchanged.
- **G-MEDIA-08:** presign a 5 MB logo, a 17 MB cover and a 9 MB photo. Expect 422 `MEDIA_TOO_LARGE` for each,
  and nothing written. Then the rate limit: a throwaway player account the walk registers for itself makes
  twenty small uploads and the twenty-first presign is refused with 429 `MEDIA_RATE_LIMITED`. Twenty real
  uploads is the honest way to reach the limit, because the limit counts rows and not requests; the account
  is the walk's own, so nothing else is throttled, and the document says the account is left at its limit
  for the hour.

**4. Tests for the two codes nothing pins yet:** the rate limit's 429 at the boundary (the twentieth passes,
the twenty-first does not), and the cap for each of the four surfaces rather than one.

## What the walks can and cannot do

The refusals are the server's answers, so walk 005 is an API walk and says so. The one screen half is the
mapper: a walk step that makes the admin app attempt an over-cap upload and reads the sentence it draws,
using the same seam the other media walks use for the pick. If that cannot be made to draw without a real
oversized file in the bundle, the document says the screen half is unwalked rather than calling the API the
screen.

## What this phase does not do

G-MEDIA-10, reporting a photo, and G-MEDIA-11, the downscale contract, are the phase after this one. Nothing
here changes a cap, a key prefix or a status value: the numbers stay the ones he set, and the point of the
phase is that they hold.
