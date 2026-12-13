# Phase B Implementation Plan: tenancy foundation

**Status:** plan only. No code written, no branches with code. This document is the proposal for Emad's approval.
**Audited against:** `dcebede` (docs/MASTER-DESIGN.md revision of 13 December 2026).
**Phase:** B, the tenancy foundation, per sections 9 and 10 of the master design.
**Rule for the reader:** every claim below about current code was read from the files named. Where the master design assumed something the code does not support, section 1.9 says so, records the accepted correction, and the plan is built on the correction. Every correction and every open item from that audit has been decided and is applied in both documents.

Phase B makes the database multi-tenant and leaves the product behaving exactly as it does today. No new endpoint, no new claim, no new role, no screen change, no response shape change. The output of the phase is: one club row, one pitch, every operational row attached to them, a club context that every query respects, and a test suite that proves the public API did not move.

---

## 1. Targeted audit

### 1.1 Data layer: entities

| File | Lines | Current shape | Phase B change |
| --- | --- | --- | --- |
| `backend/Marmah90.Data/Entities/Slot.cs` | 3-13 | `Id`, `BusinessDate`, `StartsAt`, `EndsAt`, `Price`, `IsClosed`, `CreatedAt`, `ICollection<Booking> Bookings` | Add `Guid ClubId`, `Guid PitchId`, and the `Pitch` navigation |
| `backend/Marmah90.Data/Entities/Booking.cs` | 6-38 | `SlotId`, `UserId` (nullable), customer name and phone, `Status`, `PriceAtBooking`, timestamps, `CancelledBy`, `CreatedByAdmin`, `RowVersion`, `Slot`, `User` | Add `Guid ClubId` and the `Club` navigation |
| `backend/Marmah90.Data/Entities/PitchSettings.cs` | 3-20 | One row of venue settings, `Name` defaulting to `"Marmah 90"` (line 6), `ContactPhone` defaulting to a real number (line 14) | Add `Guid ClubId`; drop both hardcoded defaults |
| `backend/Marmah90.Data/Entities/Announcement.cs` | 6-37 | Announcement with audience enum, status, scheduling, counters | Add `Guid ClubId` |
| `backend/Marmah90.Data/Entities/Announcement.cs` | 40-55 | `UserNotification`: per-user inbox row, no club | unchanged |
| `backend/Marmah90.Data/Entities/VenueBookingRecord.cs` | 20-49 | Venue's own copy of a booking, deliberately no foreign keys | Add `Guid ClubId` with an FK to `Clubs` only |
| `backend/Marmah90.Data/Entities/AppUser.cs` | 7-26 | Identity user plus `FullName`, `Nickname`, `Role`, `IsBlocked`, language, notification opt-ins | Add `Guid? ClubId` (null for players) |
| `backend/Marmah90.Data/Entities/Tokens.cs` | 6-43 | Refresh, reset and device tokens, all user-scoped | unchanged |
| `backend/Marmah90.Data/Entities/Club.cs` | new | does not exist | New entity, fields per master design 4.1 |
| `backend/Marmah90.Data/Entities/Pitch.cs` | new | does not exist | New entity: `Id`, `ClubId`, `Name`, `NameAr`, `IsActive`, `CreatedAt` |

### 1.2 Data layer: context and configuration

| File | Lines | Current shape | Phase B change |
| --- | --- | --- | --- |
| `Marmah90.Data/Contexts/Marmah90DbContext.cs` | 7-9 | `IdentityUserContext<AppUser, Guid>` with a primary-constructor `DbContextOptions` | Add the club context as a second constructor dependency, plus two private filter fields |
| same | 10-18 | Nine `DbSet`s: `PitchSettings`, `Slots`, `Bookings`, `RefreshTokens`, `PasswordResetTokens`, `DeviceTokens`, `Announcements`, `UserNotifications`, `VenueBookingRecords` | Add `Clubs` and `Pitches` |
| same | 20-24 | `OnModelCreating` applies configurations from the assembly, nothing else | Add the global query filters (1.9, item 3) |
| same | 26-33 | `SaveChangesAsync` bumps `Booking.RowVersion` then calls `RecordVenueHistory` | unchanged except that `RecordVenueHistory` now also copies `ClubId` |
| same | 35-85 | `RecordVenueHistory` reads touched bookings, resolves the slot via `booking.Slot ?? Slots.Find(booking.SlotId)` (line 61) and copies date, times, price, status, `CreatedByAdmin` | Add `record.ClubId = slot.ClubId` (line 76 area) |
| `Marmah90.Data/Configurations/Configurations.cs` | 32-41 | `Slot`: key, price precision, `HasIndex(x => x.StartsAt).IsUnique()` (line 38), `HasIndex(x => x.BusinessDate)` (line 39) | Replace the global unique index with `(PitchId, StartsAt)`, add `(ClubId, BusinessDate)`, `(PitchId, BusinessDate)`, and a unique `(Id, ClubId)` for the composite foreign key |
| same | 43-64 | `Booking`: FKs to `Slot` (restrict) and `User` (set null), filtered unique `UX_Bookings_ActivePerSlot` on `SlotId` for Held or Confirmed, `(UserId, Status)`, `CustomerPhone` | Add the `Club` FK and the composite FK to `Slots(Id, ClubId)`; add `(ClubId, Status)` |
| same | 19-30 | `PitchSettings`: key, lengths, price precision | Add `ClubId` with a unique index |
| same | 7-17 | `AppUser`: lengths, string conversions, `HasIndex(x => x.Role)` | Add `HasIndex(x => x.ClubId)`; the role/club check constraint is phase C |
| same | 66-82 | `VenueBookingRecord`: key, unique `BookingId`, `BusinessDate` index, no relationships by design | Add the `Club` FK only |
| same | 120-142 | `Announcement` and `UserNotification` configurations | Add `ClubId` index on `Announcement`; `UserNotification` unchanged |
| `Marmah90.Data/Enums/Enums.cs` | 3-18 | `UserRole { Player, Admin }` and the other enums | unchanged in phase B (the rename is phase C) |

### 1.3 Migrations that exist today

| Migration | Creates |
| --- | --- |
| `20261128182003_InitialCreate` | `AspNetUsers` (15), `PitchSettings` (45), `Slots` (70), Identity tables, `Bookings`, `DeviceTokens`, `PasswordResetTokens`, `RefreshTokens`; ends with `IX_Slots_StartsAt` unique (334-338) |
| `20261129142520_AddAnnouncements` | three `AspNetUsers` boolean columns, `Announcements`, `UserNotifications` |
| `20261203055103_AddUserNickname` | `AspNetUsers.Nickname` |
| `20261208110000_AddVenueBookingRecords` | `VenueBookingRecords` |

Nothing in them creates a club, and none of them can be edited: phase B adds new migrations after these, it does not rewrite history.

### 1.4 Repository and unit of work

| File | Lines | Current shape | Phase B change |
| --- | --- | --- | --- |
| `Marmah90.Repository/Interfaces/IUnitOfWork.cs` | 10 | `Task<PitchSettings> GetPitchSettingsAsync();` | Replace with `Task<PitchSettings> GetPitchSettingsAsync(Guid clubId)` and add `Task<Pitch?> GetPitchAsync(Guid clubId)`; the parameterless form is deleted, not kept |
| `Marmah90.Repository/Repositories/UnitOfWork.cs` | 33-34 | `context.PitchSettings.OrderBy(x => x.Id).FirstAsync()` | Look up by `ClubId`, throwing a clear exception when a club has no settings row |
| `Marmah90.Repository/Repositories/GenericRepository.cs` | 13-44 | `FindAsync`, specification queries, `Add`, `Remove`, counts | unchanged; the global filters apply underneath every method |
| `Marmah90.Repository/Specifications/SpecificationEvaluator.cs` | 7-31 | Applies criteria, includes, ordering, paging | unchanged |

The repository is generic and knows nothing about tenancy. That is the reason the isolation has to live in the context filters plus explicit predicates, not in the repository.

### 1.5 Specifications that need a club dimension

| File | Lines | Predicate today | Change |
| --- | --- | --- | --- |
| `SlotSpecifications/SlotWithSpecs.cs` | 15-20 | `x.BusinessDate >= from && x.BusinessDate <= to` | Add `PitchId` (nullable parameter) for the per-pitch views; the club filter comes from the global filter |
| same | 23-26 | Overlap: `x.StartsAt < endsAt && x.EndsAt > startsAt && x.Id != excludeId` | Add the same `PitchId` scope, so an overlap check on one pitch does not collide with another pitch's slots |
| same | 31-33 | `StartingBetween(fromUtc, toUtc)` | Add `PitchId` so slot generation stays idempotent per pitch |
| `BookingSpecifications/BookingWithSpecs.cs` | 11-21 | by id, player-owned (`x.UserId == ownerUserId`) and admin/system (`x.Id == id`) | Player and system forms unchanged; the admin form takes the club from the request context and filters explicitly (1.9, item 3) |
| same | 24-30 | player's own bookings, upcoming or past | unchanged: a player's bookings are cross-club by design |
| same | 33-39 | admin list by date, status, search text | Add an explicit club predicate |
| same | 48-78 | static helpers: confirmed of users, expired holds, held for slot, due for reminder, all of user, active holds of user, upcoming confirmed of user, active for slot | `ActiveHoldsOf` and `UpcomingConfirmedOf` gain a club argument (1.9, item 4) |
| `AnnouncementSpecifications/AnnouncementSpecs.cs` | 13-17 | admin list: `x => true` plus paging | Club comes from the global filter; keep the predicate as is |
| same | 25-30 | due announcements, created-by-admin window | unchanged (system job and admin window both stay club-agnostic at the predicate level, the filter handles reads) |
| same | 57-74 | `AudienceWithSpecs.For(audience, now, withDevices)`: players by role, and for `BookedThisWeek` players with a confirmed booking in the next 7 days | Add the club: audience is players with a booking at that club (1.9, item 5) |
| `VenueHistorySpecifications/VenueBookingRecordsSpecs.cs` | 9-11 | date range only | Club from the global filter |

### 1.6 Services that read slots, bookings, settings or announcements

Every call site of `GetPitchSettingsAsync()` today, which is the full list of places that assume one venue:

| File | Lines | Call | Phase B change |
| --- | --- | --- | --- |
| `SettingsService/SettingsService.cs` | 15, 28, 34 | player pitch info, admin get, admin update | Resolve by the request's club |
| `SlotService/SlotService.cs` | 27, 42, 59, 78, 118, 211, 240 | get slots, get days, admin schedule, create slot, update slot, bulk price, generate | Resolve once per request; pass the pitch where the operation is pitch-specific |
| `BookingService/BookingService.cs` | 34, 108, 144, 180, 192 | hold, confirm, cancel, get, mine, admin list | Resolve per booking's club (player paths) or the request club (admin paths) |
| `BackgroundJobs/Jobs.cs` | 98-102 | `SlotGenerationService` reads settings once and tops up globally | Loop every active club, resolve that club's settings and pitch, generate per pitch |
| `Marmah90.WebAPI/Helpers/MockDataSeeder.cs` | 31-33 | dev seed reads `PitchSettings.FirstAsync()` | Use the seeded club and pitch |
| `Marmah90.WebAPI.Tests/Common/TestHost.cs` | 101, 136 | test host creates one settings row and reads it back | Seed club, pitch, settings; read through the club |

Other service detail that matters:

| File | Lines | What it does | Phase B change |
| --- | --- | --- | --- |
| `SlotService/SlotService.cs` | 238-280 | `EnsureGeneratedAsync(from, to)`: builds candidate start times from settings, skips existing starts, inserts | Becomes `EnsureGeneratedAsync(Guid pitchId, DateOnly from, DateOnly to)`; candidate generation uses that club's settings and that pitch |
| `SlotService/SlotService.cs` | 288-296 | `EnsureWithinGeneratedWindowAsync` uses `BookingWindowDays` from the global settings | Uses the request club's settings |
| `SlotService/SlotService.cs` | 74-112, 114-168 | create and update: overlap check then insert, uniqueness violation mapped to a conflict | Overlap and uniqueness are per pitch; the slot gets `ClubId` from the club context and `PitchId` from the request |
| `BookingService/BookingService.cs` | 52-69 | player limits read from settings: booking window, active holds, upcoming bookings | Limits become per club because settings are per club; the counts gain the club argument |
| `BookingService/BookingService.cs` | 73-85 | new booking gets `SlotId`, `UserId`, price from slot | Also sets `ClubId = slot.ClubId` |
| `BookingService/BookingService.cs` | 239-280 | admin creates a booking for a customer | Uses the request club's settings and a slot from that club |
| `BookingService/BookingMaintenanceService.cs` | 24-46 | `ExpireHoldsAsync`: all held bookings past their timer | Cross-tenant scan; no club filter; unchanged logic |
| `BookingService/BookingMaintenanceService.cs` | 48-100 | `SendRemindersAsync`: due reminders in a window taken from settings | Resolve settings per booking's club, because the reminder window is now per club |
| `AnnouncementService/AnnouncementService.cs` | 31-41 | preview audience | Club-scoped audience |
| same | 43-83 | create announcement, rate limit per admin | Stores `ClubId` from the request club |
| same | 115-207 | `DispatchDueAsync` and `SendAsync`: due announcements, recipients, inbox rows, push | Announcement's own club drives the audience |
| `UserService/UserService.cs` | 53-74 | admin user list | Players who have booked at the request club (1.9, item 6) |
| `VenueHistoryService/VenueHistoryService.cs` | 18-60 | venue summary over a date range | Club from the filter |

### 1.7 WebAPI wiring

| File | Lines | Current shape | Phase B change |
| --- | --- | --- | --- |
| `Marmah90.WebAPI/Helpers/ServiceRegistration.cs` | 24-25 | repository and unit of work registered scoped | Register the club context scoped before the DbContext registration |
| same | 31-41 | feature services | unchanged, except signatures they receive |
| `Marmah90.WebAPI/Program.cs` | 40-49 | connection string, `AddDbContext`, application services, identity, SignalR, rate limiting, Swagger | Register the club context; nothing else moves |
| same | 64-84 | Development migrates and seeds; production seeds only, migration opt-in via config | unchanged; the seed now creates the club and pitch |
| `Marmah90.WebAPI/Helpers/BootstrapSeeder.cs` | 20-24 | creates one `PitchSettings` row with `NameAr = "مرمى 90"` | Creates the launch club, its pitch, its settings row, and sets the club on seeded admins |
| `Marmah90.WebAPI/Hubs/SlotsHub.cs` | 23-43, 58-65 | group per business date: `slots-{date}`; broadcaster sends to that group | unchanged in phase B (1.9, item 1) |
| `Marmah90.Services/Services/SlotService/SlotEvents.cs` | 19, 21-47 | `TopicFor(date) => $"slots-{date}"`, live broadcast plus FCM topic | unchanged in phase B (1.9, item 1) |

### 1.8 Tests that will need to change

`Marmah90.WebAPI.Tests/Common/TestHost.cs` builds an in-memory SQLite database, calls `EnsureCreated()` (line 99, so **migrations are never exercised by the test suite**) and seeds one settings row (line 101). Every unit test that uses `TestHost` is therefore affected by the seed change: `BookingFlowTests` (including its `SetSettings` helper at 44-48), `SlotLifecycleTests`, `SlotEventsTests`, `SlotsHubTests`, `AnnouncementTests`, `VenueHistoryTests`, `AccountDeletionTests`, `NicknameTests`, `AuthFlowTests`, `PushSenderGuardTests`. The architecture tests in `Architecture/ArchitectureLayeringTests.cs` constrain where new types may live and are the reason the club context is defined in the Data assembly (1.9, item 2).

### 1.9 Where the audit corrects the master design

**1. Live slot topics are global by date, and scoping them is client-visible.** `SlotEvents.TopicFor` (SlotEvents.cs:19) produces `slots-2026-12-14`, used both as the SignalR group name (SlotsHub.cs:25) and as the FCM topic (SlotEvents.cs:36). The shipped clients join `JoinDay(date)` and subscribe to those topics. Adding a club to the topic breaks both installed apps, which contradicts "phase B changes no API shape and no client behaviour". **Accepted.** Phase B leaves the topic scheme exactly as it is, because with one club there is nothing to leak; phase C introduces `slots-{clubId}-{date}` when both apps are updated in the same release. Recorded in master design 5.6 and in the phase C deliverables.

**2. The club context must live in the Data assembly.** `ArchitectureLayeringTests` forbids Data depending on Repository, Services or WebAPI. Since `Marmah90DbContext` needs the context to build its filters, `IClubContext` and `ClubContext` go in `Marmah90.Data/Tenancy/`, and the WebAPI registers the implementation. Recorded in master design 5.3.

**3. A single global filter cannot serve both audiences.** A `CLUB_ADMIN` must never see another club's bookings, but a `PLAYER` must see their own bookings across every club. One filter on `Booking` keyed on the club would hide a player's other-club bookings once a second club exists. **Accepted.** The context carries `ClubId` plus `IsCrossTenant`, the filter is `e => IsCrossTenant || e.ClubId == ClubId`, admin requests run with `IsCrossTenant = false`, player requests and background jobs run with `IsCrossTenant = true`, and admin booking queries additionally carry an explicit club predicate so the intent is visible in the query and not only in the context. Recorded in master design 5.3.

**4. Player limits silently become per club.** `BookingWindowDays`, `MaxActiveHoldsPerPlayer` and `MaxUpcomingBookingsPerPlayer` live in `PitchSettings`, so making settings per club makes the limits per club: a player could hold one slot at each club instead of one in total. That is a real product decision the master design does not make. **Accepted as a decision:** limits are per club, because they are fields of the club's settings row, and a player may hold one slot at each club. The counting queries gain the club argument so the count always matches the limit. Recorded in master design 4.5.

**5. Announcement audience is defined by role, not by club.** `AudienceWithSpecs.For` (AnnouncementSpecs.cs:66-74) selects every non-blocked player, or every player with a confirmed booking in the next seven days, with no club. **Accepted:** in phase B the audience is "players with a booking at this club", so the audience predicate needs the club. `AllPlayers` means "all players of this club", which is the only reading that makes sense once clubs exist. Recorded in master design 4.3 and 6.3.

**6. `/admin/users` has no club dimension at all.** `UserService.ListAsync` (UserService.cs:53-74) lists every player in the system. Phase B filters it by "has a booking at this club", which is a join through bookings, not a column filter. It is the only list in the phase that cannot be solved by the club column alone. Confirmed in master design 6.3.

**7. Tests never run the migrations.** `TestHost` uses `EnsureCreated()`, so the migration set is unverified by CI. The master design's exit criteria assume the migrations work. **Accepted:** a migration smoke test applies the real migrations to a throwaway PostgreSQL service in CI, as part of this phase. Section 4 defines it.

---

## 2. Ordered change list

Twelve work items. Each one compiles and is verifiable on its own, and the order is the order to do them: nothing later in the list can be built before the thing it depends on exists, and every item keeps the build green.

### B1. Club context and its configuration

**Add:** `backend/Marmah90.Data/Tenancy/IClubContext.cs` and `ClubContext.cs` (scoped): `Guid ClubId`, `bool IsCrossTenant`, and setters used by the request pipeline, jobs and tests. **Add:** `Tenancy:LaunchClubId` and `Tenancy:LaunchPitchId` to `appsettings.json` and to the Development file. **Change:** `ServiceRegistration.cs:24-25` to register `IClubContext` scoped; `Program.cs:40-49` to bind the launch club id at startup and fail fast when it is missing outside Development.

Why first: every later item needs to know which club it is answering for, and the seam has to exist before the filters that use it.

Verified by: a unit test that resolves two contexts in two scopes and shows they do not share state.

### B2. Club and Pitch entities, configurations, DbSets

**Add:** `Entities/Club.cs`, `Entities/Pitch.cs`, their configurations in `Configurations.cs`, and the two `DbSet`s in `Marmah90DbContext.cs:10-18`. **Add:** `Clubs` status enum as a string-converted property, matching how every other enum is stored.

Why second: the columns in B3 have nothing to point at until these exist.

Verified by: the schema migration generates, and `EnsureCreated()` in the test host produces both tables.

### B3. club_id and pitch_id on the operational entities

**Change:** the six entities in 1.1, their configurations in `Configurations.cs`, and the index set in 4.4 of the master design. **Add:** the unique `(Id, ClubId)` alternate key on `Slot` so the composite foreign key on `Booking` has a principal key. **Change:** `RecordVenueHistory` in `Marmah90DbContext.cs:76-83` to copy `ClubId` from the slot.

Ordering inside this item: entities, then configurations, then the migration. Nothing queries these columns yet, so the build stays green.

Verified by: a schema-only migration, and a test that saves a slot and a booking and reads the club back off both.

### B4. Global query filters

**Change:** `Marmah90DbContext.cs:20-24` to apply filters on `Slot`, `Pitch`, `PitchSettings`, `Announcement` and `VenueBookingRecord` as `e => _clubContext.IsCrossTenant || e.ClubId == _clubContext.ClubId`. `Booking` gets the same filter (1.9, item 3). `AppUser` and `UserNotification` get none: players belong to no club, and an inbox row is already user-scoped.

The filters read the context through a property on the DbContext instance, so EF re-evaluates them per query rather than baking a value into the model.

The mode is set in B1: club-scoped for the request paths that serve a club admin, cross-tenant for player paths and for the background jobs. Player paths are cross-tenant on purpose: a player's bookings span clubs, and a club-only filter would hide their own bookings at every club but one.

Why here: the moment the columns exist, an unfiltered query would return every club's rows. This closes that window before any service starts setting clubs.

Verified by: a test that seeds two clubs and asserts a club-scoped read returns only its own rows, for each filtered type.

### B5. Scoped settings lookup, and every caller of it

**Change:** `IUnitOfWork.cs:10` to `GetPitchSettingsAsync(Guid clubId)` and add `GetPitchAsync(Guid clubId)`; `UnitOfWork.cs:33-34` to look up by club and throw a named exception when the row is missing. **Change every caller** from the table in 1.6, in this order: `SettingsService`, `SlotService`, `BookingService`, `Jobs.cs`, then the seeders and the test host.

Player limits come from the settings row, so they are per club by decision: the booking window, the active-hold limit and the upcoming-bookings limit all apply to the club whose row they live in. B7 makes the counting queries take the same club, so a limit and the count that enforces it can never disagree.

Why after the filters: the settings row is the first thing every service reads, and it is also the first place the old singleton assumption would survive silently if the signature were left alone. Deleting the parameterless overload is deliberate: a leftover call is a compile error, not a runtime bug.

Verified by: club-scoped settings resolution test (section 4), plus the existing suite green.

### B6. Pitch awareness in slots

**Change:** `SlotService.EnsureGeneratedAsync` (238-280) to take a pitch id; candidate times come from that club's settings and the pitch decides which slots already exist. **Change:** create (74-112), update (114-168), overlap checks (145) and the generation helpers (288-296) to be pitch-scoped. **Change:** `ISlotService` and its two callers, `MockDataSeeder` and `SlotGenerationService`.

The public slot endpoints keep their shape: the club comes from the context and the pitch defaults to the club's single active pitch when the request does not name one.

Verified by: slot uniqueness per pitch test, and the existing slot lifecycle tests.

### B7. Bookings carry their club

**Change:** `BookingService.HoldAsync` (73-85) to set `ClubId` from the slot; `CreateAsync` (239-280) to take the slot from the request club; the admin list (211-230) and `GetAdminAsync` (231-238) to filter explicitly by club; `BookingWithSpecs` as in 1.5. **Change:** `ActiveHoldsOf` and `UpcomingConfirmedOf` to take the club, and `HoldAsync` (52-69) to pass it, so the limit and the count agree (1.9, item 4).

Verified by: the existing booking flow tests plus a new test that a hold in club A does not count against the limit in club B.

### B8. Announcements become club-scoped

**Change:** `CreateAsync` (43-83) to store the club; `PreviewAsync` (31-41) and `SendAsync` (142-207) to use a club-aware `AudienceWithSpecs`; `ListAsync` (85-98) reads through the filter. **Change:** `AudienceWithSpecs.For` to take a club and to mean "players with a booking at this club".

Verified by: announcement tests that assert the recipient count for a club excludes another club's players.

### B9. Admin user list by club

**Change:** `UserService.ListAsync` (53-74) to return only players who have a booking at the request club, through a booking join. `BlockAsync` (76-108) resolves the target the same way, so a club admin cannot block a player who has never booked with them.

This is the one list that cannot be solved by a column and a filter; it is written last among the service changes because it depends on bookings carrying their club (B7).

Verified by: a test with two clubs and one player who books at one of them.

### B10. Seed

**Change:** `BootstrapSeeder.cs:20-24` to ensure the launch club, its single pitch and its settings row exist, using the constants in `Tenancy/LaunchTenant.cs`, and to set `ClubId` on every seeded admin. **Change:** `MockDataSeeder` (26-34, 70-142) to use the seeded club and pitch. **Change:** `TestHost.cs:98-103` to seed the same three rows.

The seeder stays idempotent and runs in every environment, so a fresh database, a reseeded staging database and a test database all end up identical.

Verified by: seed test (section 4).

### B11. Data migration and enforcement

**Add:** the two migrations in section 3 that point the existing rows at the launch club and then make the columns required. **Change:** nothing else.

Why last: it is the only step that cannot be undone by editing code, and it must run against a schema and a seeder that are already correct. M2 and M3 are what the CI migration smoke test (section 4.1) exercises, so a mistake in either fails a pull request rather than a deploy.

Verified by: staging run, then production.

### B12. Tests

The full set in section 4, plus the updated `TestHost`. Written alongside B4 to B11 where they belong, and completed here so the exit criteria can be checked as one pass.

---

## 3. Migrations

Three migrations, generated in this order, with the middle one hand-written. Names are indicative; the timestamps are whatever EF stamps.

### M1 `AddClubsAndPitches`

Generated from the model after B2 and B3. It creates `Clubs` and `Pitches`, adds `ClubId` to `Slots`, `Bookings`, `PitchSettings`, `Announcements`, `VenueBookingRecords` and `AspNetUsers` as **nullable**, adds `PitchId` to `Slots` as **nullable**, and creates the foreign keys and the non-unique club indexes. The old `IX_Slots_StartsAt` stays for now.

Everything nullable is deliberate: the columns have to exist and be fillable before anything can fill them.

### M2 `SeedLaunchClubAndAttachRows`

Hand-written, because EF cannot infer data movement:

1. `InsertData` into `Clubs` with the fixed launch club id, name "Kafr El Regalt Club", Arabic name, `ACTIVE`, and the launch pitch id.
2. `InsertData` into `Pitches` with the fixed pitch id, that club id, and a default name.
3. `UPDATE` `Slots` set `ClubId` and `PitchId`; `UPDATE` `Bookings` set `ClubId` from the slot; `UPDATE` `PitchSettings` set `ClubId`; `UPDATE` `Announcements` set `ClubId`; `UPDATE` `VenueBookingRecords` set `ClubId`; `UPDATE` `AspNetUsers` set `ClubId` where `Role = 'Admin'`.

The ids come from `Tenancy/LaunchTenant.cs` so the migration, the seeder and the config all agree on one value. Two literals in two places would drift the first time one changed.

This migration **overwrites** whatever club assignment exists. That is acceptable precisely because the data is test data (master design 1.1): there is nothing here whose previous owner matters. On a database with real bookings it would be the most dangerous statement in the plan, and it is the reason the master design puts the careful backfill version behind "once real clubs are booking".

### M3 `EnforceTenantColumns`

1. `AlterColumn` to `NOT NULL` for `Slots.ClubId`, `Slots.PitchId`, `Bookings.ClubId`, `PitchSettings.ClubId`, `Announcements.ClubId`, `VenueBookingRecords.ClubId`.
2. `DropIndex` on `IX_Slots_StartsAt`.
3. Create the unique index on `(PitchId, StartsAt)`, the unique alternate key on `(Id, ClubId)`, the unique index on `PitchSettings.ClubId`, and the supporting indexes from master design 4.4.
4. Add the composite foreign key `Bookings(SlotId, ClubId)` to `Slots(Id, ClubId)`.

`AspNetUsers.ClubId` stays nullable in this phase. The role and club check constraint is phase C (master design 4.3), because the roles are still `Admin` and `Player` until then.

### What EF Core needs help with

- **The composite foreign key.** Model it with `HasPrincipalKey(s => new { s.Id, s.ClubId })` on the `Slot` side and `HasForeignKey(b => new { b.SlotId, b.ClubId })` on the booking side. Without the principal key EF refuses the relationship.
- **The unique index change.** EF generates a drop and a create, which is correct; do not hand-edit it into a rename.
- **`InsertData` with fixed ids.** EF cannot infer it; write it explicitly and keep the constants in one C# class so the migration and the seeder cannot disagree.
- **The `UPDATE` statements.** Use `migrationBuilder.Sql` with the ids interpolated from the constants, and write the `Down()` to set the columns back to `NULL` rather than trying to un-insert rows that other rows now point at.
- **No design-time factory exists**, so `dotnet ef migrations add` builds the WebAPI host. Because the DbContext will now take `IClubContext` in its constructor, the context must be resolvable at design time; registering it in `ServiceRegistration` covers that, and the plan should not add a factory just for this.

### Where this is destructive, and why that is fine here

| Step | Destructive because | Acceptable because |
| --- | --- | --- |
| M2 `UPDATE`s | Overwrites any existing club assignment | There is no real data; every row is a test row |
| M3 `SET NOT NULL` | Cannot be undone without restoring a snapshot | Test data, and the snapshot is one command |
| M3 `DropIndex IX_Slots_StartsAt` | Removes the only uniqueness guarantee between the drop and the create | The two statements are in one transaction, and no writer runs during a deploy |
| M3 composite FK | Fails the migration if any booking's club disagrees with its slot's | M2 sets both from the same source, so the check is a verification of M2 rather than a risk |

### The seed

`BootstrapSeeder` becomes: ensure the launch club (fixed id), ensure its pitch (fixed id), ensure its settings row (club id, no hardcoded name or phone), ensure every admin in `SeedAdmins` has that club id. It stays idempotent and runs on every start in every environment, so a fresh database and a reseeded one converge.

The hardcoded `"Marmah 90"` name default (`PitchSettings.cs:6`) and the compiled-in contact phone (`PitchSettings.cs:14`) are removed in this phase and become data on the club row.

---

## 4. Tests

### 4.1 New tests

| Test file | Proves |
| --- | --- |
| `Unit/ClubContextTests.cs` | Two scopes have independent club state; `IsCrossTenant` defaults to false on a request path and true only when set deliberately |
| `Unit/ClubScopedSettingsTests.cs` | Two clubs with different slot lengths, prices and open times each resolve their own settings through `GetPitchSettingsAsync(clubId)`; a club with no settings row throws the named exception rather than returning another club's row |
| `Unit/SlotUniquenessPerPitchTests.cs` | The same `StartsAt` on two pitches of the same club succeeds; the same `StartsAt` on one pitch is refused; the old global uniqueness no longer applies |
| `Unit/SeedTests.cs` | The seeder produces exactly one club, one pitch and one settings row, sets `ClubId` on every seeded admin, and a second run changes nothing |
| `Unit/ApiShapeTests.cs` | `GET /pitch`, `GET /slots?date=`, `GET /slots/days`, `GET /bookings/mine`, `GET /admin/settings` and `GET /admin/schedule` return byte-identical JSON to fixtures captured from `dcebede` before the change, with the clock fixed. This is the test that makes "the API did not move" a fact rather than a hope |
| `Unit/PlayerLimitsPerClubTests.cs` | A hold in club A does not count against the hold limit in club B, and the limit and the count agree |
| `Unit/AdminUserScopeTests.cs` | The admin user list contains a player who booked at that club and not a player who only booked at another club; blocking follows the same rule |
| `Migrations/MigrationSmokeTests.cs` | The real migrations apply cleanly to a throwaway PostgreSQL database: the schema ends with `Clubs`, `Pitches`, `NOT NULL` on the six tenant columns, the unique `(PitchId, StartsAt)` index present, `IX_Slots_StartsAt` absent, and one club row after the seed. Runs in CI on every pull request that touches `Marmah90.Data` or the migrations, against a PostgreSQL service container. It is not skipped: an unconfigured database is a failing test, not a passing one. |

### 4.2 Changed tests

| File | Change | Why |
| --- | --- | --- |
| `Common/TestHost.cs` | Seed club, pitch and settings (lines 98-103); expose the club id; `GenerateTodayAsync` (131-140) uses the club's settings and the pitch | Every test in the suite starts here |
| `Unit/BookingFlowTests.cs` | `SetSettings` (44-48) targets the club's settings row | The helper would otherwise edit a row nothing reads |
| `Unit/SlotLifecycleTests.cs` | Slot creation goes through the pitch | Signature change in `EnsureGeneratedAsync` |
| `Unit/SlotEventsTests.cs` | Asserts the topic is still `slots-{date}` in this phase | Pins the deliberate deferral in 1.9 item 1, so phase C has a failing test to update rather than a silent change |
| `Unit/SlotsHubTests.cs` | Same, for the hub group name | As above |
| `Unit/AnnouncementTests.cs` | Audience counts are per club | Audience predicate change |
| `Unit/VenueHistoryTests.cs` | Summary is per club | Filter change |
| `Unit/AccountDeletionTests.cs`, `NicknameTests.cs`, `AuthFlowTests.cs`, `PushSenderGuardTests.cs` | Compile and behaviour check after the seed and context changes | No intended behaviour change; these are the regression net |

### 4.3 What is deliberately not tested in this phase

Tenant isolation by token, because there is no token claim yet: that is phase C and its tests are named in the master design's phase C exit criteria. Phase B proves the plumbing (the filter works when the context says so) and leaves the authorization proof to the phase that introduces authorization.

---

## 5. Verification on staging

Run in this order. Steps 0 and 3 are what make "identical behaviour" checkable rather than asserted.

**0. Capture the baseline, before any deploy.** Against the current staging backend, with a known admin and player account, save the responses to disk:

- `GET /api/v1/pitch`
- `GET /api/v1/slots/days?from=<today>&to=<today+13>`
- `GET /api/v1/slots?date=<today>`
- `GET /api/v1/bookings/mine`
- `GET /api/v1/admin/settings`
- `GET /api/v1/admin/schedule?date=<today>`

Normalise each with `jq -S .` and keep them. They are the fixtures for `ApiShapeTests` and the comparison for step 3.

**1. Deploy the backend with the migrations.** Watch the migration log. A failure here stops the phase; nothing else is attempted.

**2. Verify the data.** On the staging database:

- `select count(*) from "Slots" where "ClubId" is null or "PitchId" is null;` returns 0.
- `select count(*) from "Bookings" where "ClubId" is null;` returns 0.
- `select count(*) from "Clubs";` returns 1, `ACTIVE`.
- `select count(*) from "Pitches";` returns 1, and its `ClubId` is that club.
- `select "ClubId" from "PitchSettings";` returns that club id.
- `select count(*) from "AspNetUsers" where "Role" = 'Admin' and "ClubId" is null;` returns 0.
- The index list shows a unique index on `("PitchId", "StartsAt")` and no unique index on `("StartsAt")` alone.

**3. Re-capture and diff.** Run the same six requests as step 0, normalise the same way, and diff. Any difference is a defect in this phase, not an accepted change: the whole point is that the API did not move.

**4. Functional walk, player side.** Log in as a player, list days, open a day, hold a slot, confirm it, see it in my bookings, cancel it. Every step behaves as it did before the deploy.

**5. Functional walk, admin side.** Log in as the club admin, load the schedule, close and reopen a slot, book for a customer, cancel with a reason, load bookings with a filter, load users, load settings, preview an announcement audience. Audience counts match the pre-deploy numbers.

**6. Live updates.** Connect to `/hubs/slots`, `JoinDay(<today>)`, close a slot from the admin app, and confirm the client receives `slotsChanged`. The group name is unchanged by design (1.9, item 1), so the shipped client works.

**7. The closed-testing build.** Install the 2.1 build from Play closed testing on the tester's phone, point it at staging if it is a staging flavour, and walk browse, hold, confirm, cancel. This is the compatibility check the master design asks for in 10.4.

**8. Jobs.** Leave staging running long enough to see `SlotGenerationService` log a top-up for the club, and `HoldExpirationService` expire an abandoned hold. Both are club-aware now and both are easy to break silently.

**9. Restart.** Restart the backend and confirm the seeder does not create a second club, a second pitch or a second settings row.

Only after all nine does the production deploy get scheduled. Two conditions come before it, both decided: the player app must have been accepted in phase A, because a rejection would leave the backend migrated while the store build is blocked, and the single Play closed-testing tester is told to expect a restart so an app opened mid-deploy is not mistaken for a bug. Production then repeats steps 1 to 3 and 8 with the same expected results.

---

## 6. Rollback

Two different rollbacks, and they are not interchangeable.

**Before M3 runs** (the columns exist but are still nullable): redeploy the previous backend image. The old code ignores the new nullable columns and inserts rows with them null, which the schema still permits. This is the cheap path and it is available for the whole of steps 1 and 2 above.

**After M3 runs** (columns are `NOT NULL`): the old backend cannot be redeployed on its own, because it would insert slots and bookings without a club and the database would refuse. Rollback is then:

1. Stop the backend so nothing writes.
2. Restore the snapshot taken immediately before the deploy.
3. Redeploy the previous backend image.
4. Verify `/health` and run the player and admin walks.
5. Re-run the seed if the restored snapshot predates the club row.

**What it costs:** the test data created between the snapshot and the rollback, which is a few hours of staging or production test bookings. The one closed-testing tester may need to reinstall if the build on the phone is newer than the restored backend expects. There is no customer data to lose, no store build to pull, and no user to notify.

---

## 7. Exit criteria, mapped to the master design

| Master design phase B exit criterion | How this plan satisfies it |
| --- | --- |
| `Clubs` has exactly the Kafr El Regalt row, every club has at least one pitch | M2 inserts both; `SeedTests` and staging step 2 check it |
| Every row in `Slots`, `Bookings`, `PitchSettings`, `Announcements`, `VenueBookingRecord` has a non-null `club_id`, every slot has a `PitchId` | M2 fills, M3 enforces, staging step 2 counts nulls |
| `AspNetUsers.ClubId` exists, nullable, populated for every admin, no role constraint yet | B3 and B10; the constraint stays in phase C |
| Unique index on `(PitchId, StartsAt)` present, global `IX_Slots_StartsAt` gone | M3; staging step 2 lists indexes |
| Staging and production both run the migrated backend; closed-testing build and installed admin app walked through their main flows | Staging steps 1 to 9, then the same core steps on production |
| A database snapshot immediately before the production deploy | Section 6, step 2 of the rollback |
| The migration set is exercised in CI, not only on staging | `MigrationSmokeTests` (4.1) applies the real migrations to a PostgreSQL service on every pull request that touches the data layer |
| The production deploy happens only after phase A acceptance, with the tester warned | Section 5 closing paragraph and the rollback plan in section 6 |

**Must not break, and how it is protected:**

- **The public API shape.** `ApiShapeTests` plus the capture-and-diff in staging step 3.
- **The closed-testing player build.** No endpoint, claim or topic changes; staging step 7 walks it.
- **The installed admin app.** Same reasoning; staging step 5 walks it.
- **Live slot updates.** Topic and group names deliberately unchanged (1.9, item 1), pinned by `SlotEventsTests` and `SlotsHubTests`.
- **Booking correctness.** The partial unique index on active bookings per slot is untouched, and the composite foreign key adds a second guarantee rather than replacing it.
- **Architecture rules.** `IClubContext` lives in Data; no controller touches the DbContext; DTOs still reference no entities.

---

## 8. Risks and open items this audit surfaced

### Risks

| Risk | Where it bites | Mitigation |
| --- | --- | --- |
| The migration and the seeder disagree about the launch ids | Rows point at a club the seeder does not know | One constants class (`Tenancy/LaunchTenant.cs`) used by both, and `SeedTests` asserts they agree |
| `Tenancy:LaunchClubId` is missing in one environment | Startup fails, or worse, a request path runs with an empty context | Fail fast at startup outside Development; staging step 1 catches it |
| A query is written after the filters and bypasses them with `IgnoreQueryFilters()` | Silent cross-tenant read later | No such call is allowed in this phase; a grep in review, and the filters' tests |
| Deleting the parameterless settings accessor breaks a caller nobody listed | Compile error, caught immediately | It is a compile error by design, which is the mitigation |
| `SendRemindersAsync` keeps one settings lookup | Reminders use the wrong club's reminder window once there are two clubs | B5 and the per-club resolution in 1.6; a two-club reminder test |
| The migration smoke test needs a PostgreSQL service in CI | CI time and cost | Run it on pull requests that touch `Marmah90.Data` or migrations only |
| Production deploy ordering with the closed-testing build | A tester opens the app mid-deploy | Deploy outside the tester's stated window, and the legacy endpoints are unchanged so a mid-deploy open still works |

### Items that were open, now answered

All five are decided. Each is recorded in the master design and carried into the work item it changes.

| Item | Decision | Carried into |
| --- | --- | --- |
| Player limits become per club (1.9, item 4) | Yes, per club: the limits are fields of the club's settings row, and a player may hold one slot at each club | B5, B7 |
| Live slot topics stay global until phase C (1.9, item 1) | Yes, deferred to phase C, when both apps ship together | B4 (mode only), section 4.2 topic tests, master design 5.6 |
| `PitchSettings.Name` versus `Clubs.Name` | The settings name stays the player-facing label through phase B and is dropped in phase C, when the club name becomes the marketplace label | B10, master design 4.5 |
| The migration smoke test in CI (1.9, item 7) | In, as part of this phase, against a PostgreSQL service container | 4.1, 7 |
| Production deploy timing | Only after phase A acceptance, and the closed-testing tester is told to expect a restart | 5, 6, 7 |

No open item from this audit is left standing.
