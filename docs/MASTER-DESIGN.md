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

### 1.1 Pre-launch assumption

Marmah 90 is pre-launch. There are no real users. Every row in staging and in production is fake test data, created for testing. No phase carries an obligation to preserve a customer's data, and the migration work in phase B is sized for a reseed, not for a careful production backfill (section 10). The only real install anywhere is the Play closed-testing build with a single opted-in tester (section 10.4).

### 1.2 Non-goals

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

Today the backend has two roles, `Player` and `Admin` (`backend/Marmah90.Data/Enums/Enums.cs:3`). `Admin` is renamed to `CLUB_ADMIN` and `SUPER_ADMIN` is added. The rename is a coordinated change across the database, the token, the policies and both front ends. It is phase C work with its own migration and rollout order (section 9).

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
- Existing production data is not attached to anything. It is the only data in the database, under a settings row named Marmah 90. Nothing in it says Kafr El Regalt. All of it is test data: the platform is pre-launch (section 1.1).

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
| `CommissionRate` | numeric(5,4), null | Nullable by decision. No code reads it in A to D and nothing charges it. When commission is adopted, the rate in force is snapshotted onto each booking at creation, so historical revenue cannot move later. |
| `ContactName` | varchar(100), null | Who applied through Register Your Club. Null on a club created by a super admin. |
| `ContactEmail` | varchar(200), null | The applicant's address, for the approval queue and the reply. |
| `Note` | varchar(1000), null | Free text from the applicant, and the reason recorded on a rejection. |
| `SettingsJson` | jsonb, null | Extension point for per-club metadata without a migration each time. |
| `CreatedAt`, `UpdatedAt` | timestamptz, not null | |

Rules:

- Only `ACTIVE` clubs are visible to players and bookable.
- `PENDING` clubs are created by the Register Your Club flow and by nothing else. They are visible to `SUPER_ADMIN` only.
- `INACTIVE` clubs are hidden from the marketplace and take no new bookings. Existing bookings stay valid and are never auto-cancelled: the player keeps the booking in their list with a contact-the-club note, and the club admin keeps read access to that club's data.
- `Status` and `CommissionRate` are platform-owned. A `CLUB_ADMIN` can never change them.
- No `OrganizationId`. See 2.3.

### 4.2 The Pitch entity

New table `Pitches`, new entity `Pitch`: `Id`, `ClubId` (not null, FK to `Clubs`, restrict), `Name`, `NameAr` (null), `IsActive` (default true), `CreatedAt`. One pitch per club is seeded in phase B, so every club starts with exactly one.

Kafr El Regalt has exactly one pitch today. The entity is modelled in phase B anyway because the cost of adding it later is the API and both clients, not the database: every slot endpoint would change shape, both apps would need a pitch dimension added to screens that already ship, and the booking flow would need a second selector retrofitted. Adding the table while the schema is already changing is nearly free. The UI consequence is small and deliberate: no pitch selector appears until a club has more than one active pitch (section 8).

Rejected alternative: leave slots directly on the club and add pitches when a club asks. It saves one table now and costs an API break plus two client releases later.

### 4.3 club_id on the operational tables

| Table | Column | Nullable | Foreign key | Notes |
| --- | --- | --- | --- | --- |
| `Pitches` | `ClubId` | not null | `Clubs(Id)` restrict | The venue's bookable units. |
| `Slots` | `ClubId` | not null | `Clubs(Id)` restrict | The tenant key of the schedule. |
| `Slots` | `PitchId` | not null | `Pitches(Id)` restrict | Which pitch the slot belongs to. |
| `Bookings` | `ClubId` | not null | `Clubs(Id)` restrict, plus composite FK to `Slots(Id, ClubId)` | Denormalised from the slot so admin lists, revenue and isolation do not need a join. The composite FK makes a booking whose club disagrees with its slot impossible at the database level. |
| `PitchSettings` | `ClubId` | not null, unique | `Clubs(Id)` cascade | One settings row per club. |
| `Announcements` | `ClubId` | not null | `Clubs(Id)` cascade | Audience means the players with a booking at this club, always. |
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

So: phase B adds the nullable `ClubId` column and fills it, and nothing else. Phase C adds this constraint in the same migration as the role rename, after the values are renamed, so the rule is evaluated against `CLUB_ADMIN` and `PLAYER` from its first moment.

Rejected alternative: a transitional phase B constraint that also accepts `Admin` with a non-null `ClubId`, replaced in C. It is the same rule written twice, in two migrations, and the interim version has to be reviewed and dropped later for no benefit.

Rejected alternative: a separate `ClubAdminMembership` table. It would allow one admin at several clubs, which is decided against (section 14), and it would put the tenant key one join away from every authorization check.

### 4.4 Index changes

- Drop the global `IX_Slots_StartsAt` unique index. Create `IX_Slots_PitchId_StartsAt` unique on `(PitchId, StartsAt)`. Uniqueness belongs to the pitch, not the club: a club with two pitches needs two slots at 7 PM. Without this change a second club can never have a slot at a time the first club uses.
- Add `IX_Slots_ClubId_BusinessDate` for club-wide schedule and availability queries.
- Add `IX_Slots_PitchId_BusinessDate` for the per-pitch day view.
- Add unique `IX_Slots_Id_ClubId` on `(Id, ClubId)` so `Bookings` can carry the composite foreign key.
- Add `IX_Bookings_ClubId_Status` for the admin booking list, and keep the existing filtered unique `UX_Bookings_ActivePerSlot` on `SlotId` where status is Held or Confirmed, which stays correct because it is already per slot.
- Add `IX_Pitches_ClubId`.
- Add unique `IX_PitchSettings_ClubId`.
- Add `IX_Announcements_ClubId_Status_ScheduledFor` alongside the existing status and scheduled indexes.
- Add `IX_AspNetUsers_ClubId`.
- Add `IX_Clubs_Status` for the marketplace list and the approval queue.

### 4.5 PitchSettings becomes per club

`PitchSettings` keeps its table and gains `ClubId` with a unique index. Its fields stay as they are: open and close time, slot length, default price, hold minutes, timezone, contact phone, reminder window, player cancel window, booking window, per-player limits.

`IUnitOfWork.GetPitchSettingsAsync()` is replaced by a club-scoped lookup. The singleton accessor must not survive the change: leaving it in place is how a per-club settings table quietly behaves like a global one.

**Player limits are per club, by decision.** The booking window, the active-hold limit and the upcoming-bookings limit are fields of the settings row, so making settings per club makes the limits per club: a player may hold one slot at each club rather than one in total. The counting queries carry the same club as the limit they enforce, so the limit and the count can never disagree. Rejected alternative: keeping the limits global per player, which would mean they live outside the settings row and are enforced across clubs, and would then surprise a club admin whose own settings screen shows the numbers.

**Venue naming through the transition.** `PitchSettings.Name` and `NameAr` stay the player-facing venue label through phase B, because `/pitch` returns them and the installed player build displays them; changing them in B would be a client-visible change. `Clubs.Name` becomes the marketplace label in phase C, when the player app reads the club object, and the settings name is dropped in that same phase so one venue has one name.

Rejected alternative: folding these fields into `Clubs`. It would mix a platform-owned profile (name, logo, status, commission) with operational configuration a club admin edits daily, and every settings save would touch the tenant row.

### 4.6 What does not change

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

1. **A scoped `IClubContext`** carrying `ClubId` and `IsCrossTenant`. Services take it by constructor injection, exactly as they take `IClock` today. `IClubContext` and `ClubContext` live in `Marmah90.Data/Tenancy/`, not in Services or WebAPI, because `ArchitectureLayeringTests` forbids Data depending on Repository, Services or WebAPI and the DbContext needs the context to build its filters.
2. **EF Core global query filters** in `Marmah90DbContext` on every tenant-scoped entity, keyed on the club context. A query written without a club predicate still cannot return another club's rows.
3. **Explicit club predicates and ownership checks on writes.** A global filter protects reads; it does not stop an update whose id belongs to another club from being attempted. Every update, delete and state change loads the row through the club-scoped filter, so a foreign id resolves to nothing and returns 404, not 403, so the endpoint does not confirm that another club's row exists.

The filter is disabled only for `IsCrossTenant`. That flag is one boolean, set in one place, and covered by tests that assert a `CLUB_ADMIN` request can never set it.

**Who runs cross-tenant, and why one filter is not enough.** A filter keyed on club alone would be wrong. A `CLUB_ADMIN` request must never see another club's rows, but a player's bookings span clubs: the same player books at Kafr El Regalt and at the next club that onboards. A filter that hid everything outside one club would hide a player's own bookings at their other clubs the moment a second club exists.

So the context has two fields and the filter reads both: `IsCrossTenant || e.ClubId == ClubId`. Club admin requests run club-scoped, and their queries carry an explicit club predicate on top of the filter, so the intent is visible in the query itself and not only in the context. Player requests and background jobs run cross-tenant: players are platform users with no club, and jobs must process every club's rows. `Booking` is the one entity where both modes matter, which is exactly why the filter takes the mode into account instead of the club alone.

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

### 5.6 Live updates during the transition

Slot changes reach clients two ways: a SignalR poke to the group named `slots-{date}` and a data-only FCM topic of the same name, both built in `SlotEvents.TopicFor`. Both shipped apps join and subscribe by date.

That name stays global by date for the whole of phase B and becomes club-scoped, `slots-{clubId}-{date}`, in phase C. The reason is not laziness: the installed clients join by date, so scoping the group in phase B would silently stop live updates for the build already on phones. With one club there is nothing to leak, so the deferral costs nothing. In phase C both apps ship together and the topic moves with them.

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

The form asks for the club name, a phone that rings, a location, and a free-text note. Those land on the club row itself (name, contact phone, address, note), with `ContactName` and `ContactEmail` as nullable columns for whatever the reviewer records, so the approval queue is one query and nothing has to be copied at approval.

The form asks for four things and nothing more: club name, a phone that rings, a location, and a free-text line for anything the applicant wants to say. The response commitment shown on the form and on the confirmation state is two business days. Emad reviews the queue himself (section 14).

Approval criteria are deliberately simple: the club name, a phone that rings, a location, and a line recording who agreed to what. One checkbox for the agreement and one text field for the note, stored on the club row. No document upload in phase C.

Rejected alternative: a document upload step at registration. It adds storage, moderation and a failure path to the one flow that exists to prove the platform is open, before anyone has asked for it.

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
| `GET /admin/users`, `PUT /admin/users/{id}/block` | only players who have booked at this club | B |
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

The one-time password for a new club admin goes out through the same mail provider the password reset uses, so its key has to be present on staging and on production before this endpoint is walked end to end.

Every `SUPER_ADMIN` write is audit logged with actor, club and change, because these are the operations that can expose or corrupt a tenant.

### 6.5 Legacy player endpoints during the transition

The 2.1 build calls `GET /pitch`, `GET /slots?date=` and `GET /slots/days`. Those keep working unchanged after the club migration and after phase C, resolving to the configured launch club (`Tenancy:LaunchClubId`, the Kafr El Regalt club), so the build that is already on Play closed testing keeps working while it is replaced.

Nothing is published, so this is a technical compatibility note, not a live-user dependency: the only real install of the old build anywhere is the closed-testing build on one opted-in tester's phone. There is no calendar sunset. The endpoints can go once the store build is replaced by 2.2 and that tester is on it.

Rejected alternative: removing them at cutover. It would break the one install that exists and the review build Apple may still be holding, for no gain.

---

## 7. Clients

### 7.1 Player app

Phase A ships as it is: one venue, date-based slots, hold, confirm, cancel. No tenancy change, no new screens.

Phase C turns it into the marketplace:

- **Clubs tab or home feed**: active clubs from `GET /clubs`, each card showing club logo, name, city and short description, on the Marmah 90 theme. Rejected alternative: a club picker at launch, because a marketplace that starts with a modal is a worse first run than a browsable list.
- **Club detail**: logo and name at the top, description, address, contact, day strip and slots for that club, with a pitch selector only when the club has more than one active pitch.
- **Booking flow**: slot selection and confirmation unchanged in mechanics, but the confirmation screen names the club and shows its logo, because today the app cannot tell the player which venue they booked.
- **Booking history**: each booking shows its club name and logo.
- **Theme**: unchanged. Marmah 90 colours, components and navigation everywhere. The club contributes logo and name only.

`PitchCalendar` (today: `today` and `windowDays`) is replaced by a club-scoped calendar type. The `tagline` copy "Book your pitch in seconds" becomes marketplace copy.

### 7.2 Club admin app

Phase C changes:

- **Login screen**: keep the Marmah 90 brand, the "Admin" subtitle, email and password, and add a visible **Register Your Club** action that opens an in-app form (club name, a phone that rings, a location, a note) posting to `POST /club-requests`, with a confirmation state that says the request is under review. This is the App Store Guideline 3.2 requirement, and it must be a working path, not a link to nowhere.
- **Header co-branding**: after login, the dashboard header (and the account tab) show the club name and logo from the login payload or `GET /admin/club`. Marmah 90 brand otherwise. If `LogoUrl` is null, show the Marmah 90 mark, not an empty box.
- **Role gate**: `isAdmin` becomes `role == 'CLUB_ADMIN'` in `auth_response.dart:20` and the login repository check at `auth_repository_impl.dart:21` follows. A `PLAYER` or `SUPER_ADMIN` login to this app is refused with a clear message.
- **Settings screen**: the venue name and Arabic name fields become club display fields, and the hardcoded fallbacks ("Marmah 90", the phone number) are removed from the backend defaults.
- Everything else, schedule, bookings, users, announcements, keeps its shape and just becomes club-scoped on the server.

### 7.3 Super admin portal (Angular)

Phase D. A new application, no existing web code to extend. Minimum surface: login, club list with status and metrics, club create and edit (including logo URL, status, commission), the pending request queue with approve and reject, club admin provisioning, and cross-club totals. It talks to `/super-admin` only, with the same `SUPER_ADMIN` token. It uses the Marmah 90 design system, not a generic admin template.

---

## 8. UI and screen design

There are no design files for Marmah 90, and there will not be a design team. This section exists so that the UI cannot go wrong quietly: it fixes the rules that never change, names every screen and the phase that touches it, and makes a sign-off step mandatory before any screen is built.

### 8.1 Rules that hold in every phase

- **Marmah 90 brand is fixed.** Colours, typography, spacing, components and navigation are the platform's, in every app, in every phase. No per-club colour palettes, fonts, logos-as-theme or white-label skins.
- **The only club-specific thing injected is the club name and logo**, from the login payload in the admin app and from the club object in the player app. If a club has no logo, the Marmah 90 mark is shown, never an empty frame.
- **A club is a venue inside the Marmah 90 marketplace**, not its own branded app. Inside a club's screens, the club's name and logo sit at the top so the user knows where they are, and everything around them is Marmah 90.
- **Both languages, always.** Every screen works in Arabic and English, RTL and LTR. The existing apps already do this and new screens must not be the exception.
- **No internals on screen.** No club id, no internal status enum, no raw URL, no database-ish identifiers.
- **Every screen ships its states:** loading, empty, error, and where relevant "not allowed for your role". A screen without an empty state is not finished.

### 8.2 Player app screens

| Screen | Today | Phase that changes it |
| --- | --- | --- |
| Splash (brand tile, pitch draw-on) | exists | none |
| Login | exists | none |
| Register | exists | none |
| Forgot password | exists | none |
| Home: date strip, slot cards, hold banner, slot details sheet | exists, one implicit venue | C: becomes club-scoped, with the club's name and logo in the header |
| **Club list** | does not exist | C: new |
| **Club detail** | does not exist | C: new. Logo, name, description, address, contact, day strip, slots, and a pitch selector only when the club has more than one active pitch |
| Hold and confirm | exists | C: the confirmation names the club and shows its logo |
| My bookings | exists | C: each booking shows the club it belongs to |
| Booking details | exists | C: same |
| Notifications | exists | none |
| Profile | exists | none |
| Privacy | exists | C: copy updated for the marketplace, no layout change |

### 8.3 Club admin app screens

| Screen | Today | Phase that changes it |
| --- | --- | --- |
| Splash | exists | none |
| Login: logo, "Admin", email, password, Sign in | exists | C: adds **Register Your Club** |
| **Register Your Club form** | does not exist | C: new. Club name, a phone that rings, a location, a note, the two business day response, submit |
| **Request submitted confirmation** | does not exist | C: new. States what happens next and when |
| Main shell (five tabs) | exists | C: club-branded header |
| Schedule | exists | C: club header, pitch selector when the club has more than one active pitch |
| Slot editor | exists | C: pitch field, shown only when there is more than one pitch |
| Generate and prices | exists | none |
| Bookings list, filters | exists | none |
| Add booking | exists | C: pitch selection when there is more than one pitch |
| Cancel booking | exists | none |
| Users | exists | C: only players who have booked at this club |
| Settings | exists | C: club display fields, pitch settings per club, the hardcoded venue name and phone removed |
| Account | exists | C: club card with logo, name and contact |
| Announcements | exists | C: copy makes the audience explicitly this club's players |
| Announcement compose | exists | C: same |
| Login refusal for a non-club-admin role | does not exist | C: new. A player or super admin signing in here gets a clear message, not a silent failure |

Phase B changes no screens in either app.

### 8.4 Super-admin portal (phase D, entirely new)

Login, club list with status and totals, club detail and edit (name, logo URL, status, commission, contact), the pending request queue with approve and reject, club admin provisioning, and cross-club metrics. Marmah 90 design system, not a generic admin template. Every screen in it is new and goes through the gate in 8.5.

### 8.5 The approval gate

**Rule: for any phase that changes a screen, a written screen spec and rendered screenshots of the real app, taken from a branch, are produced and Emad signs off before anything merges. The same screenshots become the App Store assets. No screen is built without a spec he has seen.**

What a spec contains, in one short page:

- Purpose and the entry point that leads to the screen.
- Every state: loading, empty, error, success, and role-restricted where it applies.
- The copy in Arabic and English.
- What on the screen is club-specific and what is Marmah 90, named explicitly.
- The failure path: what the user sees when the network or the API says no.

What the screenshots must be:

- The real app built from the branch, not a mockup and not a Figma frame.
- Real data from staging, in both languages.
- At least one empty state and one error state per new screen.
- The same shots, at App Store sizes, become the listing assets, so the store never shows a screen that was not approved.

Where the sign-off lives: in the pull request that carries the work, linking the spec and the screenshots. A PR that changes a screen without them is not ready for review.

Phase B is exempt because it changes no screens. That exemption is deliberate: the phase is invisible to users by design, and a screenshot gate on it would be theatre.

### 8.6 One line per phase

- **Phase A:** no screen changes.
- **Phase B:** no screen changes.
- **Phase C:** the player marketplace screens, the admin registration flow and club branding, the role surfaces.
- **Phase D:** the portal, all new.
---

## 9. Phases

Phase order is fixed by decision. Build and test work for each phase happens on staging while the previous phase is still in front of Apple, so nothing waits idle on a review.

### Phase A: player app, submitted and held at manual release

**Delivers:** the player app submitted to the public App Store and accepted, then held at manual release and **not published**. The App Store 2.1 reply is rewritten to describe this build accurately: a booking app for one club's pitches, with no claim of a multi-club marketplace. The current draft reply describes a marketplace, which is false for the build shipping now; shipping it as written would misdescribe the app to review.

The purpose of this phase is to retire the 2.1 risk and prove the submission pipeline, not to launch. Manual release is already configured in App Store Connect, so acceptance and publication are separate events and only the first one is needed here.

**Must not break:** nothing in production; this is the existing build.

**Deferred:** all tenancy, all roles, both other phases. Publication itself.

**Exit criteria:** Apple accepts the build, the app sits approved and unpublished at manual release, and the 2.1 thread is closed. That acceptance, not a publication, is what releases the phase B cutover.

### Phase B: backend tenancy foundation, production cutover

**Delivers:** `Clubs` table with the Kafr El Regalt row; `Pitches` table with one default pitch per club; `club_id` on every operational table with the foreign keys and index changes in section 4; `PitchSettings` per club; the internal club context and the scoped settings lookup; every existing query made club-aware internally. Existing rows are pointed at the Kafr El Regalt club in the same migration. The public API shape does not change: the legacy player endpoints behave exactly as before, and the admin app keeps working with its current login and role.

There is no real data to preserve (section 1.1), so this is add the columns, seed the club and the pitch, point the existing test rows at them, and enforce. No phased backfill over a production-shaped copy, no long cutover checklist (section 10).

**Must not break:** the closed-testing player build on the one opted-in tester's phone, and the admin app installed on club staff phones.

**Deferred:** the token claim, the policies, the new endpoints, all client work, the `AspNetUsers` role and club constraint. `CLUB_ADMIN` and `SUPER_ADMIN` do not exist yet at the end of this phase; `Admin` still works, now with a `ClubId` on the row. No screen changes in this phase.

**Exit criteria:**

- `Clubs` has exactly the Kafr El Regalt row and every club has at least one pitch.
- Every row in `Slots`, `Bookings`, `PitchSettings`, `Announcements` and `VenueBookingRecord` has a non-null `club_id` pointing at that club, and every slot has a `PitchId`, proven by count queries returning zero nulls.
- `AspNetUsers.ClubId` exists, is nullable, and is populated for every admin row. There is deliberately no role and club check constraint at the end of this phase: the roles are still `Admin` and `Player`, and that constraint is phase C (section 4.3).
- The unique index on `(PitchId, StartsAt)` exists and the old global `IX_Slots_StartsAt` is gone.
- Staging and production both run the migrated backend, and the closed-testing player build plus the installed admin app have been walked through their main flows against staging.
- A database snapshot is taken immediately before the production deploy. That is the whole rollback plan, and it is enough because the data is test data.
- The migration set is exercised in CI: a migration smoke test applies the real migrations to a throwaway PostgreSQL service on every pull request that touches the data layer, because the test host uses `EnsureCreated()` and would otherwise never run them.
- The production deploy happens only after phase A acceptance, and the single Play closed-testing tester is told to expect a restart.

### Phase C: multi-tenant API, role rename, both clients, admin app submission

**Delivers:**

- `PLAYER`, `CLUB_ADMIN`, `SUPER_ADMIN` as the role values in the database, the token, the policies and both apps, in one coordinated change with its own data migration (`Admin` to `CLUB_ADMIN`, `Player` to `PLAYER`). That migration renames the values first and then adds the `AspNetUsers` role and club check constraint from section 4.2, in that order and in one migration, so the constraint is never evaluated against an `Admin` row.
- `club_id` in the token, the `ClubAdmin` and `SuperAdmin` policies, the isolation layer on by default, and the tests that prove a `CLUB_ADMIN` token cannot read or write another club's rows.
- The `/super-admin` API and the `POST /club-requests` intake.
- Player app 2.2 with the multi-club marketplace.
- Live slot updates become club-scoped, `slots-{clubId}-{date}`, in the SignalR group and the FCM topic together, in the same release as both apps, since the shipped clients join by date (section 5.6).
- `PitchSettings.Name` and `NameAr` are dropped and the club name becomes the single venue label, now that the player app reads the club object. The legacy `GET /pitch` keeps returning `Name` (section 6.5): the field stays in the response and is filled from the club, so the build already on phones sees no change.
- Admin app 1.1 with Register Your Club and header co-branding, submitted to the public App Store.

**Must not break:** the 2.1 player build still in the field, which relies on the legacy endpoints and does not read the role at all; and the existing admin app installs, which do read `role == 'Admin'` and therefore must be updated to 1.1 before or with the backend change, not after.

**Rollout order inside the phase:** backend to staging, admin app 1.1 and player app 2.2 to staging, isolation and role tests green, then backend to production and both app releases submitted in the same week. The admin app is not on the public store yet, so its old builds can be replaced without review delay; TestFlight builds are refreshed first so staff are never locked out. Once it is submitted and accepted that stops being true, and the next breaking change to it pays review latency.

**Deferred:** the portal, logo upload, cross-club analytics beyond the API.

**Exit criteria:**

- A `CLUB_ADMIN` token from club A receives 404 or 403 for every club B id, on every endpoint, proven by an automated test per controller.
- A `PLAYER` token cannot reach any `/admin` or `/super-admin` endpoint.
- The first `SUPER_ADMIN` can create a club, approve a pending request, and provision a club admin through the API alone.
- The admin app is submitted to the public App Store. Acceptance is an external gate tracked the way phase A's acceptance is, and the phase closes on the submission.
- Player app 2.2 lists at least two clubs on staging: Kafr El Regalt and the second onboarded club.

### Phase D: Angular portal and onboarding at scale

**Delivers:** the Angular super-admin portal on the `/super-admin` API; club logo upload with object storage replacing the URL field; the approval queue with the applicant details; cross-club metrics; the club edit screen.

**Must not break:** anything shipped in C. The portal is additive and talks only to endpoints that already exist.

**Deferred:** commission billing, online payments, any Organization level.

**Exit criteria:** a new club can be taken from a Register Your Club submission to an active club with a working admin login without touching the API by hand; a logo uploaded in the portal appears in both mobile apps.

---

## 10. Migration strategy

### 10.1 Shape: add, seed, point, enforce

Marmah 90 is pre-launch and every row in staging and production is test data (section 1.1). There is no customer data to preserve and no window in which real bookings could be lost. The migration is therefore short and direct, in one migration per step so each step is reviewable:

1. **Add.** Create `Clubs` and `Pitches`. Add `ClubId` to `Slots`, `Bookings`, `PitchSettings`, `Announcements`, `VenueBookingRecord` and `AspNetUsers`, nullable, with foreign keys. Add `PitchId` to `Slots`, nullable.
2. **Seed and point.** Insert the Kafr El Regalt club and its default pitch. Point every existing row at them: one `UPDATE` per table. The old single `PitchSettings` row becomes that club's row.
3. **Enforce.** `SET NOT NULL` on the operational columns, create the new indexes, drop the old global `IX_Slots_StartsAt`. The `AspNetUsers` role and club constraint is not part of this step: it belongs to phase C with the role rename (section 4.3).

Rejected alternative: the careful add, backfill and verify sequence written for a live system with real data. It is the right shape once real clubs are booking, and it is unnecessary ceremony now.

### 10.2 No concurrent index dance yet

The tables hold test rows, so the new indexes are created as ordinary `CREATE INDEX` statements inside the migration. `CREATE INDEX CONCURRENTLY` becomes the rule for index changes once real bookings exist, and the first such change will not be this one.

### 10.3 Staging first, then production

Both environments are test data, so staging is a rehearsal of the same migrations against the same shape, not a restore of a production copy. Run the full set on staging, smoke test both apps, then run the identical migrations on production. If something is wrong on staging, fix the migration and re-run; there is no data to lose.

### 10.4 The closed-testing build keeps working

The 2.1 build is on Play closed testing with a single opted-in tester and is not published. After the migration it must still be able to:

- log in and refresh tokens (claims unchanged in phase B),
- list slots for a date through `GET /slots?date=`,
- hold and confirm a booking through `POST /bookings {slotId}`,
- see its own bookings and notifications.

That is why phase B changes no API shape and why the legacy endpoints survive phase C, resolving to the launch club. `Tenancy:LaunchClubId` is the single place where "the app in the store has no club" is expressed, and it is deleted when the 2.1 build is retired. There is no calendar sunset (section 13).

### 10.5 Deploy

1. Deploy the phase B backend with the new schema and the migrations applied by the deploy step. Production does not migrate on startup by default; the `Database__MigrateOnStartup` flag stays off.
2. Run the verification queries: zero nulls in each tenant column, one club row, one pitch per club, `PitchSettings` pointed at the club, the `(PitchId, StartsAt)` unique index present and the old one gone.
3. Smoke test: the closed-testing player build books a slot, and the installed admin app loads schedule, bookings and settings.
4. Done. No maintenance window is needed for the schema itself; if one is scheduled anyway, it is for the deploy, not for the data.

### 10.6 Reversibility

Drop the new columns and tables, or restore the snapshot taken before the deploy. Both are trivial because the data is test data. Nothing here needs a rehearsed rollback beyond that snapshot.

## 11. App Store strategy per phase

### Phase A: player app, submitted and held

The player app is submitted on its own and held at manual release. It is not published in this phase. The Guideline 2.1 reply is rewritten to describe the single-venue build accurately: a booking app for one club's pitches. The earlier draft describes a multi-club marketplace, which is not what this build does. Shipping a reply that describes features the binary does not have is the kind of mismatch that turns a 2.1 question into a rejection.

**Gate:** Apple accepts the player app. Acceptance, not publication, releases the phase B deploy. Publishing is a separate switch that can be flipped whenever the product is ready, and nothing after phase A depends on it being flipped.

### Phase B: no store action

Backend only. The apps in the store and on TestFlight keep working by design. If this phase goes wrong, the failure is visible in the maintenance window, not in a review queue.

### Phase C: admin app submission, player app 2.2

The admin app submission is what Guideline 3.2 turns on. It needs all of the following in the build and in App Store Connect:

1. **Register Your Club on the login screen.** A visible, working path from an unauthenticated install to a submitted club request. Not a mailto link, not a dead button: a form that reaches `POST /club-requests`, states the two business day response, and gives the applicant a confirmation state.
2. **Co-branding from the backend.** Marmah 90 brand globally, club name and logo loaded from the login payload or `/admin/club`, nothing about any single club hardcoded.
3. **Metadata that reads as SaaS.** Name and subtitle positioning it as club and venue management software for sports clubs, not one club's internal tool. Screenshots that show the club header and the registration path.
4. **A demo account for review.** A working `CLUB_ADMIN` login for the launch club, with credentials supplied in App Review notes, plus the explanation that Marmah 90 is a multi-tenant platform for clubs with isolated administrative access per club and a companion player app. Alongside it, a second club: a real club, `ACTIVE`, visible in the player app's marketplace with zero published slots, described in the review notes as a newly onboarded partner that is not selling yet. Never a club named Demo Club or similar; a reviewer who opens a placeholder sees exactly the theatre this submission is trying to avoid.
5. **A real approval path behind the form.** Emad reviews submissions himself within the stated two business days (section 13). A registration flow that nobody reads is the thing a reviewer tests by submitting a request.

The player app 2.2 ships alongside with the marketplace.

**Gate for the submission:** the isolation tests and the role rename are green, `POST /club-requests` is live in production, the second real club is onboarded, and the two business day response is being met.

### Phase D: no store action

Portal only. Player and admin apps may take a maintenance release, but nothing in this phase gates them.

### Store facts to keep straight

- The admin app's bundle id `com.marmah90.admin` must stay eligible for the public store. Unlisted distribution is permanent and irreversible and must not be requested.
- The Enterprise Program is not a path and is not to be pursued.
- `ios.yml` builds and archives but deliberately does not upload. TestFlight upload and App Store submission are separate steps that need App Store Connect credentials present as repository secrets.

---

## 12. Risks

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

## 13. Decisions on the open questions

Every question raised in the previous revision is answered. Each answer is applied in the section named.

| Question | Decision | Applied in |
| --- | --- | --- |
| The first `SUPER_ADMIN` account | `youssefemad63.ye@gmail.com`, seeded as his own account through the existing seed configuration | 4.3, 8 |
| Multi-pitch clubs | Kafr El Regalt has exactly one pitch today. The `Pitch` entity is modelled in phase B with one default pitch seeded per club, because the later cost is the API and both clients, not the database. No pitch selector in the UI until a club has more than one active pitch | 4.2, 4.4, 8 |
| Logo at the admin submission | No club logo upload before the submission. The logo is a URL set by `SUPER_ADMIN` in phase C; upload stays in phase D | 6.3, 8, 11 |
| Approval criteria | Deliberately simple: club name, a phone that rings, a location, and a line recording who agreed to what. One checkbox, one text field, no document upload in C | 6.1 |
| Inactive clubs | Hidden from the marketplace, no new bookings, existing bookings stay valid and are never auto-cancelled, the player sees a contact-the-club note, the club admin keeps read access | 4.1 |
| One admin, several clubs | No. One `CLUB_ADMIN` belongs to exactly one club and there is no cross-club admin. A group owner arrives later as a level above Club, not as a multi-club login | 2.3, 4.3 |
| Sunset for the legacy endpoints | No calendar sunset. They stay until the store build is replaced by 2.2, then they go | 6.5, 10.4 |
| Scope of `/admin/users` | Only players who have booked at that club | 6.3 |
| Commission | Nothing decided about charging. When it is adopted, the rate in force is snapshotted onto each booking at creation so historical revenue cannot move | 4.1, 14 |
| Platform-wide announcements | No. Announcements are club-scoped only | 4.3, 6.3 |
| A second club for App Store review | Yes, a real club: `ACTIVE`, visible in the marketplace, zero published slots, described in the review notes as a newly onboarded partner not yet selling. Never a club named Demo Club | 11 |
| Who reviews club requests | Emad, with a stated two business day response shown on the form | 6.1, 11 |

### 13.1 Decisions from the phase B audit

Seven corrections the phase B audit raised, and the five questions it left open. All accepted, and all applied in the sections named.

| Item | Decision | Applied in |
| --- | --- | --- |
| The club context | Carries `ClubId` and `IsCrossTenant`. Club admin requests run club-scoped with an explicit club predicate on top; player requests and background jobs run cross-tenant, so a player keeps seeing their own bookings at every club | 5.3 |
| Where the context lives | `IClubContext` and `ClubContext` in `Marmah90.Data/Tenancy/`, because the architecture tests forbid Data depending on Repository, Services or WebAPI and the DbContext needs it for the filters | 5.3 |
| Live slot updates | SignalR group and FCM topic stay global by date for all of phase B and become club-scoped in phase C, when both apps ship together | 5.6, 9 |
| Player limits | Per club, because they are fields of the club's settings row. A player may hold one slot at each club | 4.5 |
| Venue naming | `PitchSettings.Name` stays the player-facing label through phase B; the club name becomes the marketplace label in phase C and the settings name is dropped there | 4.5, 9 |
| Migration verification | A migration smoke test against a throwaway PostgreSQL service in CI, as part of phase B, not a staging-only step | 9 |
| Production deploy gate | Only after phase A acceptance, with the closed-testing tester told to expect a restart | 9 |
| Announcement audience | Players with a booking at this club | 4.3, 6.3 |
| `/admin/users` | Filters by a join through bookings, not by a column, because the table has no club dimension today | 6.3 |

### 13.2 Still open

Two things remain genuinely undecided, and neither blocks A to D:

1. **Whether commission is charged at all, and on what basis.** The field, its nullability and the snapshot rule are settled; the commercial decision is not, and no billing code exists in any phase.
2. **The exact content of the phase D portal beyond the scope in section 7.3.** It is a new application, so its screens go through the approval gate (section 8.5) before anything is built.

Anything else that turns out to be undecided surfaces as a screen spec at that gate and is answered there, rather than being chosen silently in code.

## 14. Decision log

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
| Legacy endpoints resolve to `Tenancy:LaunchClubId` | Remove them at cutover | The 2.1 build is live and cannot be forced to update |
| Three migrations, add and backfill and enforce | One combined migration | Gives a point to inspect the data before a constraint makes a mistake fatal |
| Concurrent index builds, `SET NOT NULL` in the window | Rebuild indexes inside the window | Keeps the exclusive lock to the few statements that need it |
| Pre-launch, test data only: one migration per step, no phased backfill | A production-shaped rehearsal and a long cutover checklist | There is no real data to lose; that ceremony belongs to the first change after real clubs are booking |
| Plain `CREATE INDEX` in the phase B migration | `CREATE INDEX CONCURRENTLY` now | The tables hold test rows; concurrent builds become the rule once real bookings exist |
| Phase A submits and holds at manual release | Publish on acceptance | The point is to retire the 2.1 risk and prove the pipeline; publishing is a separate switch nothing depends on |
| `Pitch` entity in phase B, one pitch seeded per club | Add pitches when a club asks | The later cost is the API and both clients, not the database |
| Pitch selector only when a club has more than one active pitch | Always show a selector | A one-option selector is a question the user cannot answer differently |
| First `SUPER_ADMIN` seeded as `youssefemad63.ye@gmail.com` | A bootstrap endpoint or a first-run wizard | The seed mechanism already exists and adds no new attack surface |
| Approval criteria are name, a working phone, a location and a recorded agreement | Documents and verification checks | The first version of the queue should be openable by one person in two days, not a compliance process |
| No document upload in phase C | Upload at registration | Storage and moderation on the one flow that has to prove the platform is open |
| `/admin/users` limited to players who booked at that club | The whole player base | A club admin has no business reading the platform's user list |
| Commission rate snapshotted on the booking at creation | Read the club's current rate at report time | Otherwise historical revenue moves every time a rate changes |
| No platform-wide announcements | A super-admin broadcast | Club-scoped keeps the sender and the audience accountable to each other |
| A second real club for review, never a placeholder | A club named Demo Club | A reviewer can tell a placeholder from a partner, and that judgement is what the submission rests on |
| Club context carries `ClubId` and `IsCrossTenant` | One filter keyed on club alone | A player's bookings span clubs; a club-only filter would hide their own bookings at other clubs |
| Admin queries carry an explicit club predicate on top of the filter | Rely on the global filter alone | The intent is visible in the query, and a filter is easier to lose in review than a predicate |
| `IClubContext` lives in the Data assembly | Put it in Services and pass it down | The DbContext builds the filters and the architecture tests forbid Data depending upwards |
| Live topics stay global by date until phase C | Scope them in phase B | The shipped clients join by date; scoping in B is a client-visible break for no gain with one club |
| Player limits are per club | Keep them global per player | They are fields of the settings row the club admin edits; a global limit would contradict the screen |
| `PitchSettings.Name` survives phase B, dropped in phase C | Drop it in B | `/pitch` returns it and the installed player build displays it |
| Migration smoke test in CI from phase B | Staging-only verification | The test host uses `EnsureCreated()`, so nothing else exercises the migrations |
| Production deploy only after phase A acceptance, tester warned | Deploy on the code being ready | A rejection would leave the backend migrated while the store build is blocked |

---

## 15. What this document does not cover

- Pricing strategy, commission policy, or any commercial terms.
- Server sizing, hosting changes, or the deploy pipeline beyond what exists.
- Store listing copy and screenshots, beyond the requirements in section 11.
- Any account ownership question. It is out of scope by decision.
