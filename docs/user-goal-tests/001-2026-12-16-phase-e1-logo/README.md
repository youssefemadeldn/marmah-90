# User-goal walk 001: phase E1, the club logo in a bucket

Run on 16 December 2026 against staging, retro-fitted after the fact. The skill was not used when E1 was
built, so this run judges E1 against what it actually shipped, with the layers that exist and the layers
that were never captured marked as not checked.

## Environment

- API https://marmah-staging-api.169.58.64.110.sslip.io, portal
  https://marmah-portal.169.58.64.110.sslip.io, staging database read through the container.
- Roles walked: super admin (portal). Player checked through the API the player app reads; the player
  app screen was not walked in this run.
- No money rules in this phase, and that is recorded rather than skipped silently.

## Goals judged

**E1-A, the super admin sets a club's logo through the portal.** Start: a club with no logo. Steps: sign
in to the portal, open the club, choose Upload a logo, pick the file, Save. End: the club's header draws
the picture, `Clubs.LogoUrl` is a bucket URL, and a player reading the marketplace sees the same URL.

- Layer 1, reached through the screen: PASS. The upload was done through the portal's own form, twice:
  a probe PNG (10,362 bytes) on the inactive probe club, and the club's real logo (63,875 bytes, 640x640
  JPEG) on Kafr El Regalt Club.
- Layer 2, screen health: NOT CHECKED. The screens were photographed but the console and the failed
  network calls were not recorded at the time, and this run does not invent them.
- Layer 3, numbers against the answer key: NONE. This phase has no money rule; the size numbers are
  recorded as evidence, not as a rule to pass.
- Layer 4, the database: PASS. `Clubs.LogoUrl` was the r2.dev URL after each upload, `MediaAssets` held
  one Active row per committed picture, and `club.logo.changed` audit rows carry the timestamps.
- Layer 5, another role sees it: PARTIAL. A signed-in player's `GET /api/v1/clubs` returned the same
  bucket URL, which is exactly what the player app's card draws. The player app's own screen was not
  walked.

**E1-B, the old disk route stops serving.** PASS. `/media/clubs/<name>` answered 404 after the provider
flipped, and the disk upload path still worked when the provider was flipped back during the rollback
rehearsal, byte for byte.

## Evidence

- Probe PNG: https://pub-d34c1d4d648a4f5aacfdddcf1f380a15.r2.dev/clubs/ee69757fb0e24fafac91892f317cc229-515a9b17edac1e58.png
  (10,362 bytes, sha256 matched on two fetches).
- Real logo: https://pub-d34c1d4d648a4f5aacfdddcf1f380a15.r2.dev/clubs/3f7c1a529b4e4d3a8c116a0b5e2d7001-739303e32b455ae3.jpg
  (63,875 bytes, 640x640 JPEG, sha256 matched).
- Screenshots from the run: the club page before the upload (broken image, because the old logo was a
  disk path and the route was no longer mounted) and after (the logo in the header).

## Verdict

E1-A passes the layers that were captured and is not a clean pass, because two layers were never
recorded. E1-B passes. Nothing was changed to make a result pass.
