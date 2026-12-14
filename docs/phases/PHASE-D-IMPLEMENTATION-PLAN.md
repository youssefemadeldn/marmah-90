# Phase D implementation plan: the super-admin portal and onboarding at scale

This file answers one question: what exactly gets built in phase D, in what order, and how each step is proven, so that a new club can go from a Register Your Club submission to an active club with a working admin login and a logo in both apps, without anyone touching the API by hand.

It follows the same shape as `PHASE-C-IMPLEMENTATION-PLAN.md`, and it was written from an audit of the repository as it stands on branch `phase-c/multi-tenant-api` at 780071a, after phase C's backend and both apps were built and verified on staging.

---

## 1. What the design asks for

From `MASTER-DESIGN.md` 7.3 and 8.4:

- A new Angular application, no existing web code to extend.
- Login; club list with status and totals; club detail and edit (name, logo, status, commission, contact); the pending request queue with approve and reject; club admin provisioning; cross-club metrics.
- It talks to `/super-admin` only, with the same `SUPER_ADMIN` token.
- The Marmah 90 design system, not a generic admin template: the platform's colours, typography, spacing and components, Arabic and English with RTL, and no internals on screen.
- Club logo upload with object storage, replacing the URL field.
- Every screen goes through the approval gate (8.5): a written spec and screenshots of the real app from a branch, signed off before anything merges.

**Must not break:** anything shipped in phase C. The portal is additive and talks only to endpoints that already exist.

**Exit criteria:** a new club can be taken from a Register Your Club submission to an active club with a working admin login without touching the API by hand; a logo uploaded in the portal appears in both mobile apps.

## 2. Audit: what exists, and what does not

**The API, from `Marmah90.WebAPI/Controllers/SuperAdminControllers.cs` and `Marmah90.Services/Services/SuperAdminService/SuperAdminService.cs`:**

| Operation | Route | State |
| --- | --- | --- |
| List clubs, filter by status and city | `GET /super-admin/clubs` | exists |
| One club | `GET /super-admin/clubs/{id}` | exists |
| Create a club | `POST /super-admin/clubs` | exists |
| Edit any club field including status and commission | `PUT /super-admin/clubs/{id}` | exists |
| Pending requests | `GET /super-admin/club-requests` | exists |
| Approve | `POST /super-admin/club-requests/{id}/approve` | exists |
| Reject with a reason | `POST /super-admin/club-requests/{id}/reject` | exists |
| Club admins of a club | `GET /super-admin/club-admins?clubId=` | exists |
| Provision a club admin | `POST /super-admin/club-admins` | exists, emails a temporary password and never returns it |

**Gaps the portal needs closed, all of them real:**

1. **No metrics endpoint.** Nothing answers "how many bookings, how much value, how many players per club". The design's club list and cross-club totals have no API behind them.
2. **No logo upload.** `Club.LogoUrl` is a string a super admin types. There is no storage of any kind in the repository: no S3, MinIO or Azure package, no file-serving route.
3. **No web application.** The repository holds `admin_app`, `player_app`, `backend`, `scripts`, `tests`, `docs`. Nothing web.
4. **No design tokens outside Flutter.** Colours and type live in `admin_app/lib/core/theme/app_colors.dart` and `app_text_styles.dart`. The portal needs the same values in CSS, and they must be copied from those files, not invented.
5. **No audit trail for logo changes.** `AuditLogs` exists and is written by the super-admin operations that matter; an upload that changes what every player sees belongs there too.

**What is already right, and the portal must use it rather than reinvent it:** the `SUPER_ADMIN` role and policy (`Policies.SuperAdmin`), the login and refresh contract (`POST /auth/login`, `/auth/refresh`), the club request intake that lands a `PENDING` club with the applicant's contact fields, and the audit log.

## 3. Decisions this plan takes, and why

1. **Storage is a local volume behind an interface, not a cloud bucket.** The design says object storage. This project has one VPS, no bucket, no credentials and no spending authority in this phase, so the plan puts an `IClubLogoStore` interface in the backend with a disk driver writing under a mounted path, served by the API at `/media/clubs/{id}-{hash}.{ext}`. The S3 driver becomes a second implementation when a bucket exists, and nothing else changes. This is a deviation from the design's wording and is reported as one.
2. **The portal is Angular with no UI framework beyond the design tokens.** No Material theme, no generic admin template, because 8.4 forbids the generic look. Components are built on the app's own tokens: colours, radii, spacing and type, copied from the Flutter theme files.
3. **The sign-off is a file, not a pull request.** The design puts the spec and screenshots in the PR. The owner's standing rule is no pull request unless he asks, so the spec and screenshots are delivered as one markdown file and a screenshot set, and the branch is left unmerged until he says otherwise.
4. **Metrics are computed, not stored.** One endpoint aggregates from the tables on demand. A metrics table would be a second source of truth with nothing to keep it honest.
5. **The portal never gets a second login system.** It uses the same `/auth/login`, stores the access token in memory and the refresh token in `localStorage`, refreshes on 401, and refuses any role but `SUPER_ADMIN`.

## 4. Work items, in execution order

Each item is one commit, builds, and keeps the existing tests green.

### D1. The metrics endpoint
**Add:** `SuperAdminMetricsDto` (platform totals: clubs by status, bookings by status, bookings in the last 30 days, players with at least one booking, active slots ahead; per club: the same plus last booking date) in `Marmah90.Services/Services/SuperAdminService/Dtos/SuperAdminDtos.cs`; `GetMetricsAsync` on `ISuperAdminService` and its implementation, cross-tenant and read-only; `GET /super-admin/metrics` on `SuperAdminClubsController`.
**Why first:** the portal's club list and totals depend on it, and it is the only new backend surface the screens need.
**Verified by:** `SuperAdminMetricsTests`, and a staging call with a real token comparing two clubs.

### D2. The logo store and the upload endpoint
**Add:** `IClubLogoStore` with `SaveAsync(Guid clubId, Stream content, string contentType)` returning a public URL, and `DiskClubLogoStore` writing under `Storage:ClubLogoPath`; `POST /super-admin/clubs/{id}/logo` (multipart, 2 MB cap, PNG/JPEG/WebP only, magic-byte checked, not extension-trusted); a static route for `/media/clubs`; `Club.LogoUrl` set to the returned URL; an audit row `club.logo.changed`.
**Config:** `Storage:ClubLogoPath` on staging, mounted from the host so a redeploy does not lose logos.
**Verified by:** `ClubLogoUploadTests` (accepts a real PNG, refuses a renamed text file, refuses over the cap, writes the audit row, the URL answers 200 with the right content type).

### D3. The portal application shell
**Add:** `portal/` — Angular application, standalone components, strict TypeScript, ESLint, `ar` and `en` translations with RTL switching, the design tokens as CSS custom properties taken from `app_colors.dart` and `app_text_styles.dart`, an HTTP interceptor that attaches the bearer token and refreshes once on 401, a role guard that refuses anything but `SUPER_ADMIN`, and a shell with the Marmah 90 mark and a language switch.
**Add:** `portal-ci.yml` running install, lint, unit tests and a production build on every push that touches `portal/`.
**Verified by:** the guard and interceptor unit tests, and the build in CI.

### D4. Login
**Add:** the login screen (brand mark, email, password, sign in, error states), the session service (access token in memory, refresh token in `localStorage`, refresh on load), the refusal state for a non-super-admin account.
**Verified by:** unit tests for the session service and the refusal, and a manual sign-in on staging in both languages.

### D5. Club list
**Add:** the club list screen: status filter, city filter, and per club its name, city, status, commission and totals from D1; an empty state; an error state with retry.
**Verified by:** component tests against a fake API, and a staging screenshot with the two real clubs.

### D6. Club detail and edit
**Add:** the club screen: display fields, status, commission, contact fields, and the logo upload control (D2) with a preview and the fallback mark; save through `PUT /super-admin/clubs/{id}`; a dirty-state guard.
**Verified by:** component tests, and a staging edit that changes the club name and sees it in the admin app after a resume.

### D7. Approval queue
**Add:** the queue screen: every `PENDING` club with the applicant's name, phone, email, address, city and note; approve; reject with a required reason; the approved club moves to the list and the rejected one disappears from the queue.
**Verified by:** component tests, and a staging run that approves a real submission end to end.

### D8. Club admins
**Add:** the club's admins list and the provision form (full name, email), with the "a temporary password is sent by email" state, and no password anywhere on screen or in the response.
**Verified by:** component tests, and a staging provisioning whose email arrives.

### D9. Cross-club totals
**Add:** the totals view over the same metrics endpoint: clubs by status, bookings by status, the last 30 days, players who have booked.
**Verified by:** component tests and a staging screenshot.

### D10. The screen gate
**Add:** `docs/phases/PHASE-D-SCREENS.md`, one short page per screen in the shape 8.5 asks for: purpose and entry point, every state, the copy in Arabic and English, what is club-specific and what is Marmah 90, and the failure path; plus the screenshots of the real app on staging, both languages, with at least one empty and one error state.
**Delivered to the owner as one file, not as a pull request.**

### D11. Staging verification
The ten steps in section 6, run in order, and recorded with what was seen.

### D12. The record
`docs/PROJECT-STATE.md` on staging: phase D's position, the storage deviation, and the exit criteria with how each was met.

## 5. Migrations

**One, and only if it is needed.** `Club.LogoUrl` already holds a string, so an uploaded logo needs no schema change. The migration is expected to be empty and is listed here so that the plan is explicit: if D2 ends up needing a column (for example a content hash or a storage key), it is added nullable in one migration with a backfill from `LogoUrl`, and nothing is dropped.

No table is renamed, no column is dropped, and nothing that phase C shipped changes shape.

## 6. Verification on staging

The phase stops at any step that fails.

1. **Baseline.** The super-admin API answers today; capture every existing endpoint's response before the portal's endpoints are added.
2. **Snapshot.** `pg_dump` immediately before the deploy, with the file name and size reported.
3. **Deploy.** The backend with D1, D2 and the audit write; `/health` 200; the logo volume mounted; a logo uploaded through the API answers at its URL and survives a container restart.
4. **Portal deploy.** The portal built and served on staging at its own host, sign-in working with the staging super admin.
5. **The exit criterion, end to end, in the portal only.** A fresh Register Your Club submission from the admin app, approved in the portal, its admin provisioned in the portal, that admin signing in on the admin app, and the club appearing in the player app's marketplace.
6. **The logo criterion.** A logo uploaded in the portal appears in the admin app's header and on the player app's club card, in both languages.
7. **Refusals.** A player token and a club-admin token are refused by every portal endpoint; a super admin sees every club.
8. **Screens.** The screenshots for D10, both languages, empty and error states included.
9. **Restart.** The portal and the API restarted: no migrations applied, counts unchanged, `/health` 200, a previously uploaded logo still served.
10. **Cleanup.** The test club and its admin removed or set `INACTIVE`, so the marketplace answers with the real clubs only.

## 7. Rollback

The portal is a separate application on its own host: removing its route and its container returns the platform to phase C. The backend additions are additive (one endpoint and one upload route); reverting the deploy removes them and leaves every table intact. The only persistent new thing is the logo files on the volume, which nothing else reads if the route is gone. The database snapshot from step 2 covers the rest.

## 8. Exit criteria, mapped

| Design criterion | How this plan meets it |
| --- | --- |
| A new club goes from a Register Your Club submission to an active club with a working admin login without touching the API by hand | D5, D6, D7, D8, proven by verification step 5 |
| A logo uploaded in the portal appears in both mobile apps | D2, D6, proven by verification step 6 |
| Every screen goes through the approval gate | D10, with the spec and screenshots delivered as one file |
| The portal uses the Marmah 90 design system, both languages | D3, D4 to D9, screenshots in both languages |
| Nothing shipped in phase C breaks | additive only; the phase C suite and the walk goals stay green |

## 9. What is open, and who settles it

1. **Storage.** This plan uses a disk-backed store behind an interface because there is no bucket and no spending authority in this phase. If the owner wants real object storage now, it needs a bucket and credentials, which is a spending decision and therefore his.
2. **The sign-off channel.** The design puts it in a pull request; his standing rule is no pull request unless he asks. This plan delivers the spec and screenshots as a file. If he wants the PR instead, that is a one-line change to D10.
3. **Where the portal lives.** The plan serves it on staging at its own host, next to the API. A production host is a deploy decision, and production is frozen.
