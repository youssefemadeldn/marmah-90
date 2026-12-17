# User-goal walk 005: phase E7, the refusals

Run on 17 December 2026 against staging, at `74bfe99`. This walk covers G-MEDIA-05 to G-MEDIA-08 of
`PHASE-E-GOALS.md`. These are the server's answers, so this is an API walk and says so: every line below is a
real request with a real token, and the script that made them is `scripts/walk-refusals.sh`, so the evidence
can be reproduced rather than trusted.

## What each goal asks, and what answered it

| Goal | What the goal asks | What the run saw |
| --- | --- | --- |
| G-MEDIA-05 | with club A's admin token, commit a key under club B's prefix: 403 `MEDIA_KEY_NOT_OWNED`, no row, club B unchanged | 403 `MEDIA_KEY_NOT_OWNED`; the other club's `logoUrl` was null before and after |
| G-MEDIA-06 | with player A's token, commit a key under player B's prefix: 403 `MEDIA_KEY_NOT_OWNED`; no endpoint accepts a target user id | 403 `MEDIA_KEY_NOT_OWNED`; the route table is pinned by `MediaRouteShapeTests` |
| G-MEDIA-07 | presign claiming `image/png`, upload HTML, commit: 422 `MEDIA_UNSUPPORTED_TYPE`, object deleted, `Clubs.LogoUrl` unchanged | 422 `MEDIA_UNSUPPORTED_TYPE`, and the object's public URL answered 404 afterwards |
| G-MEDIA-08 | presign 5 MB logo, 17 MB cover, 9 MB photo: 422 `MEDIA_TOO_LARGE`; the twenty-first upload in an hour: 429 `MEDIA_RATE_LIMITED` | 422 `MEDIA_TOO_LARGE` for all three; the twenty-first upload was refused with 429 `MEDIA_RATE_LIMITED` |

## The run, line for line

```
== G-MEDIA-05: a club cannot write another club's picture
PASS  another club's prefix is refused: 403 MEDIA_KEY_NOT_OWNED
PASS  the other club is unchanged: logoUrl null

== G-MEDIA-06: nobody can set another account's photo
PASS  another person's prefix is refused: 403 MEDIA_KEY_NOT_OWNED

== G-MEDIA-07: a file that is not a picture never becomes a logo
PASS  bytes that are not a picture are refused at commit (upload answered 200): 422 MEDIA_UNSUPPORTED_TYPE
PASS  the object was deleted from the bucket: its public URL answers 404

== G-MEDIA-08: the caps hold
PASS  a 5 MB logo over its cap is refused: 422 MEDIA_TOO_LARGE
PASS  a 17 MB cover over its cap is refused: 422 MEDIA_TOO_LARGE
PASS  a 9 MB photo over its cap is refused: 422 MEDIA_TOO_LARGE

== G-MEDIA-08: the twenty-first upload in an hour
PASS  the twenty-first upload in an hour is refused: 429 MEDIA_RATE_LIMITED
      the throwaway account walk-refusals-1797516397@example.test is left at its limit for the hour

all refusal steps passed
```

## What the rate-limit step costs, and what it leaves behind

The limit counts rows, not requests: `PresignAsync` counts the caller's `MediaAssets` rows from the last
hour, so there is no way to reach it without writing twenty pictures. The step registers its own throwaway
player (`walk-refusals-<stamp>@example.test`), makes twenty real uploads of a one-pixel PNG, and the
twenty-first presign is refused. That account is left at its limit for the hour; nothing else is, because
the limit is per actor. The step is opt-in (`--rate-limit`) for that reason.

## The screen half

The refusal reaching the screen is the app's, not the server's, and it is covered by the mapper and its
tests rather than by a walk: both apps' `failureToMessage` answers the five media codes in the app's own
words in both languages (`admin_app/test/core/failure_messages_test.dart`,
`player_app/test/core/failure_messages_test.dart`). A walk step that forced an over-cap upload through the
real UI would need an oversized file in the bundle for a sentence the mapper already pins, so it is not
walked and this document says so rather than calling the API the screen.

## What this walk does not prove

It does not prove the system picker, the cropper or any screen: those are walks 002 to 004. It does not
prove the caps are enforced anywhere but the server, because they are the server's. And it does not prove
the twenty-first upload is refused *for a person*, only for the throwaway account it registered - the
sentence a person would read is the mapper's, which is tested separately.
