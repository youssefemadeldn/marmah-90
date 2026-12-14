# Goals: Marmah 90 admin app (admin_app)

Where it runs: staging flavor only. `flutter build apk --release --flavor staging --dart-define=ENVIRONMENT=staging` (CI job in `.github/workflows/build-apks.yml`, artifact `marmah90-admin-staging`, package `com.marmah90.admin.staging`); API `https://marmah-staging-api.169.58.64.110.sslip.io/api/v1` (`admin_app/lib/core/constants/api_constants.dart:7,10-14`). Never production (`com.marmah90.admin`, `marmah-api...`).
Devices: Android emulator, admin profile: 411x891 dp, 420 dpi, Android 14 (record the real profile on the first walk). The admin app has five bottom tabs and a dense settings form, so also run once at the smallest supported width.
Roles: Club admin (this app, the stored role is `CLUB_ADMIN` since phase C); Player (player_app) as the other actor in cross-role goals. A player or super admin signing in here is refused with a message pointing at the player app, which G-ADMIN-30 covers.
Reset: none yet. A slot can be hard-deleted only while it has no bookings at all (`SlotService.cs:184-186`); a booking is never deleted, only cancelled. Slots are generated for the whole booking window, so a "clean" day cannot be made by deleting slots that already carry bookings.
Accounts: Admin `Marmah 90 staging admin` (vault; staging.admin@marmah90.com). Player `Marmah 90 staging player` (vault; staging.player@marmah90.com) for the "seen by" steps and to have a booking to look at.
Answer key: money-rules.md (owner-approved 2026-12-07)
Last walk: none yet

Money: no money moves in this app either; it sets the prices the player app shows (money-rules.md M-01..M-07) and the counts and dates that decide who may book (C-01..C-15).

---

## G-ADMIN-01: Open the app and sign in as an admin
Roles: Admin; seen by: -
Start: app freshly installed, no session; the seeded admin account.
Steps:
1. Admin: opens the app, waits for the splash.
2. Admin: types email and password.
3. Admin: taps "Sign in".
End, on screen: the schedule board for today.
End, in the data: a new `RefreshTokens` row for the admin.
Keys: LoginKeys.emailField, LoginKeys.passwordField, LoginKeys.signInButton, ScheduleKeys.generateButton
Money: none
Status: new
Gap: the admin splash screen has no key at all (no `SplashKeys` in `admin_app/lib/core/keys.dart`), so only the board's own keys prove the app got past it.

## G-ADMIN-02: Read a day's board
Roles: Admin; seen by: -
Start: signed in; slots exist for today.
Steps:
1. Admin: looks at today's board.
2. Admin: taps another day in the date strip.
3. Admin: (optionally) uses the calendar button to jump to a date.
End, on screen: each slot as a card with its time range, price, status chip, and for a booked slot the customer's name and phone.
End, in the data: none changed.
Keys: ScheduleKeys.dayTab(<yyyy-MM-dd>), ScheduleKeys.calendarButton, ScheduleKeys.slotMenu(<slot id>)
Money: M-07
Status: new

## G-ADMIN-03: Generate slots for a date range
Roles: Admin; seen by: Player
Start: signed in; a future range with no slots yet.
Steps:
1. Admin: taps the generate button on the board.
2. Admin: leaves the mode on "Generate slots", sets From and To.
3. Admin: taps the submit button.
End, on screen: a snackbar "N slots created, M skipped"; the board shows the standard grid for those days.
End, in the data: one `Slots` row per start time in the grid (`PitchClock.cs:34-49`), each priced at `PitchSettings.DefaultPrice`, BusinessDate set, StartsAt unique.
Keys: ScheduleKeys.generateButton, GeneratePricesKeys.modeSelector, GeneratePricesKeys.fromDateTile, GeneratePricesKeys.toDateTile, GeneratePricesKeys.submitButton
Money: M-01, C-07, C-08
Status: new

## G-ADMIN-04: Set prices in bulk for a range
Roles: Admin; seen by: Player
Start: slots exist for a future range at the default price.
Steps:
1. Admin: opens generate/prices, switches the mode to "Bulk price".
2. Admin: sets the range, types the price, optionally picks weekdays and a time window.
3. Admin: taps "Apply prices".
End, on screen: "N slots updated"; the board shows the new price on exactly the matching slots.
End, in the data: `Slots.Price` changed only on slots whose BusinessDate is in range, whose weekday is selected (if any) and whose local start is inside the window (if any); every other slot untouched; no booking's price changed.
Keys: ScheduleKeys.generateButton, GeneratePricesKeys.modeSelector, GeneratePricesKeys.fromDateTile, GeneratePricesKeys.toDateTile, GeneratePricesKeys.priceField, GeneratePricesKeys.weekdayChip(<1-7>), GeneratePricesKeys.fromTimeTile, GeneratePricesKeys.toTimeTile, GeneratePricesKeys.submitButton
Money: M-04
Status: new

## G-ADMIN-05: Add a slot by hand
Roles: Admin; seen by: Player
Start: signed in; a time on the board that has no slot.
Steps:
1. Admin: taps the add-slot button.
2. Admin: picks a start and an end time, types a price.
3. Admin: taps Save.
End, on screen: back on the board, the new slot card with that time and price.
End, in the data: one `Slots` row, BusinessDate derived from the start time (an after-midnight start belongs to the previous business date, `PitchClock.cs:24-29`), no overlap with any other slot.
Keys: ScheduleKeys.addSlotFab, SlotEditorKeys.startTimeTile, SlotEditorKeys.endTimeTile, SlotEditorKeys.priceField, SlotEditorKeys.saveButton
Money: M-02, C-07
Status: new

## G-ADMIN-06: Edit a slot's time and price
Roles: Admin; seen by: Player
Start: a future slot with no active booking.
Steps:
1. Admin: opens the slot's action menu and picks "Edit slot".
2. Admin: changes the price and the end time.
3. Admin: taps Save.
End, on screen: the board shows the new time and price.
End, in the data: `Slots.StartsAt`, `EndsAt`, `Price` changed; BusinessDate recomputed; no booking touched.
Keys: ScheduleKeys.slotMenu(<slot id>), ScheduleKeys.slotMenuItem(<slot id>.edit), SlotEditorKeys.priceField, SlotEditorKeys.endTimeTile, SlotEditorKeys.saveButton
Money: M-02, M-06
Status: new

## G-ADMIN-07: Close a slot and reopen it
Roles: Admin; seen by: Player
Start: a future slot with no active booking.
Steps:
1. Admin: picks "Close" from the slot's menu.
2. Admin: checks the player app sees it closed.
3. Admin: picks "Reopen".
End, on screen: the slot reads Closed, then Available again; the player's board shows it unbookable, then bookable.
End, in the data: `Slots.IsClosed` true, then false.
Keys: ScheduleKeys.slotMenu(<slot id>), ScheduleKeys.slotMenuItem(<slot id>.close), ScheduleKeys.slotMenuItem(<slot id>.reopen)
Money: none
Status: new

## G-ADMIN-08: Delete a slot that never had a booking
Roles: Admin; seen by: Player
Start: a slot with no bookings of any status.
Steps:
1. Admin: opens the slot's menu and picks "Edit slot".
2. Admin: taps Delete and confirms.
End, on screen: the slot is gone from the board and from the player's list.
End, in the data: the `Slots` row deleted.
Keys: ScheduleKeys.slotMenu(<slot id>), ScheduleKeys.slotMenuItem(<slot id>.edit), SlotEditorKeys.deleteButton, DialogKeys.confirmButton
Money: none
Status: new

## G-ADMIN-09: Change one slot's price from the board
Roles: Admin; seen by: Player
Start: a future slot at 200.
Steps:
1. Admin: opens the slot's menu and picks "Edit price".
2. Admin: types a new price and taps Save.
End, on screen: the sheet closes; the slot card shows the new price; the player's board shows the same new price.
End, in the data: `Slots.Price` changed for that slot only.
Keys: ScheduleKeys.slotMenu(<slot id>), ScheduleKeys.slotMenuItem(<slot id>.editPrice), PriceSheetKeys.priceField, PriceSheetKeys.saveButton
Money: M-03, M-07
Status: new
Gap: the price sheet starts with the stored price rounded to a whole number (`price_sheet.dart:21`), so a decimal price cannot be seen or kept without retyping (money-rules.md G-1).

## G-ADMIN-10: Book a slot for a walk-in customer
Roles: Admin; seen by: Player
Start: an Available future slot today.
Steps:
1. Admin: picks "Book" from the slot's menu.
2. Admin: types the customer's name and phone.
3. Admin: taps "Confirm booking".
End, on screen: "Booking added"; the slot card shows the customer's name and phone; the booking appears in Bookings as Confirmed.
End, in the data: one `Bookings` row with UserId null, CreatedByAdmin true, Status=Confirmed, PriceAtBooking=the slot's price, phone normalised.
Keys: ScheduleKeys.slotMenu(<slot id>), ScheduleKeys.slotMenuItem(<slot id>.book), AddBookingKeys.customerNameField, AddBookingKeys.customerPhoneField, AddBookingKeys.submitButton
Money: M-05
Status: new

## G-ADMIN-11: Cancel a booking with a reason
Roles: Admin; seen by: Player
Start: a confirmed booking by the test player.
Steps:
1. Admin: opens the booking's cancel screen from the board menu or from Bookings.
2. Admin: types a reason and taps the cancel button, then confirms.
End, on screen: "Booking cancelled"; the card reads Cancelled; the slot is Available again.
End, in the data: Status=Cancelled, CancelledBy=Admin, CancelledByUserId=the admin, CancelReason=the typed reason, CancelledAt set; a push is attempted to the player's devices.
Keys: ScheduleKeys.slotMenu(<slot id>), ScheduleKeys.slotMenuItem(<slot id>.cancelBooking), CancelBookingKeys.reasonField, CancelBookingKeys.submitButton, DialogKeys.confirmButton, BookingsKeys.cancelButton(<booking id>)
Money: none
Status: new

## G-ADMIN-12: Find bookings by date, status, name or phone
Roles: Admin; seen by: -
Start: bookings exist in several statuses.
Steps:
1. Admin: opens Bookings.
2. Admin: types part of a name, then part of a phone, in the search field.
3. Admin: picks a status chip.
4. Admin: picks a date, then clears it.
End, on screen: only the matching bookings; the counts and cards follow each filter; the empty state appears when nothing matches.
End, in the data: none changed.
Keys: BookingsKeys.searchField, BookingsKeys.statusChip(all), BookingsKeys.statusChip(Confirmed), BookingsKeys.statusChip(Held), BookingsKeys.statusChip(Cancelled), BookingsKeys.statusChip(Expired), BookingsKeys.dateChip
Money: none
Status: new
Gap: the bookings tab itself is reached by the bottom navigation bar, which has no keys at all in this app (see the prerequisite gaps).

## G-ADMIN-13: See how many confirmed bookings a player has
Roles: Admin; seen by: -
Start: a player with at least one confirmed booking.
Steps:
1. Admin: opens Users and searches for the player.
2. Admin: reads the count on the card.
End, on screen: "N confirmed bookings" for that player.
End, in the data: N = every confirmed booking that player has ever had (no date limit, cancelled and expired not counted, `UserService.cs:59-62`).
Keys: UsersKeys.searchField
Money: C-13
Status: new

## G-ADMIN-14: Block a player
Roles: Admin; seen by: Player
Start: an unblocked player account.
Steps:
1. Admin: opens Users, finds the player, taps "Block user".
2. Admin: confirms.
End, on screen: the card shows "Blocked"; the button now says "Unblock user".
End, in the data: `AspNetUsers.IsBlocked=true`; that player's refresh tokens revoked; the player can no longer sign in or book (G-PLAYER-28).
Keys: UsersKeys.searchField, UsersKeys.blockButton(<user id>), DialogKeys.confirmButton
Money: none
Status: new

## G-ADMIN-15: Unblock a player
Roles: Admin; seen by: Player
Start: a blocked player.
Steps:
1. Admin: taps "Unblock user" and confirms.
2. Player: signs in again.
End, on screen: the "Blocked" label is gone; the player signs in and books normally.
End, in the data: `IsBlocked=false`.
Keys: UsersKeys.blockButton(<user id>), DialogKeys.confirmButton
Money: none
Status: new

## G-ADMIN-16: Change the pitch settings
Roles: Admin; seen by: Player
Start: signed in; the settings row holds the staging baseline.
Steps:
1. Admin: opens Settings.
2. Admin: changes the default price and the player cancel window.
3. Admin: turns the upcoming-bookings limit off, then on again with a new number.
4. Admin: taps Save.
End, on screen: "Settings saved"; the form reloads with the new values; the player app shows the new default price on newly generated slots and the new cancel window on new bookings.
End, in the data: the single `PitchSettings` row updated (hours, SlotMinutes, DefaultPrice, HoldMinutes, ContactPhone, ReminderMinutesBefore, PlayerCancelMinutes, BookingWindowDays, MaxActiveHoldsPerPlayer, MaxUpcomingBookingsPerPlayer).
Keys: SettingsKeys.contactPhoneField, SettingsKeys.openingTimeTile, SettingsKeys.closingTimeTile, SettingsKeys.slotMinutesField, SettingsKeys.defaultPriceField, SettingsKeys.holdMinutesField, SettingsKeys.playerCancelMinutesField, SettingsKeys.reminderMinutesField, SettingsKeys.windowDaysSwitch, SettingsKeys.windowDaysField, SettingsKeys.activeHoldsSwitch, SettingsKeys.activeHoldsField, SettingsKeys.upcomingSwitch, SettingsKeys.upcomingField, SettingsKeys.saveButton
Money: M-01, C-01, C-02, C-04, C-05, C-06
Status: new
Note: this goal changes the answer key's inputs. A walk that runs it must restore the baseline afterwards, and every other walk must read the settings in force rather than assume the defaults (money-rules.md G-12).

## G-ADMIN-17: Send an announcement now
Roles: Admin; seen by: Player
Start: at least one player account (the test player), both languages written.
Steps:
1. Admin: opens Announcements from the account tab.
2. Admin: taps "New announcement", picks a type and the audience.
3. Admin: writes the Arabic and the English title and body.
4. Admin: taps Send, reads the recipient/device preview, confirms.
End, on screen: "Announcement sent"; the list shows it as Sent with its counts.
End, in the data: one `Announcements` row Status=Sent with RecipientCount/DeliveredCount/FailedCount; one `UserNotifications` row per recipient player, in that player's language; pushes only to players who allow that type.
Keys: AccountKeys.announcementsTile, AnnouncementsKeys.newAnnouncementFab, ComposeKeys.typeChip(Announcement), ComposeKeys.audienceChip(AllPlayers), ComposeKeys.titleArField, ComposeKeys.bodyArField, ComposeKeys.titleEnField, ComposeKeys.bodyEnField, ComposeKeys.submitButton, DialogKeys.confirmButton
Money: C-10, C-11, C-12
Status: new

## G-ADMIN-18: Schedule an announcement
Roles: Admin; seen by: Player
Start: same as G-ADMIN-17.
Steps:
1. Admin: writes the announcement, turns "Schedule" on.
2. Admin: picks a date and a time in the future (up to 60 days ahead).
3. Admin: taps Schedule and confirms.
End, on screen: "Announcement scheduled"; the list shows it as Scheduled with a Cancel action; at the scheduled time it becomes Sent.
End, in the data: `Announcements.Status=Scheduled`, `ScheduledFor` set; the dispatch job picks it up within 15 seconds of its time (`Jobs.cs:58-79`).
Keys: AccountKeys.announcementsTile, AnnouncementsKeys.newAnnouncementFab, ComposeKeys.titleArField, ComposeKeys.bodyArField, ComposeKeys.scheduleSwitch, ComposeKeys.submitButton, DialogKeys.confirmButton
Money: C-10
Status: new
Gap: the "pick when" button in the composer has no key (`compose_screen.dart:274-279`), so the date/time step cannot be driven by key today.

## G-ADMIN-19: Cancel a scheduled announcement
Roles: Admin; seen by: Player
Start: a Scheduled announcement whose time has not come.
Steps:
1. Admin: opens Announcements.
2. Admin: taps Cancel on the scheduled item and confirms.
End, on screen: the item reads Cancelled and no longer offers Cancel; no inbox rows are created.
End, in the data: `Status=Cancelled`; no `UserNotifications` rows for it.
Keys: AnnouncementsKeys.cancelButton(<announcement id>), DialogKeys.confirmButton
Money: C-10
Status: new

## G-ADMIN-20: Read an announcement's delivery counts
Roles: Admin; seen by: -
Start: a Sent announcement.
Steps:
1. Admin: opens Announcements and reads the counts on the sent item.
End, on screen: recipients, delivered and failed numbers under the item.
End, in the data: RecipientCount = players with an inbox row; DeliveredCount = distinct push tokens accepted minus failed; FailedCount = failed tokens.
Keys: none (the three counts have no keys)
Money: C-12
Status: new
Gap: the counts are the numbers a person would question first and they carry no keys, so they can only be read as text (allowed for confirmation, not for reaching). Worth adding keys before the walk.

## G-ADMIN-21: Read the account page
Roles: Admin; seen by: -
Start: signed in.
Steps:
1. Admin: opens the Account tab.
2. Admin: reads the venue card and the two counters.
End, on screen: the admin's name, email and role; the venue name, phone and hours; "Today" = today's confirmed bookings and "Players" = the number of players.
End, in the data: none changed.
Keys: AccountKeys.announcementsTile, AccountKeys.languageSelector, AccountKeys.logoutButton
Money: C-14
Status: new
Gap: the two counters have no keys, and they stop counting at 10 pages then show "N+".

## G-ADMIN-22: Change the admin app language
Roles: Admin; seen by: -
Start: signed in, Arabic.
Steps:
1. Admin: opens Account, switches the selector to English.
2. Admin: closes and reopens the app.
End, on screen: the app in English, laid out left to right, and still English after a restart.
End, in the data: the language is stored on the device; the admin's `PreferredLanguage` is not sent by this screen.
Keys: AccountKeys.languageSelector
Money: none
Status: new

## G-ADMIN-23: Sign out of the admin app
Roles: Admin; seen by: -
Start: signed in.
Steps:
1. Admin: opens Account, taps "Log out", confirms.
End, on screen: the sign-in screen.
End, in the data: the refresh token revoked.
Keys: AccountKeys.logoutButton, DialogKeys.confirmButton
Money: none
Status: new

## G-ADMIN-24: Watch the board when a player books
Roles: Player then Admin; seen by: Admin
Start: the admin has the board open on a day with an Available slot; the player holds and confirms that slot.
Steps:
1. Player: holds and confirms the slot (G-PLAYER-07).
2. Admin: keeps looking at the board.
End, on screen: within a few seconds (live poke, or the 30-second fallback poll) the slot reads Booked with the player's nickname.
End, in the data: the booking the player created.
Keys: ScheduleKeys.dayTab(<yyyy-MM-dd>), ScheduleKeys.slotMenu(<slot id>)
Money: M-05
Status: new

## G-ADMIN-25: The board refuses an illegal change
Roles: Admin; seen by: -
Start: a slot with a confirmed booking; a slot that had a booking cancelled.
Steps:
1. Admin: tries to change the booked slot's time.
2. Admin: tries to close the booked slot.
3. Admin: tries to delete the slot that has a cancelled booking.
4. Admin: tries to create a slot that overlaps an existing one.
End, on screen: each attempt is refused with its own message; nothing changes.
End, in the data: `Slots` unchanged; no new slot.
Keys: ScheduleKeys.slotMenu(<slot id>), ScheduleKeys.slotMenuItem(<slot id>.edit), ScheduleKeys.addSlotFab, SlotEditorKeys.saveButton, SlotEditorKeys.closedSwitch
Money: none
Status: new

## G-ADMIN-26: The composer refuses an incomplete announcement
Roles: Admin; seen by: -
Start: the composer open, empty.
Steps:
1. Admin: taps Send with nothing written.
2. Admin: writes only an Arabic title, no body.
3. Admin: writes both languages, turns Schedule on, picks a time in the past.
End, on screen: three different refusals; nothing is created.
End, in the data: no `Announcements` row.
Keys: ComposeKeys.titleArField, ComposeKeys.bodyArField, ComposeKeys.scheduleSwitch, ComposeKeys.submitButton
Money: none
Status: new

## G-ADMIN-27: The announcement rate limits hold
Roles: Admin; seen by: -
Start: one announcement just created.
Steps:
1. Admin: creates a second announcement immediately (inside the 10-second cooldown).
End, on screen: a refusal naming the cooldown; the second announcement is not created.
End, in the data: one `Announcements` row only.
Keys: AnnouncementsKeys.newAnnouncementFab, ComposeKeys.titleArField, ComposeKeys.bodyArField, ComposeKeys.submitButton
Money: C-10
Status: new
Note: the hourly and daily caps (20 / 100) are not worth walking by hand; they are listed for the frozen tests only if a test can set them low.

## G-ADMIN-28: The admin sign-in refuses wrong credentials
Roles: Admin; seen by: -
Start: app freshly installed, no session; the seeded admin account, and a password that is not its own.
Steps:
1. Admin: types the account's email and a wrong password.
2. Admin: taps "Sign in".
End, on screen: still the sign-in screen, with the app's error snack bar carrying the message the refusal maps to (`lib/core/network/failure_messages.dart` via `SnackBarHelper.showError`); no board, nothing signed in.
End, in the data: no new `RefreshTokens` row.
Keys: LoginKeys.emailField, LoginKeys.passwordField, LoginKeys.signInButton
Money: none
Status: new
Note: a server error (5xx) is the same snack bar through the same mapping, but no walk induces one: it would need the staging API to fail on purpose.

## G-ADMIN-29: The header is this admin's own club
Roles: Club admin; seen by: -
Start: signed in as the staging club admin; the club row holds its name and (optionally) a logo.
Steps:
1. Admin: signs in.
2. Admin: looks at the top of every tab.
3. Admin: renames the club from another device or the API, then brings the app back to the foreground.
End, on screen: the header above the five tabs shows the club's name and logo, not the fixed Marmah 90 mark; after the rename and resume it shows the new name without a sign-in.
End, in the data: nothing changed by looking; the rename is the step that changes `Clubs.Name`.
Keys: ShellKeys.navBar (the header itself carries no key; the name is the assertion)
Money: none
Status: new
Note: the app reads `/admin/club` on every resume, so a renamed club appears without signing out.

## G-ADMIN-30: An account that is not a club admin is refused, and a club can apply
Roles: Player, then a club applicant with no account; seen by: -
Start: the player account from the vault; the staging API reachable.
Steps:
1. Player: opens the admin app and signs in with the player's email and password.
2. Player: reads the refusal.
3. Applicant: taps "Register your club" on the sign-in screen.
4. Applicant: fills club name, phone, address, city, contact name and email, adds a note, submits.
5. Applicant: reads the confirmation and taps back to sign in.
End, on screen: step 2 shows that this app is for club admins and that a player signs in on the player app; step 5 shows the application received with the two business day promise.
End, in the data: no session is stored for the player; one `Clubs` row Status=PENDING with ContactName, ContactEmail and the note, and one `AuditLog` row for the submission.
Keys: LoginKeys.emailField, LoginKeys.passwordField, LoginKeys.signInButton, LoginKeys.registerClub, RegisterClubKeys.clubName, RegisterClubKeys.phone, RegisterClubKeys.address, RegisterClubKeys.city, RegisterClubKeys.contactName, RegisterClubKeys.contactEmail, RegisterClubKeys.note, RegisterClubKeys.submit, RegisterClubKeys.backToSignIn
Money: none
Status: new
Note: the submitted row stays PENDING, so it never appears in the player app's marketplace (G-PLAYER marketplace goal) and no admin can sign in as it until a super admin approves it in phase D.
