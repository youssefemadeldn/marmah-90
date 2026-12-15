# Phase D on staging: the ten steps, and what was seen

Run on 14 December 2026 against https://marmah-staging-api.169.58.64.110.sslip.io and
https://marmah-portal.169.58.64.110.sslip.io/. Written as it happened, including the steps that did
not pass first time.

**1. Baseline.** Before the deploy, the super-admin surface answered as phase C left it: `/super-admin/clubs` 200, `/super-admin/club-requests` 200, `/super-admin/club-admins` 200, and `/super-admin/metrics` 404. The metrics endpoint is phase D's first work item, so a 404 is the "before".

**2. Snapshot.** `/root/marmah90-staging-pre-phased-20261214-1335.dump`, 262,821 bytes, taken with `pg_dump -Fc` from the staging database container.

**3. Deploy the API.** The first deploy died: the container ran as the non-root app user and could not create `/app/media`, so the API restarted in a loop and health answered 502. Fixed in the image (the directory is created and chowned there) and given a persistent volume at `/app/media`. The second deploy came up: health 200, "No migrations were applied. The database is already up to date", and the metrics endpoint answered 200 with real figures (Kafr El Regalt 17 confirmed, Verification Second Club 2, players who booked 153).

**4. Portal deploy.** The portal built from the staging branch and served at its own host: root 200, `/health` ok, and a deep link on `/clubs/:id` answered by the portal rather than a 404. Sign-in with a staging platform admin works, and the API answers the portal's origin in `Access-Control-Allow-Origin`.

**5. The exit criterion, end to end.** Through the portal only, with no hand-made API call for the decisions: a club in the queue was approved in the Requests screen, which answered "The club is approved and active" and took the card out of the queue; its admin was then provisioned on the club's own screen, which answered "The account is created. The temporary password went to nour.phased@marmah90.com" and returned no password. The account exists as `CLUB_ADMIN` attached to that club, and the club appears in the player marketplace: `GET /clubs` answered Kafr El Regalt Club, Verification Second Club and Walk Club 1797239185916. The submission itself is the admin app's Register Your Club, which the admin walk covers end to end (G-ADMIN-30, green in run 49274851887). The admin's sign-in on the device was not walked in this pass: the temporary password travels by email only, and the staging mail sender is a stand-in.

**6. The logo criterion.** This step found a defect. A logo uploaded through the API is stored and
served, and the file was checked byte for byte: 200, `image/png`, identical to what was sent. But the
API answers the field as a path on its own host (`/media/clubs/3f7c...png`), and both apps handed that
path straight to `Image.network`, which needs a host. The upload worked and no screen could ever have
shown it. The design's own table calls `LogoUrl` an absolute URL, so the field and the clients
disagreed.

Fixed in `b8a0133`: a helper in each app resolves either shape against the API's origin, applied where
the design names the logo, the player's marketplace card and the admin's header, and the booking card,
which the design also asks to show the club's logo and did not.

The fixture for the device half is a real PNG uploaded through the super-admin upload endpoint itself,
not written onto the volume by hand, on Kafr El Regalt Club: it is the first card in the player
marketplace and the club the admin walk signs into, so one fixture covers both apps.

**7. Refusals.** A player token and a club-admin token are refused by the super-admin endpoints (403), and a platform admin sees every club (seven, including the inactive and pending ones).

**8. Screens.** `PHASE-D-SCREENS-SHOTS.md` lists them: both languages, an empty state and an error state.

**9. Restart.** The API container was stopped and started again during the error-state capture. It came back: health 200, no migrations applied, and the same counts. This step also proved a fix: before it, a platform admin existing at all put the API in a restart loop, because the bootstrap seeder forced the launch club onto every account it matched and a platform admin cannot have a club.

**10. Cleanup.** The test club is `INACTIVE`, and the three verification accounts (`portal.screens`, `portal.superadmin`, `nour.phased`) are deleted, checked by counting them: zero rows. Counted again after the screenshot pass, `portal.%` is still zero, so the screens left no account behind.

## The walks that prove it

**The final run is 49485510730 on `db31469`: seventeen of seventeen player goals and ten of ten admin
goals, green.** Everything below is what it took to get there, because each red walk was a real
finding and not noise.

The admin app walked ten of ten three runs in a row, the last of them with the duplicate-Arabic and
formatting fixes in the build. The header screenshot from G-ADMIN-05 shows the uploaded logo beside
the club's Arabic name.

The player app's last red goal was G-PLAYER-34, and it took four runs to make it honest:

1. It failed reading the booking card's club name, which turned out to be a real gap: the payload
   carried only the club's canonical English name, so an Arabic screen showed English. The payload now
   carries `clubNameAr` and the card picks by language.
2. It then failed at Book with `409 BOOKING_LIMIT_REACHED`, because the walk signed in as the shared
   staging player and a day of walks had filled that account's three upcoming bookings. The walk now
   registers an account of its own, the way every other walk that books does.
3. It then failed comparing only the canonical name against the Arabic tile, while the Arabic name was
   on the card. The step now accepts either name the card can show.
4. It then failed with no bookable slot at all: at 21:07 the second club's day had six of seven slots
   booked, five of them by this goal's own earlier runs. The walk now looks past today along the date
   strip, and cancels the booking it made so the day is left as it found it.

**The push goal fails on the emulator, for the environment.** G-PLAYER-20 passes its own first three
steps and then finds no notification on the device; logcat shows `AUTHENTICATION_FAILED` at Firebase
token retrieval. That is the emulator image and the staging Firebase project, not the app. A run on a
real device, or a Firebase project that accepts the emulator, is what would close it.

**One thing in the admin screenshots that is not a wrong date.** G-ADMIN-05 shows a board on Friday 5
March while the real date is 14 December. That goal needs a day with no slots at all, and its helper
opens today plus 80 days to find one: 14 December plus 80 days is 5 March 2027, and that date is a
Friday. The emulator's own clock reads 14 December in UTC, and the player board shows the same day
selected. Nothing is wrong with the date arithmetic.

## What walking this phase taught, in case it is walked again

- A walk that books must have its own account. The shared staging player's three upcoming bookings are
  the club's own limit, and a day of runs fills them.
- A tap on a board that is still settling is swallowed. The hold helper taps up to three times before
  it says the sheet never opened.
- Merging to staging does not deploy the API. One walk run read a stale payload for exactly that
  reason, and the lesson is: deploy, then walk.
- Compare the name the screen shows, not the canonical field behind it.
- A day can run out of bookable slots, and a goal that books should look past today rather than call
  the board empty.
- A goal that books should cancel after itself. This one filled a club's day over a single afternoon
  before it did.

## What this pass did not close

- The admin's sign-in on the device with the emailed temporary password (step 5's last link). The
  temporary password travels by email only and the staging mail sender is a stand-in, so this needs a
  real mail sender before it can be walked.
- The push goal, for the environment reason above.

## Closed after the first pass

- The admin app's duplicate Arabic copy, and the date and number formatting in the admin app, which
  Main raised from the portal screenshots. Both are fixed (`bafadee`, `55d438e`), and admin walk run
  49302063276 on `0a1c857` walked all ten admin goals green with both fixes in the build.
- The release-a-hold goal (G-PLAYER-08), which read the slot after the release when the app had
  already popped the board back to the marketplace. The walk opens the club again first, and it has
  been green on every run since.
