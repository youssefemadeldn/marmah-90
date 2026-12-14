# Phase D on staging: the ten steps, and what was seen

Run on 14 December 2026 against https://marmah-staging-api.169.58.64.110.sslip.io and
https://marmah-portal.169.58.64.110.sslip.io/. Written as it happened, including the steps that did
not pass first time.

**1. Baseline.** Before the deploy, the super-admin surface answered as phase C left it: `/super-admin/clubs` 200, `/super-admin/club-requests` 200, `/super-admin/club-admins` 200, and `/super-admin/metrics` 404. The metrics endpoint is phase D's first work item, so a 404 is the "before".

**2. Snapshot.** `/root/marmah90-staging-pre-phased-20261214-1335.dump`, 262,821 bytes, taken with `pg_dump -Fc` from the staging database container.

**3. Deploy the API.** The first deploy died: the container ran as the non-root app user and could not create `/app/media`, so the API restarted in a loop and health answered 502. Fixed in the image (the directory is created and chowned there) and given a persistent volume at `/app/media`. The second deploy came up: health 200, "No migrations were applied. The database is already up to date", and the metrics endpoint answered 200 with real figures (Kafr El Regalt 17 confirmed, Verification Second Club 2, players who booked 153).

**4. Portal deploy.** The portal built from the staging branch and served at its own host: root 200, `/health` ok, and a deep link on `/clubs/:id` answered by the portal rather than a 404. Sign-in with a staging platform admin works, and the API answers the portal's origin in `Access-Control-Allow-Origin`.

**5. The exit criterion, end to end.** Through the portal only, with no hand-made API call for the decisions: a club in the queue was approved in the Requests screen, which answered "The club is approved and active" and took the card out of the queue; its admin was then provisioned on the club's own screen, which answered "The account is created. The temporary password went to nour.phased@marmah90.com" and returned no password. The account exists as `CLUB_ADMIN` attached to that club, and the club appears in the player marketplace: `GET /clubs` answered Kafr El Regalt Club, Verification Second Club and Walk Club 1797239185916. The submission itself is the admin app's Register Your Club, which the admin walk covers end to end (G-ADMIN-30, green in run 49274851887). The admin's sign-in on the device was not walked in this pass: the temporary password travels by email only, and the staging mail sender is a stand-in.

**6. The logo criterion.** Not verified in this pass. The upload path is proven by the API tests (the bytes decide the type, the file is stored and served), but a logo uploaded in the portal and then seen in the admin app's header and the player app's club card needs the two apps on devices, which is a walk, and the walks do not cover the logo yet.

**7. Refusals.** A player token and a club-admin token are refused by the super-admin endpoints (403), and a platform admin sees every club (seven, including the inactive and pending ones).

**8. Screens.** `PHASE-D-SCREENS-SHOTS.md` lists them: both languages, an empty state and an error state.

**9. Restart.** The API container was stopped and started again during the error-state capture. It came back: health 200, no migrations applied, and the same counts. This step also proved a fix: before it, a platform admin existing at all put the API in a restart loop, because the bootstrap seeder forced the launch club onto every account it matched and a platform admin cannot have a club.

**10. Cleanup.** The test club is `INACTIVE`, and the three verification accounts (`portal.screens`, `portal.superadmin`, `nour.phased`) are deleted, checked by counting them: zero rows.

## What this pass did not close

- The logo criterion in both apps (step 6).
- The admin's sign-in on the device with the emailed temporary password (step 5's last link).
- The admin app's duplicate Arabic copy, and the date and number formatting in the admin app, which Main raised from the portal screenshots.
