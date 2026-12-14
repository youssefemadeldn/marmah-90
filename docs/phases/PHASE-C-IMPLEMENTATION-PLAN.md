# Phase C Implementation Plan: multi-tenant API, role rename, both clients, admin app submission

**Status:** plan only. No code written, no branch with code.
**Audited against:** `77fab27`, the head of `phase-b/tenancy-foundation`, which is also what `staging` runs. Phase B is not merged into `main`; this plan is cut from the phase B branch so it does not silently assume a merge.
**Phase:** C, per section 9 of the master design, with the API surface from section 6, the claim set and policies from section 5, and the client rules from sections 7 and 8.
**Rule for the reader:** every claim below about current code was read from the files named. Where the master design assumes something the code does not support, section 1.11 says so and records the correction the plan is built on.

Phase C turns the single-club API into a multi-tenant one without breaking the build that is already on phones, renames the roles in one coordinated change across the database, the token, the policies and both apps, adds the club onboarding surface and the super-admin API, and submits the admin app. The player app gains the marketplace. The public player endpoints of the 2.1 build keep answering exactly as they do today.

---

## 1. Targeted audit

### 1.1 Authentication and claims

| File | Lines | Current shape | Phase C change |
| --- | --- | --- | --- |
| `backend/Marmah90.Services/Infrastructure/JwtTokenService.cs` | 16-26 | Builds five claims: `sub`, `nameidentifier`, `email`, `name`, `role = user.Role.ToString()` | Add `club_id` when `user.ClubId` is set. This file stays the only claim builder: login and refresh both call it, so the claim cannot drift |
| `backend/Marmah90.WebAPI/Extensions/IdentityServiceExtension.cs` | 30-76 | `TokenValidationParameters` with `RoleClaimType = ClaimTypes.Role`, a query-string token reader for `/hubs/slots`, and one policy | Add `Policies.ClubAdmin` and `Policies.SuperAdmin`, drop `Policies.Admin`, keep the hub reader path unchanged |
| same | 74-79 | `.AddPolicy(Policies.Admin, p => p.RequireRole("Admin"))` and `public const string Admin = "Admin"` | Replaced by the two new policies; `ClubAdmin` requires the role and a non-empty `club_id` claim, so it fails closed |
| `backend/Marmah90.WebAPI/Helpers/ClaimsExtensions.cs` | 5-10 | `GetUserId()` only | Add `GetClubId()` returning `Guid?` and `GetRole()`, both reading the validated claims, never the request |
| `backend/Marmah90.Services/Services/AuthService/Dtos/AuthDtos.cs` | 38-44 | `AuthResultDto { AccessToken, RefreshToken, User }` | Add a nullable `Club` object per design 5.5; `SUPER_ADMIN` gets null |

### 1.2 Tenancy context and middleware

| File | Lines | Current shape | Phase C change |
| --- | --- | --- | --- |
| `backend/Marmah90.WebAPI/Middleware/TenancyMiddleware.cs` | 22-38 | Sets `LaunchClubId` from configuration on every request, and decides cross-tenant by a **route split**: paths whose third segment is `admin` are club-scoped, everything else is cross-tenant | Replace the route split with the claim: a `CLUB_ADMIN` request sets that club and is club-scoped; a player request and a `SUPER_ADMIN` request set cross-tenant. The file's own comment already says this is what phase C does |
| `backend/Marmah90.Data/Tenancy/IClubContext.cs`, `ClubContext.cs` | all | Scoped, `ClubId` plus `IsCrossTenant` | Unchanged |

The route split is the one piece of phase B that exists only because there was no claim. It goes away, and with it the possibility of a club-scoped path running cross-tenant because its URL did not match the heuristic.

### 1.3 Roles, users and the constraint that is missing

| File | Lines | Current shape | Phase C change |
| --- | --- | --- | --- |
| `backend/Marmah90.Data/Enums/Enums.cs` | 3 | `public enum UserRole { Player, Admin }` | `{ PLAYER, CLUB_ADMIN, SUPER_ADMIN }` |
| `backend/Marmah90.Data/Configurations/Configurations.cs` | 13-16 | `Role` stored as a string, max 20, indexed; `ClubId` indexed; FK to `Clubs` restrict | Unchanged; the stored strings change with the enum, and the check constraint is added in the migration |
| `backend/Marmah90.Data/Entities/AppUser.cs` | 20-26 | `Role` default `Player`, `ClubId` nullable, comment saying the constraint is phase C | Comment updated; the constraint arrives in M1 |

There is no `AspNetUsers` role-and-club constraint today, by design (phase B closed with roles still `Admin` and `Player`). Staging holds 2 `Admin` rows both with a `ClubId`, and 247 `Player` rows all with `ClubId` null, so the data already satisfies the constraint the rename will add.

### 1.4 API surface today, and what C adds

Existing controllers, all under `api/v{version}`:

| Controller | Route prefix | Policy today |
| --- | --- | --- |
| `AuthController` | `auth` | anonymous |
| `PitchController` | `pitch` | `[Authorize]` |
| `MeController`, `NotificationsController` | `me`, `me/notifications` | `[Authorize]` |
| `SlotsController` | `slots` | `[Authorize]` |
| `BookingsController` | `bookings` | `[Authorize]` |
| `AdminSlotsController`, `AdminVenueHistoryController`, `AdminBookingsController`, `AdminSettingsController`, `AdminUsersController`, `AdminAnnouncementsController` | `admin/...` | `[Authorize(Policy = Policies.Admin)]`, six occurrences at `AdminControllers.cs` lines 20, 57, 70, 94, 107, 120 |

Phase C adds, exactly as design 6.1 to 6.4 lists: `POST /club-requests`, `GET /clubs`, `GET /clubs/{clubId}`, `GET /clubs/{clubId}/slots`, `GET /clubs/{clubId}/slots/days`, `GET /admin/club`, `PUT /admin/club`, and the ten `/super-admin` endpoints. Nothing else is added, and no existing route is renamed.

### 1.5 Clubs and pitches as they already stand

`Club` and `ClubConfiguration` already carry every column design 4.1 lists: `Name`, `NameAr`, `LogoUrl`, `Description`, `AddressLine`, `City`, `Latitude`, `Longitude`, `ContactPhone`, `Status` (string, `PENDING`/`ACTIVE`/`INACTIVE`), `CommissionRate` (5,4), `SettingsJson` (jsonb), `CreatedAt`, `UpdatedAt`, with an index on `Status`. `Pitch` carries `Id`, `ClubId`, `Name`, `NameAr`, `IsActive`, `CreatedAt`.

What the table does **not** carry is what design 6.1 puts on it: the club request's `ContactName`, `ContactEmail` and free-text `Note`. See 1.11, item 1.

### 1.6 The venue label, which C has to remove

| File | Lines | Current shape | Phase C change |
| --- | --- | --- | --- |
| `backend/Marmah90.Data/Entities/PitchSettings.cs` | 3-20 | `Name` and `NameAr` are the player-facing venue label, still used by the 2.1 build through `/pitch` | Dropped in M3, after player 2.2 reads the club object |
| `backend/Marmah90.Services/Services/SettingsService/SettingsService.cs` | 20-31 | `GetPitchInfoAsync` picks `NameAr` or `Name` by request culture | Returns the club's name instead |
| `backend/Marmah90.Services/Services/SettingsService/Dtos/*.cs` | 3-10 | `PitchInfoDto.Name` | Unchanged shape: the field stays and carries the club name, so the legacy endpoint keeps its contract |

### 1.7 Live updates

| File | Lines | Current shape | Phase C change |
| --- | --- | --- | --- |
| `backend/Marmah90.Services/Services/SlotService/SlotEvents.cs` | 19 | `TopicFor(DateOnly) => $"slots-{date:yyyy-MM-dd}"`, used for both the SignalR group and the FCM topic | `TopicFor(Guid clubId, DateOnly)` and `slots-{clubId}-{yyyy-MM-dd}` on both channels, in one change |
| `backend/Marmah90.WebAPI/Hubs/SlotsHub.cs` | 25-45 | `JoinDay(date)` and `LeaveDay(date)`, capped at 10 groups per connection | `JoinDay(clubId, date)` and `LeaveDay(clubId, date)`; the club comes from the token where one exists, and the hub rejects a club the caller is not entitled to |
| `player_app/lib/core/live/live_slots_service.dart` | 26, 80, 101 | Joins `slots-yyyy-MM-dd` | Joins `slots-{clubId}-yyyy-MM-dd` |
| `player_app/lib/core/push/push_service.dart` | 47 | Subscribes to the date topic | Subscribes to the club-scoped topic |
| `admin_app/lib/core/live/live_slots_service.dart` | 26, 36, 80 | Joins `slots-yyyy-MM-dd` | Joins its own club's topic, from the login payload |

### 1.8 Clients

**Admin app.** `admin_app/lib/features/auth/data/models/auth_response.dart:20` gates on `role == 'Admin'`, and `auth_repository_impl.dart:21` turns a failed gate into `ForbiddenFailure('NOT_ADMIN')` at login. The moment the backend issues `CLUB_ADMIN`, every installed admin build refuses to sign in. That is the hard ordering constraint of this phase: admin 1.1 must be installed on the staff phones before or with the backend change, never after.

**Player app.** `player_app/lib/features/` holds `auth`, `bookings`, `notifications`, `profile`, `slots`; the API layer is `core/network/api_manager.dart` with `dio_factory.dart`. There is no club concept anywhere: the home screen shows one venue's days, and `home_screen.dart:131` compares the push topic against `slots-$date`. The marketplace is a new feature folder, not a change to an existing one.

### 1.9 Tests that exist and will change

The suite on the branch has 23 test files: `Architecture/ArchitectureLayeringTests.cs`, `Migrations/MigrationSmokeTests.cs`, and 21 under `Unit/`, including `AuthFlowTests`, `ApiShapeTests` (six fixtures captured from `main`), `ClubScopedReadTests`, `ClubScopedSettingsTests`, `AdminUserScopeTests`, `PlayerLimitsPerClubTests`, `SlotsHubTests`, `SlotEventsTests`, and the two-club helper `Common/SecondClub.cs`.

`AuthFlowTests` asserts the role claim and will change with the rename. `ApiShapeTests` pins the legacy endpoints and must stay green unchanged, because design 6.5 keeps them. `SecondClub.cs` already builds a second club for tests, which is the fixture the isolation tests need. `SlotsHubTests` asserts the group name and changes with the topic.

### 1.10 CI

`.github/workflows/backend-ci.yml` starts a PostgreSQL service and runs `MigrationSmokeTests`, which applies the real migrations to a throwaway database. The three phase C migrations join that set automatically. The walk workflow runs on `staging` and covers both apps on emulators.

### 1.11 Where the audit corrects the master design

1. **The club request's own fields are not on the `Club` entity.** Design 6.1 decides that `POST /club-requests` creates the `Club` row as `PENDING` and stores the applicant's details on that row (`ContactName`, `ContactEmail`, a free-text note), explicitly rejecting a separate `ClubRequest` table. Design 4.1's column list does not include those three columns, and neither does the code. The plan takes 6.1's decision as the newer one and adds `ContactName varchar(100) null`, `ContactEmail varchar(200) null` and `Note varchar(1000) null` to `Clubs` in M1. Without them the approval queue has nowhere to put what the applicant typed.
2. **Design 5.2 counts six `Admin` policies; the code has six.** Confirmed at `AdminControllers.cs` lines 20, 57, 70, 94, 107, 120. No correction, recorded because the count matters when checking the rename is complete.
3. **Design 5.4 assumes the player endpoints do not gate on the role.** Confirmed: `PitchController`, `SlotsController`, `BookingsController`, `MeController` and `NotificationsController` all carry plain `[Authorize]`. That is what lets the 2.1 build survive the rename for the 15 minutes its old tokens live.
4. **Design 6.3 marks the `/admin` surface as phase B.** It is built: all six admin controllers are club-scoped today through the route split, which is why the split can be replaced by the claim without touching the controllers.
5. **`GET /pitch` must keep returning `Name`.** Design 6.5 keeps the legacy endpoints working, and design 9 says `PitchSettings.Name` is dropped in C. Both hold: the column goes, the DTO field stays and is filled from the club. Recorded because "drop the name" reads as if the endpoint changes shape, and it must not.

---

## 2. Ordered change list

Fourteen work items. Each one compiles on its own; the order is the order to do them, because each depends on the one before. Two items are not independently deployable and the plan says so where it matters: C1 to C5 go to an environment together, and C11 waits for both apps.

### C1. Roles in the domain

**Change:** `UserRole` in `backend/Marmah90.Data/Enums/Enums.cs:3` to `{ PLAYER, CLUB_ADMIN, SUPER_ADMIN }`. Every reference updated: `AuthService` (registration defaults, login), `UserService` (the admin list and block paths), `BootstrapSeeder`, `MockDataSeeder`, the test hosts and fixtures.

Deleting the old member names makes every leftover a compile error rather than a silent `role == "Admin"` comparison that never matches again. That is the whole point of doing it as one item.

**Verified by:** the build. Nothing else can be checked until M1 runs, because the database still holds `Player` and `Admin`.

### C2. The club claim and the login payload

**Change:** `JwtTokenService.CreateAccessToken` adds `new("club_id", user.ClubId.ToString())` when `ClubId` is not null. `ClaimsExtensions` gains `GetClubId()` (parses the claim, returns null when absent) and `GetRole()`. `AuthResultDto` gains `Club` (`ClubSummaryDto`: id, name, nameAr, logoUrl, status), filled by `AuthService` for a `CLUB_ADMIN` and null for everyone else.

`club_id` is read from the user row at login and at refresh, never from the request. The token service is still the only place that builds claims.

**Verified by:** `AuthFlowTests` extended: a `CLUB_ADMIN` token carries `club_id`; a `PLAYER` and a `SUPER_ADMIN` token do not; the login payload carries the club object for a club admin and null otherwise.

### C3. Policies

**Change:** `Policies` in `IdentityServiceExtension.cs` becomes `ClubAdmin = "ClubAdmin"` and `SuperAdmin = "SuperAdmin"`, with `Policies.Admin` deleted. `ClubAdmin` requires the role **and** a non-empty `club_id` claim:

```csharp
.AddPolicy(Policies.ClubAdmin, p => p.RequireRole("CLUB_ADMIN").RequireClaim("club_id"))
.AddPolicy(Policies.SuperAdmin, p => p.RequireRole("SUPER_ADMIN"));
```

The six `[Authorize(Policy = Policies.Admin)]` attributes in `AdminControllers.cs` (lines 20, 57, 70, 94, 107, 120) move to `Policies.ClubAdmin`. The new super-admin controller of C7 uses `Policies.SuperAdmin`.

**Verified by:** a test per policy: a `CLUB_ADMIN` token without a `club_id` claim is refused (fails closed), a `PLAYER` token is refused on `/admin`, a `SUPER_ADMIN` token is refused on `/admin` and allowed on `/super-admin`.

### C4. The middleware reads the claim instead of the route

**Change:** `TenancyMiddleware` replaces `IsClubAdminRequest(path)` with the claim:

- a `CLUB_ADMIN` request sets `SetClub(club_id)` and is club-scoped;
- an unauthenticated request and a `PLAYER` request are cross-tenant (the player endpoints resolve the club from the slot, not from the token);
- a `SUPER_ADMIN` request is cross-tenant.

The route heuristic and its comment are deleted. The middleware keeps its position ahead of everything that queries.

**Verified by:** `ClubScopedReadTests` extended with a request whose path is not under `/admin` but whose token is a `CLUB_ADMIN`, asserting it is club-scoped, and the reverse for a super admin hitting `/admin`.

### C5. Migration M1: rename the roles, constrain the user row, open the club request fields

One migration, `RenameRolesAndConstrainUsers`, in this order inside `Up`:

1. `UPDATE "AspNetUsers" SET "Role" = 'CLUB_ADMIN' WHERE "Role" = 'Admin';`
2. `UPDATE "AspNetUsers" SET "Role" = 'PLAYER' WHERE "Role" = 'Player';`
3. `ALTER TABLE "Clubs" ADD COLUMN "ContactName" varchar(100) NULL, ADD COLUMN "ContactEmail" varchar(200) NULL, ADD COLUMN "Note" varchar(1000) NULL;`
4. `ALTER TABLE "AspNetUsers" ADD CONSTRAINT "CK_AspNetUsers_Role_Club" CHECK (("Role" = 'CLUB_ADMIN' AND "ClubId" IS NOT NULL) OR ("Role" IN ('PLAYER','SUPER_ADMIN') AND "ClubId" IS NULL));`

Renaming before constraining is the design's own rule (section 4.2 of the master design, section 9 phase C): the constraint is never evaluated against an `Admin` row that has a club.

`Down` reverses in the opposite order, and it is honest about what it cannot restore: it renames `CLUB_ADMIN` back to `Admin` and `PLAYER` back to `Player`, drops the constraint and the three columns. Any `SUPER_ADMIN` row created in phase C would have no equivalent in the old scheme, so `Down` fails loudly rather than guessing.

**Verified by:** `MigrationSmokeTests` applies it to a throwaway PostgreSQL and asserts the constraint rejects a `CLUB_ADMIN` with a null `ClubId` and a `PLAYER` with a club.

### C6. The club admin's own club

**Add:** `AdminClubController` at `api/v{version}/admin/club`, `[Authorize(Policy = Policies.ClubAdmin)]`:

- `GET /admin/club` returns the caller's club: name, nameAr, description, address, city, contact phone, logo URL, status.
- `PUT /admin/club` accepts **only** name, nameAr, description, addressLine, city, contactPhone. Status, commission rate and logo URL are not in the DTO, so a club admin cannot reach them; logo is a `SUPER_ADMIN` field until phase D adds upload.

**Verified by:** a club admin of club A editing its own club, and a `PUT` carrying `status` being ignored (the DTO has no such property, and a test asserts the value is unchanged after the call).

### C7. The super-admin API

**Add:** `SuperAdminClubsController` and `SuperAdminAdminsController` under `api/v{version}/super-admin`, `[Authorize(Policy = Policies.SuperAdmin)]`, plus `SuperAdminClubService` and `SuperAdminAdminService` in `Marmah90.Services`:

| Endpoint | Behaviour |
| --- | --- |
| `GET /super-admin/clubs` | every club, any status, filterable by status and city |
| `POST /super-admin/clubs` | creates a club directly, `ACTIVE` or `INACTIVE`, with a pitch and a settings row, because a club without them cannot take bookings |
| `GET /super-admin/clubs/{id}` | the full record, including `CommissionRate` and `SettingsJson` |
| `PUT /super-admin/clubs/{id}` | any field, including status, commission and logo URL |
| `GET /super-admin/club-requests` | the `PENDING` queue |
| `POST /super-admin/club-requests/{id}/approve` | `PENDING` to `ACTIVE`, and optionally provisions the first club admin |
| `POST /super-admin/club-requests/{id}/reject` | `PENDING` to `INACTIVE` with a reason recorded in `Note` |
| `POST /super-admin/club-admins` | creates a `CLUB_ADMIN` bound to a club, one-time password by email |
| `GET /super-admin/club-admins?clubId=` | the admins of one club |

Every write is audit logged with actor, club and change, per design 6.4. The audit sink is a new `AuditLog` table in M2 (actor id, club id, action, payload jsonb, timestamp), because there is nowhere to write it today.

**Verified by:** a test that creates a club through the API, approves a pending request, provisions an admin, and signs in as that admin to confirm the `club_id` claim points at the new club.

### C8. Register Your Club

**Add:** `ClubRequestsController` at `api/v{version}/club-requests`, **anonymous**, rate limited with `RateLimitingExtension.AuthPolicy` (the same limiter the auth endpoints use):

- `POST /club-requests` takes club name, contact phone, location (address line and city), contact name, contact email and a free-text note. It creates the `Club` row with `Status = PENDING`, and a pitch and settings row so approval does not have to create them.
- It returns 201 with the club id and the two-business-day commitment text the form shows.

The same DTO validates: name 2-100, phone through the existing `PhoneNormalizer`, city 2-100, note 0-1000.

**Verified by:** a test that posts a request, sees a `PENDING` club that the player marketplace does not list, and that the sixth call inside a minute gets 429.

### C9. The player marketplace endpoints, and the club on a booking

**Add:** `ClubsController` at `api/v{version}/clubs`, `[Authorize]`:

- `GET /clubs` — `ACTIVE` clubs only: id, name, nameAr, logoUrl, description, city.
- `GET /clubs/{clubId}` — one `ACTIVE` club's profile; a `PENDING` or `INACTIVE` club answers 404, not 403.
- `GET /clubs/{clubId}/slots?date=` and `GET /clubs/{clubId}/slots/days?from=&to=` — the same services the legacy endpoints call, with the club taken from the route and the context set cross-tenant for the duration of the call.

**Change:** the booking confirmation payload (`BookingDetailsDto`) gains `clubName` and `clubLogoUrl` so the player can see which club they booked with. `POST /bookings` keeps its `{slotId}` shape; the club comes from the slot server-side.

**Verified by:** a two-club test: `GET /clubs` lists only the active one, slots for club B are not returned under club A's route, and a booking's payload carries the right club name.

### C10. Club-scoped live topics

**Change:** `SlotEvents.TopicFor(Guid clubId, DateOnly date)` returns `slots-{clubId}-{yyyy-MM-dd}` and is used for both the SignalR group and the FCM topic in the same call. `SlotsHub.JoinDay(clubId, date)` / `LeaveDay(clubId, date)` take the club; the hub refuses a club the caller cannot read (a player may join any active club's day, a club admin only its own).

**Why here and not earlier:** the topic name is what the shipped apps join by, so it moves in the same release as both apps. The backend is deployed first with the new name, and for the minutes between the backend deploy and the app rollout the old apps stop receiving live pokes and still get correct data from REST on the next pull. That window is accepted, and it is why this ships to staging, both apps, then production in that order.

**Verified by:** `SlotsHubTests` and `SlotEventsTests` updated to the new name, plus a test that a club admin cannot join another club's group.

### C11. Drop the venue label

**Change:** migration M3 drops `PitchSettings.Name` and `PitchSettings.NameAr`; `SettingsService.GetPitchInfoAsync` returns the club's name for `PitchInfoDto.Name`; the admin settings screen stops showing the two fields.

**Why last:** the 2.1 player build reads that name through `/pitch`, and player 2.2 reads the club object instead. Dropping the column before 2.2 is on the tester's phone removes the only label the old build has.

**Verified by:** `ApiShapeTests`' `pitch.json` fixture still matching after the drop, which is the check that the endpoint kept its contract while the column went away.

### C12. Admin app 1.1

**Change:**

- `auth_response.dart:20` `isAdmin` becomes `role == 'CLUB_ADMIN'`; `auth_repository_impl.dart:21` keeps refusing anything else, with the error code renamed `NOT_CLUB_ADMIN`.
- The login payload's `club` object becomes the header identity: club name and logo in the app bar, replacing the hardcoded Marmah 90 mark, per design 8.3.
- `GET /admin/club` on resume, so a renamed club shows up without a re-login.
- A Register Your Club screen, reachable from the sign-in screen, posting to `/club-requests` and showing the two-business-day commitment.
- Live topics move to `slots-{clubId}-{yyyy-MM-dd}` using the club from the login payload.
- Version 1.1.0+13.

**Verified by:** the emulator walk suite gains goals for the rename (a `CLUB_ADMIN` signs in and lands on the board) and for Register Your Club (submit, see the confirmation). Both run on staging before the app is distributed.

### C13. Player app 2.2

**Change:**

- A new `features/clubs` with a marketplace list (`GET /clubs`), a club profile (`GET /clubs/{clubId}`) and per-club slots (`/clubs/{clubId}/slots`, `/clubs/{clubId}/slots/days`). The home screen becomes the club list, and the existing slots screen takes a club.
- Live topics move to the club-scoped name; `push_service.dart:47` and `live_slots_service.dart` follow.
- The booking card and confirmation show the club name and logo from the payload.
- Version 2.2.0+14.

**Verified by:** emulator goals for browsing two clubs, booking at the second one, and the booking card showing the right club.

### C14. Tests and CI

**Add:** `ClubAdminIsolationTests` (one case per admin controller, asserting 404 or 403 for another club's ids), `SuperAdminTests`, `ClubRequestTests`, `MarketplaceTests`, `RoleRenameTests`. **Change:** `AuthFlowTests`, `SlotsHubTests`, `SlotEventsTests`, and the fixtures that name a role. **Keep unchanged:** `ApiShapeTests` and its six fixtures, which are the proof that the legacy surface did not move.

CI needs nothing new: `backend-ci.yml` already runs the migration smoke test, and the walk workflow already covers both apps on staging.

---

## 3. Migrations

Three, in this order, all additive except the last.

### M1 `RenameRolesAndConstrainUsers`

Renames the two stored role values, adds the three club request columns and the role-and-club check constraint, in that order (C5). Destructive only in the sense that `Admin` and `Player` stop existing as values; the row set is untouched.

### M2 `AddAuditLog`

Creates `AuditLog`: `Id` uuid PK, `ActorUserId` uuid null (set null on user delete), `ClubId` uuid null, `Action` varchar(100), `Payload` jsonb, `CreatedAt` timestamptz, with an index on `(ClubId, CreatedAt)`. Super-admin writes of C7 write to it. No FK to `Clubs` on `ClubId`: an audit row must outlive the club it describes, and a restrict FK would block deleting a club, which is not an operation phase C offers anyway.

### M3 `DropPitchSettingsName`

Drops `PitchSettings.Name` and `NameAr` (C11). Runs last, after both apps read the club object.

**What EF Core needs help with:** the constraint in M1 and the two `UPDATE`s are raw `migrationBuilder.Sql`; EF has no way to express a conditional check constraint or a value rename. The snapshot must be regenerated after M1 so the model matches, and `Club` gains `ContactName`, `ContactEmail` and `Note` as mapped nullable properties with their lengths in `ClubConfiguration`.

**Where this is destructive:** M3 drops two columns that hold the venue label. It is the only irreversible step, and the rollback section treats it as such.

## 4. Tests

### 4.1 New

| Test file | What it proves |
| --- | --- |
| `Unit/RoleRenameTests.cs` | the enum has exactly three members; a login issues the renamed role; the stored values in a seeded database are `PLAYER` and `CLUB_ADMIN` |
| `Unit/ClubAdminIsolationTests.cs` | for each of the six admin controllers, a `CLUB_ADMIN` of club A gets 404 or 403 for a club B id: schedule, slots by id, bookings by id, users block, announcements, settings, venue history |
| `Unit/SuperAdminTests.cs` | create a club, approve a pending request, provision an admin, sign in as that admin and see its own club in the token |
| `Unit/ClubRequestTests.cs` | intake validation, `PENDING` visibility, the rate limit, and that a rejected request never becomes visible to players |
| `Unit/MarketplaceTests.cs` | `GET /clubs` lists active clubs only; `GET /clubs/{id}` 404s for pending and inactive; slots resolve per club |
| `Unit/LiveTopicTests.cs` | both channels carry `slots-{clubId}-{date}`, and a club admin cannot join another club's group |

### 4.2 Changed

`AuthFlowTests` (claims and the login payload), `SlotsHubTests` and `SlotEventsTests` (topic name), `ClubScopedReadTests` (the middleware no longer splits by route), and every fixture that names a role.

### 4.3 Deliberately unchanged

`ApiShapeTests` and its six fixtures: `pitch`, `slots`, `slots-days`, `bookings-mine`, `admin-settings`, `admin-schedule`. They pin the legacy surface, and design 6.5 keeps that surface alive. If one of them has to change, the phase has broken the 2.1 build.

## 5. Verification on staging

In this order, and the phase stops at any step that fails:

1. **Baseline.** Capture the six legacy endpoints with a player token and an admin token, before deploying, exactly as phase B did. The admin token is the last `Admin` token the old build will ever mint.
2. **Snapshot.** `pg_dump` the staging database immediately before the deploy, and report the file name and size.
3. **Deploy.** The backend with C1 to C10 and M1 and M2. Read the startup log and confirm M1 and M2 applied, no errors, `/health` 200.
4. **Counts.** Roles in `AspNetUsers` are exactly `PLAYER` (247) and `CLUB_ADMIN` (2); no row violates the new constraint; the three club request columns exist; `AuditLog` exists.
5. **Legacy diff.** Re-run the six endpoints and diff against the baseline. All six must be byte-identical apart from the envelope timestamp. The admin endpoints are now called with a `CLUB_ADMIN` token, which is the point: the same request, the same answer.
6. **Isolation probe.** With the `SecondClub` fixture data on staging, call every admin endpoint with club A's token and club B's ids and record the status codes.
7. **Super-admin flow.** Create a third club through the API, submit a club request anonymously, approve it, provision its admin, sign in as that admin, and list the clubs as a player: the new club appears, the pending one never does.
8. **Walks.** The admin 1.1 and player 2.2 emulator goals on staging, including Register Your Club and a booking at the second club.
9. **Restart.** Restart the container: no migrations applied, counts unchanged, health 200.
10. **M3.** Only after both apps are on the tester's phone and on staging: deploy M3, re-run the six legacy endpoints, and confirm the `pitch` fixture still matches.

## 6. Rollback

- **Before M1:** the snapshot is the rollback.
- **After M1, before M3:** `Down` of M1 restores the two role values and drops the constraint and the three columns. The old admin app works again as soon as the backend is back.
- **After M3:** the two dropped columns are not recoverable from the migration; the snapshot is the only rollback, and restoring it discards everything written since. That is why M3 is last and separate.
- **The apps cannot roll back on their own.** An admin 1.1 install refuses an `Admin` role token, so rolling the backend back requires re-installing the old admin build on the staff phones. That artifact must be kept: `build-apks.yml` publishes it, and the previous release stays downloadable.

## 7. Exit criteria, mapped to the master design

| Master design phase C exit criterion | How this plan satisfies it | How it is verified |
| --- | --- | --- |
| A `CLUB_ADMIN` token from club A gets 404 or 403 for every club B id, on every endpoint | C3, C4, C6 and the explicit club predicates that phase B already put in the admin services | `ClubAdminIsolationTests`, one case per controller, plus staging step 6 |
| A `PLAYER` token cannot reach any `/admin` or `/super-admin` endpoint | C3 policies | policy tests in C3 and `ClubAdminIsolationTests` |
| The first `SUPER_ADMIN` can create a club, approve a pending request and provision a club admin through the API alone | C7 | `SuperAdminTests`, and staging step 7 end to end |
| The admin app is submitted to the public App Store | C12 and the submission itself | the submission is in the repository's own evidence; acceptance is tracked as an external gate, the way phase A's acceptance is |
| Player app 2.2 lists at least two clubs on staging: Kafr El Regalt and the second onboarded club | C9 and C13 | staging step 7 creates the second club, step 8 walks the marketplace |
| Roles are `PLAYER`, `CLUB_ADMIN`, `SUPER_ADMIN` in database, token, policies and both apps, in one coordinated change with its own migration | C1, C2, C3, C5, C12, C13 | `RoleRenameTests`, the token tests, and both app walks |
| `club_id` in the token, `ClubAdmin` and `SuperAdmin` policies, isolation on by default | C2, C3, C4 | the policy tests and the isolation suite |
| Live updates are club-scoped in the SignalR group and the FCM topic together | C10 | `LiveTopicTests`, and both app walks receiving a live poke |
| `PitchSettings.Name` and `NameAr` are dropped | C11 and M3 | the `pitch` fixture still matching after M3 |
| The 2.1 build keeps working | design 6.5, and the legacy endpoints resolving to `Tenancy:LaunchClubId` | `ApiShapeTests` unchanged, and staging step 5 |

## 8. What this phase depends on

**On phase B.** Everything. C1 changes an enum that only exists in phase B's shape, C4 replaces a middleware phase B introduced, C6 to C10 read `ClubId` columns phase B added, and M1 alters a `Clubs` table phase B created. The branch must be cut from `phase-b/tenancy-foundation`, which is what this plan's branch does, and phase B must be on `main` before phase C is merged, or the two land as one very large merge.

**On Apple.** Design 9 gates the phase B *production* deploy on phase A acceptance. Phase C's own rollout order says "backend to production, then both app releases submitted in the same week", so the same gate applies again: nothing of C reaches production until phase A is accepted and phase B is deployed there. If Apple has not accepted, C can be built and verified entirely on staging and stopped there, which is the state phase B is in today.

**On his go, not on Apple's acceptance alone.** Production is frozen until every phase of the design is finished. He has said there is no production deploy until then, and the production cutover of phase B and of phase C happens at the end of the design, on his explicit word. Apple's acceptance is one condition inside that larger one, not the gate on its own. Nothing in this plan assumes a production deploy at the end of phase C: the phase can be built, verified and left on staging.

**On the admin app reaching the phones before the backend.** This is the one ordering inside the phase that cannot be reordered. The rename invalidates every installed admin build at login, so admin 1.1 goes to TestFlight and onto the staff phones first, or in the same hour as the backend deploy.

## 9. Risks and open items

- **The old admin build is a hard dependency.** If staff phones are not updated before the backend rename, they cannot sign in. Mitigation is TestFlight first and a same-day deploy; the residual risk is a phone that is offline during the window.
- **A 15-minute window for old player tokens.** They carry `role = "Player"`, and the player endpoints do not gate on the role, so they keep working until they expire. A refresh after the rename issues `PLAYER`. No action needed, recorded so nobody "fixes" it with a role gate.
- **Two clubs are required to verify C.** The isolation tests need a second club in the fixture, which `Common/SecondClub.cs` already provides; staging needs a real second club for the marketplace and the super-admin flow, created in staging step 7.
- **The audit log has no reader in phase C.** It is written and never displayed; the portal in phase D is its first reader. That is deliberate: writing it later would lose the history of exactly the operations that matter.
- **Rate limiting on `/club-requests`** reuses the auth policy, which is per-IP. A determined applicant behind a shared address can exhaust it; the fix, if it ever matters, is a per-email limiter, and it is not worth building before anyone has applied.
- **Commission is stored and never charged.** `CommissionRate` is editable by a super admin and read by nothing. Design 4.1 says so; this phase does not change it.
- **Logo upload is phase D.** `PUT /admin/club` deliberately cannot set `LogoUrl`; only a super admin can, until object storage exists.
- **The `SUPER_ADMIN` bootstrap.** The first super admin cannot be created through the API, because the API needs one to exist. M1 leaves the two `CLUB_ADMIN` rows alone, and the first `SUPER_ADMIN` is created by a documented one-off: a SQL insert with a known password hash, or a seeding path in `BootstrapSeeder` guarded by configuration. This plan takes the `BootstrapSeeder` route, gated on a `Tenancy:FirstSuperAdminEmail` setting that is absent everywhere except the first deploy, and it is deleted once used.

---

## 10. What in phase C cannot be executed as the design describes

Five things, all of them decisions or wording in the design rather than gaps in the code. He has since ruled on all five and the design was corrected in place in the same commit as this note, so this section is kept as the record of what was found, not as a list of open items:

1. **The admin app's distribution contradicts itself.** Section 9's deliverables say "Admin app 1.1 ... submitted to the public App Store" and its exit criteria say "The admin app is accepted on the public App Store". The rollout paragraph of the same section says "The admin app is not on the public store, so its old builds can be replaced without review delay". Both cannot hold. The plan takes the reading that the second sentence describes today and the first two describe the goal: C ends with the admin app submitted, and until then it reaches staff through TestFlight and direct installs. If that is right, the rollout paragraph needs a line saying that after C the app *is* on the store and the next breaking change pays review latency. Emad should confirm which reading he wants, because it decides whether the phase ends at "submitted" or at "accepted".

2. **The club request's fields are missing from the Club entity in the design.** Design 6.1 puts `ContactName`, `ContactEmail` and a free-text note on the club row and rejects a separate request table; design 4.1's column list does not have them. The plan adds them in M1 (1.11, item 1). The design text should be corrected to match, otherwise the next reader will build a `ClubRequest` table that 6.1 explicitly rejects.

3. **`PitchSettings.Name` is dropped in C, and `/pitch` must keep returning `Name`.** Design 9 says drop it; design 6.5 says the legacy endpoint keeps working unchanged. The plan keeps the DTO field and fills it from the club, which satisfies both, but the design should say so rather than leaving it to be discovered during the work.

4. **"The admin app is accepted on the public App Store" is not verifiable from the repository.** It is the same shape of criterion as phase A's acceptance: an external event. The phase can be complete in code, on staging and on the phones and still not close on evidence I can produce.

5. **The one-time password email depends on Resend being configured.** `ResendEmailSender` exists and the password reset flow already uses it, so this is executable, but it needs the Resend key on staging and production before the super-admin flow can be walked end to end. If the key is missing there, the provisioning endpoint has to return the temporary password to the super admin instead, which is a fallback this plan does not want and does not build.

Everything else in section 9 of the design is executable as written, with the file-level changes in section 2 of this plan.
