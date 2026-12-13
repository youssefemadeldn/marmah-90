# Marmah 90: Master Architecture and Design

**Status:** design of record for phases A to D
**Date:** 13 December 2026
**Owner:** Emad El Din Abdelazem
**Current state reference:** commit `6616c46` on `main` (2026-12-10), the commit this document was written against. Every statement below about existing code was checked against that commit. Anything not checked is marked as not verified.

This document describes where the system is going, in phases, and what exists today. It is the reference for later work by people and by coding agents. It is not a marketing document and it does not describe features that do not exist yet as if they did.

---

## 1. Purpose and scope

Marmah 90 is a multi-tenant B2B2C platform for sports clubs and venues, not a single club. Kafr El Regalt Club is the first tenant and the launch partner. The platform owns the brand, the player marketplace and the super-administration. Each club owns its own operational data: pitches, slots, prices, bookings, staff and announcements.

Three clients sit on one backend:

| Client | Users | State |
| --- | --- | --- |
| Player app (Flutter, iOS and Android) | PLAYER | Exists. Shipping publicly in phase A as a single-venue app. |
| Club admin app (Flutter, iOS and Android) | CLUB_ADMIN | Exists. Public App Store submission in phase C. |
| Super-admin web portal (Angular) | SUPER_ADMIN | Does not exist. Phase D. |

Scope of this document: the tenancy model, the data model, authentication and authorization, the API surface, the client changes, the four phases with exit criteria, the migration to `club_id`, the App Store path per phase, risks and open questions.

### 1.1 Non-goals

These are explicitly out of scope and must not appear in design or code for phases A to D:

- **Ownership transfer of the developer account.** Out of scope entirely. No design, task or document touches it.
- **Online payments.** Cash at the pitch only. `Booking` keeps a payment status field; nothing processes money.
- **Commission billing.** `Club.CommissionRate` is a nullable rate with no billing code behind it. Whether Marmah 90 charges commission is undecided and belongs to a later discussion.
- **White-label or per-club theming.** Every client keeps Marmah 90's colours, typography and components. Clubs inject name and logo only.
- **A parent Organization level above Club.** Tenancy is flat. See 3.2.
- **A separate app per club, or per-club builds.** One binary per role, shared by all clubs.

---

## 2. Domain model

### 2.1 Levels

1. **Platform (Marmah 90).** Owns the infrastructure, the design system, the player marketplace, the club onboarding pipeline and the super-administration. It is not a venue and never appears as a bookable entity.
2. **Club (tenant).** An independent sports club or venue: name, logo, location, contact, status, operational settings. Kafr El Regalt Club is the first. Later clubs onboard without new apps or custom builds.
3. **Users.** Three roles, described in 2.2.

### 2.2 Roles

| Role | Belongs to | Can see | Client |
| --- | --- | --- | --- |
| `PLAYER` | The platform, no club | Own profile, own bookings, active clubs and their slots, own inbox | Player app |
| `CLUB_ADMIN` | Exactly one club | Only that club's slots, bookings, users-facing data, settings and announcements | Admin app |
| `SUPER_ADMIN` | The platform | All clubs, all data, club lifecycle, admin provisioning | API now, portal in phase D |

Today the backend has two roles, `Player` and `Admin` (`backend/Marmah90.Data/Enums/Enums.cs:3`). `Admin` is renamed to `CLUB_ADMIN` and `SUPER_ADMIN` is added. The rename is a coordinated change across the database, the token, the policies and both front ends. It is phase C work with its own migration and rollout order (section 8).

### 2.3 Flat tenancy, and why it does not block a group owner

`club_id` is the only tenant key in the schema. There is no `organization_id` and no parent table.

A group owner operating several clubs may later become a level above Club. That is additive: a nullable `organization_id` on `Club`, plus grouping in the portal. It does not change any `club_id` column, any query, any token or any client. Designing for it now would add a join to every isolation check for a requirement that does not exist yet. Rejected alternative: introducing Organization now, because it would multiply the isolation surface before there is a second consumer of it.

The one thing that must stay true for that path: nothing may assume that a Club is the root of the object graph. Club is a leaf tenant today, and code should reference it by `club_id` only, never by "the only club".

---

## 3. What the code is today

Grounded in commit `6616c46`. This section exists so later agents do not have to rediscover it.

### 3.1 Shape

One monorepo, `youssefemadeldn/marmah-90`, public:

- `backend/` ASP.NET Core Web API on .NET 11 (`net11.0`), layered Data, Repository, Services, WebAPI, Tests. EF Core 11 with Npgsql, PostgreSQL. ASP.NET Identity, JWT bearer, FluentValidation, Serilog, NSwag, SignalR hub at `/hubs/slots`, rate limiting, English and Arabic localization, Firebase Admin push, Resend email.
- `admin_app/` Flutter 3.50.1 app, `com.marmah90.admin`, flavors `prod` and `staging`.
- `player_app/` Flutter 3.50.1 app, `com.marmah90.player`, same flavors.
- `scripts/` build, walk and launch-asset scripts. `tests/goals/` goal checklists. `docs/` this file and `launch-screen.md`.
- CI: GitHub Actions. `build-apks.yml`, `build-aab.yml` (signed AAB for Play, never uploads), `ios.yml` (manual only, builds and archives both apps, and by design does not upload to TestFlight), `backend-ci.yml` (build and `dotnet test`), plus emulator and simulator walk workflows.
- Both apps are at `version: 1.0.2+12` at this commit. The builds on Play closed testing are 1.0.0 (10).

Architecture tests enforce the layering (`backend/Marmah90.WebAPI.Tests/Architecture/ArchitectureLayeringTests.cs`): Data must not depend on upper layers, Repository not on Services or WebAPI, Services not on WebAPI, controllers must not touch the DbContext, and DTOs must not reference entities or EF. New work has to respect those rules.

### 3.2 There is no tenancy in the code

The words `club`, `tenant` and `kafr` do not occur anywhere in the repository. Neither do `club_id`, `SUPER_ADMIN` or `CLUB_ADMIN`. Verified by case-insensitive search over every file.

- No `Club` entity, no `DbSet<Club>`, no `Clubs` table in any of the four migrations. Entities are `AppUser`, `Slot`, `Booking`, `PitchSettings`, `Announcement`, `UserNotification`, `VenueBookingRecord`, `RefreshToken`, `PasswordResetToken`, `DeviceToken`.
- No `club_id` on any entity, so nothing is nullable, nothing is foreign keyed, and no isolation exists.
- `PitchSettings` is a single global row, fetched by `OrderBy(x => x.Id).FirstAsync()` (`backend/Marmah90.Repository/Repositories/UnitOfWork.cs:33-34`) and seeded once (`BootstrapSeeder.cs:20-24`, with `NameAr = "مرمى 90"`).
- `Slots` has a global unique index on `StartsAt` (`Configurations.cs:38`, migration `20261128182003_InitialCreate.cs:334-338`), so two venues could never share a start time. This single index is the clearest proof that the schema was built for one venue.
- Every slot and booking query filters by date only. `SlotService.GetSlotsAsync(date)` loads `new SlotWithSpecs(date, date)`; the admin booking list filters on date, status, search text and paging.
- The venue's identity is compiled in: `PitchSettings.Name` defaults to `"Marmah 90"` (`PitchSettings.cs:6`) and `ContactPhone` to a real number (`PitchSettings.cs:14`). Both are editable from the admin settings screen, whose labels are "Pitch name" and "Pitch name (Arabic)".
- Existing production data is not attached to anything. It is the only data in the database, under a settings row named Marmah 90. Nothing in it says Kafr El Regalt.

### 3.3 Authentication and authorization today

- Claims: `sub`, `nameidentifier`, `email`, `name`, `role` (`JwtTokenService.cs:19-26`), where role is `user.Role.ToString()`, so `"Player"` or `"Admin"`. No club claim, because there is no club.
- One policy: `AddPolicy(Policies.Admin, p => p.RequireRole("Admin"))` (`IdentityServiceExtension.cs:66-67`).
- `ClaimsExtensions` has one method, `GetUserId`, and nothing reads a club (`ClaimsExtensions.cs:7-9`).
- Admin controllers carry `[Authorize(Policy = Policies.Admin)]` and take no club parameter, from token, body or query, because the concept is absent.
- Player controllers carry plain `[Authorize]`.
- There is no isolation layer. Not a weak one: none. Isolation today is an accident of there being one venue. Insert a second club's rows and every admin token sees and edits them.
- The admin app rejects a non-admin login at `admin_app/lib/features/auth/data/repositories/auth_repository_impl.dart:21` via `isAdmin`, which is `role == 'Admin'` (`auth_response.dart:20`). The player app does not read the role at all: its `AuthResponse` holds only the two tokens.
- There is no `/me` payload with club branding. `AuthResultDto` is access token, refresh token, user.

### 3.4 The clients today

- Player app: one implicit venue. Queries are `GET /pitch`, `GET /slots/days?from=&to=`, `GET /slots?date=`, `POST /bookings {slotId}`, plus `/me` and notifications. `PitchCalendar` holds only `today` and `windowDays`, so the app cannot know which club it is booking. No club list, no discovery, no filters, no venue detail screen.
- Admin app: login screen is the Marmah 90 logo, the subtitle "Admin", email, password, Sign in. No register, onboarding or partner link, no forgot-password link, and no such routes in the router. The account tab shows a venue card built from `PitchSettings` (name, phone, hours) with no logo. There is no club header anywhere.
- No web client of any kind: zero TypeScript, no `package.json`, no `tsconfig`.

---

## 4. Target data model

### 4.1 The Club entity

New table `Clubs`, new entity `Club` in `backend/Marmah90.Data/Entities/`.

| Column | Type | Notes |
| --- | --- | --- |
| `Id` | uuid, PK | The `club_id` used everywhere. |
| `Name` | varchar(100), not null | Display name, e.g. "Kafr El Regalt Club". |
| `NameAr` | varchar(100), null | Arabic display name, mirroring how `PitchSettings` handles it today. |
| `LogoUrl` | varchar(500), null | Absolute URL. Null renders the Marmah 90 mark as fallback. |
| `Description` | varchar(1000), null | Venue blurb for the marketplace. |
| `AddressLine` | varchar(200), null | Street address for the venue profile. |
| `City` | varchar(100), null | |
| `Latitude`, `Longitude` | double precision, null | Nullable: a club can exist before coordinates are entered. |
| `ContactPhone` | varchar(20), null | Replaces the compiled-in venue phone. |
| `Status` | varchar(20), not null | `PENDING`, `ACTIVE`, `INACTIVE`. Stored as string, like every other enum in this codebase. |
| `CommissionRate` | numeric(5,4), null | Nullable by decision. No code reads it in A to D. |
| `SettingsJson` | jsonb, null | Extension point for per-club metadata without a migration each time. |
| `CreatedAt`, `UpdatedAt` | timestamptz, not null | |

Rules:

- Only `ACTIVE` clubs are visible to players and bookable.
- `PENDING` clubs are created by the Register Your Club flow and by nothing else. They are visible to `SUPER_ADMIN` only.
- `INACTIVE` clubs keep their data and their existing bookings. What players see is an open question (section 12, Q5).
- `Status` and `CommissionRate` are platform-owned. A `CLUB_ADMIN` can never change them.
- No `OrganizationId`. See 2.3.

### 4.2 club_id on the operational tables

| Table | Column | Nullable | Foreign key | Notes |
| --- | --- | --- | --- | --- |
| `Slots` | `ClubId` | not null | `Clubs(Id)`, restrict | The tenant key of the schedule. |
| `Bookings` | `ClubId` | not null | `Clubs(Id)` restrict, plus composite FK to `Slots(Id, ClubId)` | Denormalised from the slot so admin lists, revenue and isolation do not need a join. The composite FK makes a booking whose club disagrees with its slot impossible at the database level. |
| `PitchSettings` | `ClubId` | not null, unique | `Clubs(Id)` cascade | One settings row per club. |
| `Announcements` | `ClubId` | not null | `Clubs(Id)` cascade | Audience becomes club-scoped. |
| `VenueBookingRecord` | `ClubId` | not null | `Clubs(Id)` restrict | Keeps its existing no-FK property to bookings and users, which is what lets it outlive a deleted account. Club rows are never deleted, so this FK does not undermine that. |
| `AspNetUsers` | `ClubId` | null | `Clubs(Id)` restrict | Set for `CLUB_ADMIN`, null for `PLAYER` and `SUPER_ADMIN`. |
| `UserNotifications` | none | | | The inbox is per user, and the user reads only their own. No tenant column is needed and adding one would duplicate `Announcements.ClubId`. |
| `RefreshTokens`, `PasswordResetTokens`, `DeviceTokens` | none | | | User-scoped, never tenant-scoped. |

Role and club must agree, enforced by a check constraint on `AspNetUsers`:

```
("Role" = 'CLUB_ADMIN' AND "ClubId" IS NOT NULL)
OR ("Role" IN ('PLAYER','SUPER_ADMIN') AND "ClubId" IS NULL)
```

**This constraint is phase C work, not phase B.** At the end of phase B the role values are still `Admin` and `Player`, and the admin rows carry a `ClubId`. Those rows violate the rule above, because the rule names role values that do not exist yet. Adding it in phase B would fail on the first admin row.

So: phase B adds the nullable `ClubId` column and backfills it, and nothing else. Phase C adds this constraint in the same migration as the role rename, after the values are renamed, so the rule is evaluated against `CLUB_ADMIN` and `PLAYER` from its first moment.

Rejected alternative: a transitional phase B constraint that also accepts `Admin` with a non-null `ClubId`, replaced in C. It is the same rule written twice, in two migrations, and the interim version has to be reviewed and dropped later for no benefit.

Rejected alternative: a separate `ClubAdminMembership` table. It would allow one admin at several clubs, which is not a requirement today, and it would put the tenant key one join away from every authorization check.

### 4.3 Index changes

- Drop the global `IX_Slots_StartsAt` unique index. Create `IX_Slots_ClubId_StartsAt` unique on `(ClubId, StartsAt)`. Without this change a second club can never have a slot at a time the first club uses.
- Add `IX_Slots_ClubId_BusinessDate` for the schedule and day-availability queries, replacing `IX_Slots_BusinessDate` as the useful index.
- Add unique `IX_Slots_Id_ClubId` on `(Id, ClubId)` so `Bookings` can carry the composite foreign key.
- Add `IX_Bookings_ClubId_Slot_Status` style coverage for the admin booking list: `(ClubId, Status)`, plus keep the existing filtered unique `UX_Bookings_ActivePerSlot` on `SlotId` where status is Held or Confirmed, which remains correct because it is already per slot.
- Add unique `IX_PitchSettings_ClubId`.
- Add `IX_Announcements_ClubId_Status_ScheduledFor` alongside the existing status and scheduled indexes.
- Add `IX_AspNetUsers_ClubId`.
- Add `IX_Clubs_Status` for the marketplace list and the approval queue.

### 4.4 PitchSettings becomes per club

`PitchSettings` keeps its table and gains `ClubId` with a unique index. Its fields stay as they are: open and close time, slot length, default price, hold minutes, timezone, contact phone, reminder window, player cancel window, booking window, per-player limits.

`IUnitOfWork.GetPitchSettingsAsync()` is replaced by a club-scoped lookup. The singleton accessor must not survive the change: leaving it in place is how a per-club settings table quietly behaves like a global one.

Rejected alternative: folding these fields into `Clubs`. It would mix a platform-owned profile (name, logo, status, commission) with operational configuration a club admin edits daily, and every settings save would touch the tenant row.

### 4.5 What does not change

Booking lifecycle, hold and confirm timers, the one-active-booking-per-slot index, the venue history record, account deletion semantics, notification inbox shape, and the push pipeline. The tenancy change adds a dimension; it does not redesign booking.

---

## 5. Authentication and authorization

### 5.1 Claim set per role

| Role | Claims |
| --- | --- |
| `PLAYER` | `sub`, `nameidentifier`, `email`, `name`, `role = "PLAYER"` |
| `CLUB_ADMIN` | `sub`, `nameidentifier`, `email`, `name`, `role = "CLUB_ADMIN"`, `club_id = "<uuid>"` |
| `SUPER_ADMIN` | `sub`, `nameidentifier`, `email`, `name`, `role = "SUPER_ADMIN"` |

`club_id` is issued at login and at refresh from the user row, never from client input. The existing token service (`JwtTokenService.CreateAccessToken`) is the single place that builds claims, and it must stay that way: one builder means the club claim cannot drift between login, refresh and any future grant.

Access tokens live 15 minutes and refresh tokens 30 days, so a role or club change on the user row takes effect on the next refresh. Anything that must take effect immediately (blocking a user, deactivating a club) is enforced on read, not only in the token.

### 5.2 Policies

Replace the single `Admin` policy with:

| Policy | Requires |
| --- | --- |
| `ClubAdmin` | `role == "CLUB_ADMIN"` and a non-empty `club_id` claim |
| `SuperAdmin` | `role == "SUPER_ADMIN"` |
| `Player` | not used as a gate; player endpoints stay `[Authorize]` (see 5.4) |

Every `[Authorize(Policy = Policies.Admin)]` in `backend/Marmah90.WebAPI/Controllers/AdminControllers.cs` (six controllers) moves to `ClubAdmin`. A `ClubAdmin` policy that passes without a `club_id` claim is a defect, not a fallback: the policy fails closed.

### 5.3 The isolation rule

**`club_id` comes from the token. It is never read from the request body or the query string.**

Implementation, all three layers together:

1. **A scoped `IClubContext`** resolved per request from the authenticated principal: `ClubId` (nullable), `IsSuperAdmin`, `IsCrossTenant`. Services take it by constructor injection, exactly as they take `IClock` today.
2. **EF Core global query filters** in `Marmah90DbContext` on every tenant-scoped entity, keyed on the club context. A query written without a club predicate still cannot return another club's rows.
3. **Explicit club predicates and ownership checks on writes.** A global filter protects reads; it does not stop an update whose id belongs to another club from being attempted. Every update, delete and state change loads the row through the club-scoped filter, so a foreign id resolves to nothing and returns 404, not 403, so the endpoint does not confirm that another club's row exists.

The filter is disabled only for `IsCrossTenant`, which is set only for a request whose principal is `SUPER_ADMIN`. That bypass is one boolean, set in one place, and covered by tests that assert a `CLUB_ADMIN` request can never set it.

Rejected alternatives:

- **Predicate in every service, no global filter.** One forgotten `Where` is a cross-tenant leak, and there is no test that catches a missing predicate in new code.
- **Schema-per-tenant or database-per-tenant.** Correct isolation, wrong operationally: every migration runs N times and onboarding needs infrastructure, not a row. Flat shared schema with `club_id` matches "onboard a club without a new build".
- **Accepting `club_id` from the body and verifying it against the token.** More surface for no gain; a client that wants to name the club can be told its own club id in the login payload.

### 5.4 Players and the role claim

Player endpoints keep plain `[Authorize]` rather than a `PLAYER` role gate. Reason: the live 2.1 build never reads the role, but its access tokens are minted before the rename and could carry `role = "Player"` for up to 15 minutes after the switch. A role gate would 401 a live client mid-session for no security benefit, because a `CLUB_ADMIN` calling a player endpoint only affects their own bookings. The club filter on the token still applies to whatever they call.

### 5.5 Login and hydration payload

`AuthResultDto` gains a nullable `club` object. `SUPER_ADMIN` gets `club: null`.

```json
{
  "accessToken": "...",
  "refreshToken": "...",
  "user": { "id": "...", "fullName": "...", "email": "...", "role": "CLUB_ADMIN" },
  "club": { "id": "...", "name": "Kafr El Regalt Club", "nameAr": "...", "logoUrl": "...", "status": "ACTIVE" }
}
```

The admin app renders the club name and logo from this payload and refreshes it through `GET /admin/club` when the app resumes. The player app uses the club objects it gets from the club list, not from login.

---

## 6. API surface

Base path stays `api/v{version}` with API versioning already in place. Existing paths keep working; new paths are additive.

### 6.1 Anonymous

| Endpoint | Purpose | Phase |
| --- | --- | --- |
| `POST /auth/login`, `/auth/refresh`, `/auth/logout`, `/auth/forgot-password`, `/auth/reset-password` | unchanged | existing |
| `POST /auth/register` | player self-registration, unchanged | existing |
| `POST /club-requests` | Register Your Club, creates a `PENDING` club plus the applicant's details. Rate limited like the auth endpoints. | C |
| `GET /clubs` | active clubs for the marketplace | C |

`POST /club-requests` creates the `Club` row with `Status = PENDING`. Rejected alternative: a separate `ClubRequest` table, which would duplicate every club field and need a state machine to copy it on approval. A pending club is a club that is not visible yet.

Applicant details kept with a pending club: contact name, contact phone, contact email, requested club name, city, optional note. These live on the club row (`ContactName`, `ContactEmail` nullable columns) so the approval queue is one query.

### 6.2 Player

| Endpoint | Change | Phase |
| --- | --- | --- |
| `GET /clubs` | new: active clubs with name, logo, city, description | C |
| `GET /clubs/{clubId}` | new: one active club's profile | C |
| `GET /clubs/{clubId}/slots?date=` | new: slots for a club and day | C |
| `GET /clubs/{clubId}/slots/days?from=&to=` | new: availability per day for a club | C |
| `POST /bookings` | unchanged shape, `{slotId}`; club derived from the slot server-side | C |
| `GET /bookings/mine`, `GET /bookings/{id}`, `POST /bookings/{id}/confirm`, `DELETE /bookings/{id}` | unchanged | existing |
| `GET /pitch`, `GET /slots?date=`, `GET /slots/days` | legacy, see 6.5 | existing |
| `GET/PUT /me`, `/me/devices`, `/me/notifications*` | unchanged | existing |

The booking confirmation payload gains the club's name and logo so the player can see which club they booked with.

### 6.3 Club admin

All under `/admin`, all `ClubAdmin` policy, all scoped by the token's `club_id`.

| Endpoint | Change | Phase |
| --- | --- | --- |
| `GET /admin/schedule`, `GET /admin/slots`, `POST /admin/slots`, `PUT /admin/slots/{id}`, `DELETE /admin/slots/{id}`, `POST /admin/slots/generate`, `PUT /admin/slots/prices` | unchanged shape, club taken from the token | B |
| `GET /admin/bookings`, `GET /admin/bookings/{id}`, `POST /admin/bookings`, `DELETE /admin/bookings/{id}` | club scoped | B |
| `GET /admin/settings`, `PUT /admin/settings` | operate on this club's settings row | B |
| `GET /admin/users`, `PUT /admin/users/{id}/block` | only players with a booking at this club, or all players? See Q8 | B |
| `GET /admin/announcements`, `POST /admin/announcements`, `POST /admin/announcements/preview`, `DELETE /admin/announcements/{id}` | audience scoped to this club | B |
| `GET /admin/venue-history` | club scoped | B |
| `GET /admin/club` | new: own club profile for the header | C |
| `PUT /admin/club` | new: edit own display fields only, name, name_ar, description, address, contact phone. Not status, not commission, not logo. | C |

`PUT /admin/club` deliberately excludes `LogoUrl` in phase C: there is no upload or storage path yet, and letting a club paste an arbitrary URL into the header is a content problem. Logo is set by `SUPER_ADMIN` until phase D adds upload.

### 6.4 Super admin

All under `/super-admin`, `SuperAdmin` policy, cross-tenant.

| Endpoint | Purpose | Phase |
| --- | --- | --- |
| `GET /super-admin/clubs` | every club, any status, filterable | C |
| `POST /super-admin/clubs` | create a club directly as `ACTIVE` or `INACTIVE` | C |
| `GET /super-admin/clubs/{id}` | full club record | C |
| `PUT /super-admin/clubs/{id}` | edit any field including status, commission, logo URL | C |
| `GET /super-admin/club-requests` | the `PENDING` queue | C |
| `POST /super-admin/club-requests/{id}/approve` | set `ACTIVE`, optionally create the first admin | C |
| `POST /super-admin/club-requests/{id}/reject` | set `INACTIVE` with a reason | C |
| `POST /super-admin/club-admins` | create a `CLUB_ADMIN` bound to a club, one-time password by email | C |
| `GET /super-admin/club-admins?clubId=` | list admins per club | C |
| `GET /super-admin/metrics` | clubs, bookings and revenue per club | D |

Every `SUPER_ADMIN` write is audit logged with actor, club and change, because these are the operations that can expose or corrupt a tenant.

### 6.5 Legacy player endpoints during the transition

The build in the store today calls `GET /pitch`, `GET /slots?date=` and `GET /slots/days`. Those keep working unchanged after the club migration and after phase C, resolving to a configured `LegacyClubId` (the Kafr El Regalt club) so the live 2.1 build keeps working through the cutover and until it is retired. They are marked deprecated in the OpenAPI description with a sunset date recorded in section 12 (Q7).

Rejected alternative: deleting them at cutover and forcing an app update. The 2.1 build is live in the store and cannot be forced to update; removing the endpoints would break every installed copy on the day of the migration.

---

## 7. Clients

### 7.1 Player app

Phase A ships as it is: one venue, date-based slots, hold, confirm, cancel. No tenancy change, no new screens.

Phase C turns it into the marketplace:

- **Clubs tab or home feed**: active clubs from `GET /clubs`, each card showing club logo, name, city and short description, on the Marmah 90 theme. Rejected alternative: a club picker at launch, because a marketplace that starts with a modal is a worse first run than a browsable list.
- **Club detail**: logo and name at the top, description, address, contact, day strip and slots for that club.
- **Booking flow**: slot selection and confirmation unchanged in mechanics, but the confirmation screen names the club and shows its logo, because today the app cannot tell the player which venue they booked.
- **Booking history**: each booking shows its club name and logo.
- **Theme**: unchanged. Marmah 90 colours, components and navigation everywhere. The club contributes logo and name only.

`PitchCalendar` (today: `today` and `windowDays`) is replaced by a club-scoped calendar type. The `tagline` copy "Book your pitch in seconds" becomes marketplace copy.

### 7.2 Club admin app

Phase C changes:

- **Login screen**: keep the Marmah 90 brand, the "Admin" subtitle, email and password, and add a visible **Register Your Club** action that opens an in-app form (club name, contact name, phone, email, city, optional note) posting to `POST /club-requests`, with a confirmation state that says the request is under review. This is the App Store Guideline 3.2 requirement, and it must be a working path, not a link to nowhere.
- **Header co-branding**: after login, the dashboard header (and the account tab) show the club name and logo from the login payload or `GET /admin/club`. Marmah 90 brand otherwise. If `LogoUrl` is null, show the Marmah 90 mark, not an empty box.
- **Role gate**: `isAdmin` becomes `role == 'CLUB_ADMIN'` in `auth_response.dart:20` and the login repository check at `auth_repository_impl.dart:21` follows. A `PLAYER` or `SUPER_ADMIN` login to this app is refused with a clear message.
- **Settings screen**: the venue name and Arabic name fields become club display fields, and the hardcoded fallbacks ("Marmah 90", the phone number) are removed from the backend defaults.
- Everything else, schedule, bookings, users, announcements, keeps its shape and just becomes club-scoped on the server.

### 7.3 Super admin portal (Angular)

Phase D. A new application, no existing web code to extend. Minimum surface: login, club list with status and metrics, club create and edit (including logo URL, status, commission), the pending request queue with approve and reject, club admin provisioning, and cross-club totals. It talks to `/super-admin` only, with the same `SUPER_ADMIN` token. It uses the Marmah 90 design system, not a generic admin template.

---

## 8. Phases

Phase order is fixed by decision. Build and test work for each phase happens on staging while the previous phase is still in front of Apple, so nothing waits idle on a review.

### Phase A: player app, public, single venue

**Delivers:** the player app live on the public App Store as a single-venue booking app. No tenancy code. The App Store 2.1 reply is rewritten to describe this build accurately: a booking app for one club's pitches, with no claim of a multi-club marketplace. The current draft reply describes a marketplace, and that is false for the build shipping now; shipping it as written would misdescribe the app to review.

**Must not break:** nothing in production; this is the existing build.

**Deferred:** all tenancy, all roles, both other phases.

**Exit criteria:** Apple accepts the build and the player app is publicly available. That acceptance is the gate that allows the production maintenance window in phase B to be scheduled.

### Phase B: backend tenancy foundation, production cutover

**Delivers:** `Clubs` table with the Kafr El Regalt row; `club_id` on every operational table with the foreign keys and index changes in section 4; `PitchSettings` per club; the internal club context and the scoped settings lookup; every existing query made club-aware internally. The public API shape does not change: the legacy player endpoints behave exactly as before, and the admin app keeps working with its current login and role.

**Must not break:** the live 2.1 player build in the store, and the admin app installed on club staff phones.

**Deferred:** the token claim, the policies, the new endpoints, all client work. `CLUB_ADMIN` and `SUPER_ADMIN` do not exist yet at the end of this phase; `Admin` still works, now with a `ClubId` on the row.

**Exit criteria:**

- Every row in `Slots`, `Bookings`, `PitchSettings`, `Announcements` and `VenueBookingRecord` has a non-null `club_id` pointing at the Kafr El Regalt club, proven by count queries returning zero nulls.
- `AspNetUsers.ClubId` exists, is nullable, and is populated for every admin row. There is deliberately no role and club check constraint at the end of this phase: the roles are still `Admin` and `Player`, and that constraint is phase C (section 4.2).
- Staging has run the migration from a production-shaped copy, and the 2.1 player build has been tested against the migrated staging backend end to end: browse, hold, confirm, cancel, notifications.
- The new unique index `(ClubId, StartsAt)` exists and the old global index is gone.
- Rollback is rehearsed: a database snapshot taken immediately before the window, and a documented restore.
- Production cutover completes inside the maintenance window with zero data loss and the app verified afterwards.

### Phase C: multi-tenant API, role rename, both clients, admin app submission

**Delivers:**

- `PLAYER`, `CLUB_ADMIN`, `SUPER_ADMIN` as the role values in the database, the token, the policies and both apps, in one coordinated change with its own data migration (`Admin` to `CLUB_ADMIN`, `Player` to `PLAYER`). That migration renames the values first and then adds the `AspNetUsers` role and club check constraint from section 4.2, in that order and in one migration, so the constraint is never evaluated against an `Admin` row.
- `club_id` in the token, the `ClubAdmin` and `SuperAdmin` policies, the isolation layer on by default, and the tests that prove a `CLUB_ADMIN` token cannot read or write another club's rows.
- The `/super-admin` API and the `POST /club-requests` intake.
- Player app 2.2 with the multi-club marketplace.
- Admin app 1.1 with Register Your Club and header co-branding, submitted to the public App Store.

**Must not break:** the 2.1 player build still in the field, which relies on the legacy endpoints and does not read the role at all; and the existing admin app installs, which do read `role == 'Admin'` and therefore must be updated to 1.1 before or with the backend change, not after.

**Rollout order inside the phase:** backend to staging, admin app 1.1 and player app 2.2 to staging, isolation and role tests green, then backend to production and both app releases submitted in the same week. The admin app is not on the public store, so its old builds can be replaced without review delay; TestFlight builds are refreshed first so staff are never locked out.

**Deferred:** the portal, logo upload, cross-club analytics beyond the API.

**Exit criteria:**

- A `CLUB_ADMIN` token from club A receives 404 or 403 for every club B id, on every endpoint, proven by an automated test per controller.
- A `PLAYER` token cannot reach any `/admin` or `/super-admin` endpoint.
- The first `SUPER_ADMIN` can create a club, approve a pending request, and provision a club admin through the API alone.
- The admin app is accepted on the public App Store.
- Player app 2.2 lists at least two clubs (Kafr El Regalt plus a test club) on staging.

### Phase D: Angular portal and onboarding at scale

**Delivers:** the Angular super-admin portal on the `/super-admin` API; club logo upload with object storage replacing the URL field; the approval queue with the applicant details; cross-club metrics; the club edit screen.

**Must not break:** anything shipped in C. The portal is additive and talks only to endpoints that already exist.

**Deferred:** commission billing, online payments, any Organization level.

**Exit criteria:** a new club can be taken from a Register Your Club submission to an active club with a working admin login without touching the API by hand; a logo uploaded in the portal appears in both mobile apps.

---

## 9. Migration strategy

### 9.1 Shape: add nullable, backfill, enforce

Three migrations, in this order, never one combined migration:

1. **Additive.** Create `Clubs`. Add `ClubId` to `Slots`, `Bookings`, `PitchSettings`, `Announcements`, `VenueBookingRecord`, `AspNetUsers`, all nullable, with foreign keys. Insert the Kafr El Regalt club row with a fixed, migration-owned id so the backfill is deterministic and repeatable.
2. **Backfill.** `UPDATE` every row to that club id. `PitchSettings` keeps its single existing row, now pointed at the club. Then add the unique `IX_PitchSettings_ClubId`.
3. **Enforce.** `ALTER COLUMN ... SET NOT NULL` on the operational tables, create the new composite indexes, drop the old global `IX_Slots_StartsAt`. The `AspNetUsers` role and club check constraint is not part of this step: it belongs to phase C, with the role rename (section 4.2).

Splitting them means each step can be verified and, if needed, stopped, without a half-applied schema. Rejected alternative: one migration that adds and enforces at once, which gives no point at which the data can be inspected before the constraint makes a mistake fatal.

### 9.2 Index creation without a long lock

On a table with real bookings, create the new indexes with `CREATE UNIQUE INDEX CONCURRENTLY` in a raw SQL migration step, then drop the old index concurrently in a following step. The `SET NOT NULL` steps take a brief lock and are the only exclusive operations, which is why they belong inside the maintenance window.

### 9.3 Staging first, always with production-shaped data

The rehearsal is a restore of the current production database into staging, then the full migration, then the 2.1 player build pointed at staging and walked through browse, hold, confirm, cancel and notifications. A migration that has only run against seeded development data has not been tested.

### 9.4 The old player build keeps working

The 2.1 build is live in the store and cannot be updated by us. After the production cutover it must still be able to:

- log in and refresh tokens (claims unchanged in phase B),
- list slots for a date through `GET /slots?date=`,
- hold and confirm a booking through `POST /bookings {slotId}`,
- see its own bookings and notifications.

That is why phase B changes no API shape and why the legacy endpoints survive phase C, resolving to `LegacyClubId`. The `LegacyClubId` setting is the single place where "the app in the store has no club" is expressed, and it is deleted when the 2.1 build is retired.

### 9.5 Cutover checklist

1. Announce the window. Nothing else writes during it.
2. Take a database snapshot and record its identifier.
3. Deploy the phase B backend with the new schema, migrations applied by the deploy step (production does not migrate on startup by default; the `Database__MigrateOnStartup` flag is opt-in and should not be the mechanism used for this).
4. Run the verification queries: zero nulls in each tenant column, `Clubs` has exactly the launch row, `PitchSettings` has one row with the club id, `Slots` unique index exists on `(ClubId, StartsAt)`.
5. Install the 2.1 player build and walk the booking flow against production.
6. Log in with the existing admin account on the installed admin app and confirm schedule, bookings and settings still load.
7. Close the window. If any step fails, restore the snapshot and re-plan; do not patch forward inside the window.

### 9.6 What stays reversible

Phases B and C are reversible at the database level while the nullable columns still exist (drop them). Once `SET NOT NULL` and the composite foreign keys are in place, going back means restoring the snapshot. That asymmetry is the reason for the rehearsal and the snapshot, not for a softer migration.

---

## 10. App Store strategy per phase

### Phase A: player app

The player app is submitted and shipped on its own. The Guideline 2.1 reply is being rewritten to describe the single-venue build accurately: a booking app for one club's pitches. The earlier draft describes a multi-club marketplace, which is not what this build does. Shipping a reply that describes features the binary does not have is the kind of mismatch that turns a 2.1 question into a rejection.

**Gate:** Apple accepts the player app. No production maintenance window is scheduled before that acceptance, so a rejection cannot leave the backend half migrated while the store app is blocked.

### Phase B: no store action

Backend only. The apps in the store and on TestFlight keep working by design. If this phase goes wrong, the failure is visible in the maintenance window, not in a review queue.

### Phase C: admin app submission, player app 2.2

The admin app submission is what Guideline 3.2 turns on. It needs all of the following in the build and in App Store Connect:

1. **Register Your Club on the login screen.** A visible, working path from an unauthenticated install to a submitted club request. Not a mailto link, not a dead button: a form that reaches `POST /club-requests` and gives the applicant a confirmation state.
2. **Co-branding from the backend.** Marmah 90 brand globally, club name and logo loaded from the login payload or `/admin/club`, nothing about any single club hardcoded.
3. **Metadata that reads as SaaS.** Name and subtitle positioning it as club and venue management software for sports clubs, not one club's internal tool. Screenshots that show the club header and the registration path.
4. **A demo account for review.** A working `CLUB_ADMIN` login for the launch club, with credentials supplied in App Review notes, plus the explanation that Marmah 90 is a multi-tenant platform for clubs with isolated administrative access per club and a companion player app.
5. **A real approval path behind the form.** A `SUPER_ADMIN` who actually reviews submissions. A registration flow that nobody reads is the thing a reviewer tests by submitting a request.

The player app 2.2 ships alongside with the marketplace.

**Gate for the submission:** the isolation tests and the role rename are green, `POST /club-requests` is live in production, and someone is on the other end of it (Q12).

### Phase D: no store action

Portal only. Player and admin apps may take a maintenance release, but nothing in this phase gates them.

### Store facts to keep straight

- The admin app's bundle id `com.marmah90.admin` must stay eligible for the public store. Unlisted distribution is permanent and irreversible and must not be requested.
- The Enterprise Program is not a path and is not to be pursued.
- `ios.yml` builds and archives but deliberately does not upload. TestFlight upload and App Store submission are separate steps that need App Store Connect credentials present as repository secrets.

---

## 11. Risks

| Risk | Impact | Mitigation |
| --- | --- | --- |
| A missed row in the backfill | A booking or slot becomes invisible to its club, or visible to all | Verification queries in the window, plus a staging rehearsal on production-shaped data |
| The live 2.1 build breaks at cutover | Every installed copy fails to book | Phase B changes no API shape; legacy endpoints and claims preserved; the 2.1 build walked against staging before the window |
| Role rename locks out staff mid-phase | Club staff cannot log in during the switch | Admin app is not on the public store: ship 1.1 to TestFlight first, and keep the old `Admin` policy accepting both spellings only for the length of the deploy |
| Isolation implemented as a predicate per service | Silent cross-tenant leak on the first missed `Where` | Global query filters plus a per-controller isolation test, not code review alone |
| `SET NOT NULL` on a large `Bookings` table | Long lock, failed window | Rehearsed on production-shaped data, run in the window, index builds done concurrently beforehand |
| Super-admin bypass reachable by a club admin | Total cross-tenant read and write | The bypass is one boolean set from the principal; tested from a `CLUB_ADMIN` token |
| Register Your Club looks like theatre to Apple | Second 3.2 rejection | Real intake, real queue, real approver, and the flow exercised with a real submission before review |
| Club logo URL points anywhere | Broken or inappropriate image in the app | Club admins cannot set the logo in C; super admin sets it; upload with validation in D |
| `PitchSettings` stays global in one code path | One club silently edits another's settings | The singleton accessor is removed in phase B, not deprecated |
| Public repository | Design and code visible to anyone, including competitors | Accepted by decision. No secrets, credentials or customer data in the repo, and none in this document |

---

## 12. Open questions

These are undecided. Nothing in the phases above chooses them silently, and each one needs a decision from Emad before the phase that depends on it.

1. **The email address for the first `SUPER_ADMIN` account.** It is seeded as his own account, and the seed needs the address. Until it exists, the only way to create the first super admin is a seed run.
2. **Multi-pitch clubs.** The architecture note lists Pitches and Courts as operational entities, but the code has no Pitch entity: a club today is one calendar of slots. If a club can have several pitches with separate schedules and prices, that is a new entity plus a change to slot uniqueness and to every client screen. Is it in scope for C or D, or later?
3. **Logo handling at the admin app submission.** This document has the logo set by `SUPER_ADMIN` as a URL in C, with upload in D. If a club must be able to upload its own logo before the public submission, object storage moves into C.
4. **Approval criteria.** What must be true before a `PENDING` club becomes `ACTIVE`: a phone call, documents, payment terms? Any `SUPER_ADMIN` may approve by decision; the checklist they follow is undecided.
5. **Inactive clubs.** What players see for an `INACTIVE` club, and what happens to bookings already made at it. Hidden from the marketplace is clear; what happens to a confirmed booking on a Saturday is not.
6. **One admin, several clubs.** A group owner with two clubs is expected to arrive later. Does a single `CLUB_ADMIN` ever need access to more than one club at once? If yes, `club_id` in the token becomes a list and the isolation rule changes shape. Today the answer is no.
7. **Sunset date for the legacy player endpoints.** They must outlive the 2.1 build. How long after 2.2 ships, and what is the minimum supported app version?
8. **Scope of `/admin/users`.** Today it lists every player in the system. Should a club admin see only players who have booked at their club, or the whole player base? The first is better for privacy, the second is what a reception desk may expect.
9. **Commission basis.** The field exists and nothing reads it. If commission is adopted later, is it a percentage of each booking, a monthly figure, or something else? No billing code is written in A to D either way.
10. **Platform-wide announcements.** Should a `SUPER_ADMIN` be able to message every player on the platform, or are announcements always club-scoped?
11. **A second club for review.** Should the App Store build point at a second, clearly labelled demo club so a reviewer can see two tenants, or is the launch club plus the registration flow enough? A fake-looking second club is its own review risk.
12. **Who reviews club requests.** The Register Your Club flow needs a person on the other end from the day it ships, with a response expectation. Who is it?

---

## 13. Decision log

Every design choice above, with the alternative that was rejected and why. One line each.

| Decision | Rejected alternative | Why |
| --- | --- | --- |
| Flat tenancy, `club_id` only | An Organization level now | Adds a join to every isolation check for a requirement that does not exist; the later addition is additive |
| Club request is a `PENDING` club row | A separate `ClubRequest` table | One row, one state field, no copying step and no duplicated fields |
| `PitchSettings` stays its own table, one row per club | Fold settings into `Clubs` | Platform-owned profile and club-edited operations are different owners and different change rates |
| `Bookings.ClubId` denormalised with a composite FK to `Slots(Id, ClubId)` | Derive the club by joining the slot | Admin lists, revenue and isolation filters all need it; the composite FK keeps it honest |
| `AspNetUsers.ClubId` nullable plus a check constraint | A separate membership table | One club per admin today; membership would put the tenant key a join away from the authorization check |
| Global query filters plus explicit write checks | A `Where` in every service | One missed predicate is a leak that review does not catch; a test per controller does |
| `club_id` only from the token | Accept it in the body and verify | More surface, no gain, and it invites client-controlled tenancy |
| Player endpoints stay `[Authorize]` | Require the `PLAYER` role | The live build may carry the old role spelling for minutes after the rename; a gate would 401 real users for no security gain |
| One claim builder for all tokens | Per-endpoint claim assembly | The club claim cannot drift between login, refresh and future grants |
| Logo as a super-admin-set URL in C, upload in D | Upload in C | No storage path exists yet; a URL field the club controls is a content problem in a store app |
| Legacy endpoints resolve to `LegacyClubId` | Remove them at cutover | The 2.1 build is live and cannot be forced to update |
| Three migrations, add and backfill and enforce | One combined migration | Gives a point to inspect the data before a constraint makes a mistake fatal |
| Concurrent index builds, `SET NOT NULL` in the window | Rebuild indexes inside the window | Keeps the exclusive lock to the few statements that need it |

---

## 14. What this document does not cover

- Pricing strategy, commission policy, or any commercial terms.
- Server sizing, hosting changes, or the deploy pipeline beyond what exists.
- Store listing copy and screenshots, beyond the requirements in section 10.
- Any account ownership question. It is out of scope by decision.
