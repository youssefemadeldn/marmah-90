# Phase E8 implementation plan: reporting a photo

Written 17 December 2026, before any code, as the development workflow requires. It covers G-MEDIA-10 of
`PHASE-E-GOALS.md`: a player reports another player's photo on a board card, the photo stops being drawn for
that player immediately, and the report is recorded for review.

## What the goal says

> Start: a board card showing another player's photo.
> Steps: report the photo.
> Pass: the photo is hidden for the reporter immediately and the report is recorded for review.

Two facts: hidden **for the reporter** (not for everyone), and recorded. Nothing here takes a picture down
for the world - that is the super admin's takedown, G-MEDIA-09, and this phase does not touch it.

## What exists already, so this plan does not rebuild it

- The picture on a board card is `SlotProfileDto.BookedByAvatarUrl`, resolved in `SlotMapper.ToProfile` from
  the booked user's `AppUser.AvatarUrl` through `MediaUrlResolver`.
- Every picture a person uploads has a row in `MediaAssets` with `OwnerType`, `OwnerId` and `Key`, so a
  report can name the asset rather than a URL, and a change of public base cannot break it.
- The takedown, the status enum and the "in use comes from the pointer" rule are done; a report is a
  different question and gets its own table rather than a fourth meaning for `MediaStatus`.

## Backend

**One table, `MediaReports`**: `Id`, `MediaAssetId`, `ReporterUserId`, `ReportedUserId`, `SlotId` (the card
it was reported from, so a reviewer can see the context), `Reason` (an enum: `NotThem`, `Inappropriate`,
`Other`), `Note` (optional, short), `CreatedAt`, and `ReviewedAt`/`ReviewedByUserId`/`Outcome` left null for
the review to fill. Unique on (`MediaAssetId`, `ReporterUserId`): a second report of the same picture by the
same person is the same report, not a second one, and the API answers 200 with the existing row rather than
409, because a person tapping twice has not done anything wrong.

**Hiding it for the reporter, at read.** `SlotMapper.ToProfile` already takes the booking; it gains the
viewer's id and the set of asset ids that viewer has reported, and answers `BookedByAvatarUrl: null` when the
booked user's avatar is in that set. The set is read once per payload build, not once per slot: the
repository gets `ReportedAssetIdsFor(Guid userId, IEnumerable<Guid> assetIds)`, and the slot list passes the
page's asset ids in one call.

**One route**, on the player surface, beside the existing `/slots`:

| Route | Does |
| --- | --- |
| `POST /media/reports` | body `{ mediaAssetId, reason, note?, slotId? }`; 200 with the report; 404 when the asset is not a person's photo; 422 when the reason is missing or the note is over its length |

The reporter comes from the token, never the body. Reporting a picture that is not a `UserAvatar` is 404, so
the route cannot be used to hide a club's logo.

**For review**, one super-admin read so the record is actually readable rather than written into a table
nobody opens: `GET /super-admin/media/reports?status=open` returns the open reports with the picture, the
reporter, the reported account and the slot. Deciding an outcome is the next phase's work; this phase's job
is that the record exists and can be read.

## The player app

A long-press on the board card's avatar opens a small sheet: the three reasons and an optional note, then
Report. Keys: `BoardKeys.playerAvatarReport` (the long-press target), `ReportKeys.sheet`, `ReportKeys.reason`
(one per reason), `ReportKeys.note`, `ReportKeys.submit`, `ReportKeys.cancel`. After a report the card
redraws without the picture, from the same fetch the screen already makes - no optimistic hide, because an
optimistic hide would prove nothing about the server.

Arabic first, English too, in the app's own strings.

## Tests

- `MediaReportTests`: a report hides the picture for the reporter and only for them - the same slot payload
  for a second viewer still carries the URL; the row names asset, reporter, reported user and slot; a second
  report by the same reporter is one row; a club logo is 404; a missing reason is 422.
- `SlotMapperTests`: the mapper answers a null avatar for a reported asset and the URL for everyone else, so
  the rule is pinned where it is applied and not only at the route.
- The super-admin list returns the open reports with the picture and the two accounts.

## The walk, and what it can and cannot prove

Two accounts on one club, the first with a photo on a booked slot - the shape walk 002 already builds:

1. the second account sees the photo on the booked slot (`G-MEDIA-10-01-photo-drawn.png`);
2. it long-presses the avatar, picks a reason, submits;
3. the same card draws no picture afterwards, and the card is otherwise unchanged
   (`G-MEDIA-10-03-photo-gone.png`);
4. the first account still sees its own photo on the same card (`G-MEDIA-10-04-still-there.png`), which is
   the half that says the hide was per reporter and not a takedown.

The walk asserts the drawn screen, not the table; the table is the API test. It does not prove what a
reviewer does with a report, because this phase does not give them a decision to make.

## What this phase does not do

G-MEDIA-11, the downscale contract, is the phase after this one. Nothing here changes a cap, a status value
or the takedown, and nothing in it touches production.

## Amendment, 17 December 2026, after the backend was written

Two things the plan did not say, found while wiring the app to it. Both are recorded here rather than
quietly done.

**1. The board had to name the picture.** The plan said a report names the asset, but the card carried only
the URL, so the app had nothing to send. `SlotProfileDto` gains `BookedByAvatarAssetId` (nullable), filled
from the asset row behind the pointer on the account, and withheld together with the URL: a card drawing no
picture names none. It is additive - no field changed meaning and no consumer breaks - and it moved the
`slots` shape fixture by exactly that one null field, which was re-captured and checked entry by entry. The
shape guard is therefore weaker for `/slots` than its own comment claims: it now says "unchanged since this
commit", not "unchanged since phase B". Said plainly instead of left to be discovered.

**2. The club route did not pass the viewer.** The player app reads its board from
`GET /clubs/{clubId}/slots`, and that route called `GetSlotsAsync(date)` with no caller, so the hide written
in the first pass would never have fired on the screen the goal is about. It now passes the caller, and
`MediaReportBoardTests` pins it over HTTP: the reporter's payload loses the picture, the owner's keeps it,
and the legacy `/slots` route hides it too. A unit test of the service could not have caught this, which is
why the guard is an HTTP test on the route itself.
