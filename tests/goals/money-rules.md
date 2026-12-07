# Money rules and the answer key: Marmah 90

Kept with the goals files in `tests/goals/`. Built from the code on 2026-12-06 (staging branch, merge `3e69585`). Owner approval pending: nothing here is an approved answer key yet.

No money moves through either app. There is no payment, card, wallet, invoice, refund or fee anywhere in `backend/`, `player_app/` or `admin_app/` (searched for fee, tax, discount, coupon, total, refund, payment). A booking is paid in cash at the pitch: player app string `cashAtPitch` = "Pay cash at the pitch" / "الدفع نقداً في الملعب". So every rule below is either a price that is shown and stored, or a count/date that decides whether a person can book or cancel.

Two sets of values exist for the settings-driven rules: the code defaults in `backend/Marmah90.Data/Entities/PitchSettings.cs` and the live values in the single `PitchSettings` row. The live row wins for the answer key. Staging baseline set by the owner at 14:02 EET on 2026-12-07: `playerCancelMinutes=10`, `holdMinutes=10`, `bookingWindowDays=14`, seven slots a day starting 13:00 (13:00, 14:30, 16:00, 17:30, 19:00, 20:30, 22:00, each 90 minutes), price 200 EGP (values read from `GET /pitch` and `GET /slots` on 2026-12-06; the cancel window was 180 then). The code defaults are different (cancel 10, open 15:00), so no walk may assume them.

## Prices

## M-01: The price of a generated slot is the pitch's default price
Formula: slot price = `PitchSettings.DefaultPrice` at the moment the slot row is created.
Value(s): code default 200 (`PitchSettings.cs:11`); staging observed 200 EGP; the admin can change it in Settings.
Where: `backend/Marmah90.Services/Services/SlotService/SlotService.cs:260` (also the top-up job, `Jobs.cs:102`)
Shown on: player home slot card and slot sheet; admin board slot card.
Owner: open question (G-3 is about zero; the default itself is fine to approve)

## M-02: A slot created or edited by hand takes the price the admin types
Formula: slot price = the number typed in the slot editor or the price sheet.
Value(s): 0 to 100000, two decimals allowed (`Validators.cs:42-43`; column precision `Configurations.cs:37`).
Where: `SlotService.cs:96` (create), `SlotService.cs:154` (edit), `admin_app/lib/features/schedule/presentation/pages/slot_editor_screen/slot_editor_screen.dart:114-119`
Shown on: admin board; player board and sheet.
Owner: approve the range and the zero (G-3)

## M-03: One slot's price can be changed from the board
Formula: slot price = the number typed in the price sheet for that slot.
Where: `SlotService.cs:154`; `admin_app/.../schedule_screen.dart:144-146` → `price_sheet.dart`
Shown on: admin board; player board.
Owner: approved by code

## M-04: Bulk price sets one price across a range, optionally filtered by weekday and time window
Formula: for every slot whose BusinessDate is inside [from, to], whose weekday is in the chosen set (when a set is chosen), and whose local start time falls inside [fromTime, toTime) (when a window is chosen), set price = the typed price. A time after midnight sorts after the evening times in the same session, so 00:30 counts as later than 23:00 (`SlotService.cs:282-286`).
Where: `SlotService.cs:203-236` (filters at 219-228, write at 230)
Shown on: snackbar "N slots updated"; the board.
Owner: approved by code

## M-05: A booking keeps the slot's price at the moment it is made
Formula: `Booking.PriceAtBooking` = `Slot.Price` when the booking is created (hold, or admin walk-in).
Where: `BookingService.cs:82` (player hold), `BookingService.cs:257` (admin walk-in)
Shown on: hold screen, my bookings card, booking details, admin bookings card.
Owner: open question (G-8)

## M-06: A later price change never moves an existing booking
Where: the only writes to `Slot.Price` are `SlotService.cs:96,154,230`; nothing writes `Booking.PriceAtBooking` after creation.
Owner: open question (G-8)

## M-07: How a price reads on the phone
Formula: a whole amount shows with no decimals; any other amount shows exactly 2 decimals; the currency label follows the app language: "{amount} EGP" in English, "{amount} ج.م." in Arabic.
Where: `player_app/lib/core/helpers/format_helper.dart:44-47` and `admin_app/lib/core/helpers/format_helper.dart:44-47`; `player_app/assets/translations/en.json` and `ar.json` key `price`; `admin_app/assets/translations/en.json` and `ar.json` key `price` (same two shapes as the player app).
Shown on: every price in both apps.
Owner: approve the two-decimal shape; G-1 and G-2 record where it disagrees with the inputs

## M-08: No totals, fees, taxes, discounts or refunds exist
Where: no code in `backend/`, `player_app/`, `admin_app/`. One booking is one slot at one price; there is no party size, quantity or player count anywhere.
Owner: open question (G-4)

## Counts and dates that decide access

## C-01: A hold expires HoldMinutes after it is created
Where: `BookingService.cs:84`; default 10 (`PitchSettings.cs:12`); allowed 1..60 (`Validators.cs:179`); the job flips stale holds every 30 seconds (`Jobs.cs:16-33`); a held row past its timer already reads Expired (`BookingMapper.cs:11-14`).
Shown on: hold screen countdown, home banner, my bookings resume button.
Owner: approved by code; staging 10 minutes (owner baseline, 2026-12-07), not exposed by `/pitch`, read it from `GET /admin/settings` at walk time.

## C-02: A player can cancel a confirmed booking until PlayerCancelMinutes after the HOLD was created
Formula: cancel allowed while now <= Booking.CreatedAt + PlayerCancelMinutes (CreatedAt is set when the hold is made, not when it is confirmed).
Where: `BookingService.cs:150-159` (check), `BookingMapper.cs:16-25` (the `CanCancelUntil` the app counts down to).
Value(s): code default 10 (`PitchSettings.cs:16`); staging 10 minutes (owner baseline set 2026-12-07; it was 180 on 2026-12-06).
Owner: open question (G-5)

## C-03: A live hold can be released by the player until it expires
Where: `BookingService.cs:150` (the `activeHold` branch of the same method).
Owner: approved by code

## C-04: Upcoming-booking cap per player
Formula: at most `MaxUpcomingBookingsPerPlayer` future bookings, counted as confirmed bookings whose slot has not ended plus live holds.
Where: `BookingService.cs:63-69`; `BookingWithSpecs.cs:66-70` (`Slot.EndsAt > now`, so a booking in progress still counts).
Value(s): code default 3 (`PitchSettings.cs:19`); allowed 1..50; off when the admin clears the limit.
Owner: open question (G-9)

## C-05: Active-hold cap per player
Where: `BookingService.cs:59-61`; default 1 (`PitchSettings.cs:18`).
Owner: approved by code

## C-06: Booking window
Formula: a player cannot hold a slot whose BusinessDate is more than `BookingWindowDays` after today's business date.
Where: `BookingService.cs:52-57`; default 14 (`PitchSettings.cs:17`); staging observed 14.
Business date: a slot after midnight belongs to the previous evening's date (`PitchClock.cs:24-29`).
Owner: approved by code

## C-07: The slot grid
Formula: slots run back to back from `OpenTime`, each `SlotMinutes` long, and the last one must end by `CloseTime`.
Where: `PitchClock.cs:34-49`; defaults Open 15:00, Close 02:00, 90 minutes (`PitchSettings.cs:8-10`) → 7 slots a day.
Staging observed 2026-12-06: 7 slots a day starting 13:00, last one 22:00-23:30, price 200.
Owner: approved by code; the staging values are the admin's, not the code's

## C-08: Generation horizon
Formula: slots are kept generated up to today's business date + BookingWindowDays + 7 days; one request may cover at most 120 days.
Where: `SlotService.cs:22-23,288-296`; the top-up job runs every 6 hours (`Jobs.cs:82-111`).
Owner: approved by code

## C-09: Reminder push
Formula: one reminder per confirmed booking whose slot starts within `ReminderMinutesBefore`, sent once (`ReminderSentAt`).
Where: `BookingMaintenanceService.cs:48-56`; `BookingWithSpecs.cs:61-63`; default 60 (`PitchSettings.cs:15`); job every minute (`Jobs.cs:38`).
Owner: approved by code

## C-10: Announcement limits
Formula: at least `CooldownSeconds` between two announcements by the same admin; at most `MaxPerHour` in an hour and `MaxPerDay` in a day; a scheduled time at most `MaxScheduleDays` ahead; a past time is clamped to now.
Where: `AnnouncementService.cs:48-63`; `Options.cs:26-33` (20 per hour, 100 per day, 10 s cooldown, 60 days).
Owner: approved by code

## C-11: The "booked this week" audience
Formula: players who are not blocked and have a confirmed booking whose slot starts between now and now + 7 days.
Where: `AnnouncementSpecs.cs:60-68`.
Owner: open question (G-6)

## C-12: Announcement counts
Formula: RecipientCount = players who got an inbox row; DeliveredCount = distinct push tokens accepted minus failed; FailedCount = failed tokens.
Where: `AnnouncementService.cs:142-203` (write at 198-203).
Owner: open question (G-7)

## C-13: The confirmed-booking count on the admin's user card
Formula: every confirmed booking that player has ever had; cancelled and expired are not counted; no date limit.
Where: `UserService.cs:59-62`; `BookingWithSpecs.cs:48-49`.
Owner: open question (is "all time" what the admin should see, or upcoming only?)

## C-14: The two counters on the admin account page
Formula: sum of the page sizes of today's confirmed bookings and of the player list, stopping after 10 pages and then showing "N+".
Where: `admin_app/.../auth/presentation/pages/account_screen.dart:105-132`.
Owner: open question (G-10)

## C-15: Token lifetimes
Formula: access token 15 minutes; refresh token 30 days, rotated on every refresh; password reset token 1 hour, single use.
Where: `Options.cs:9-10`; `AuthService.cs:28,94-111,161-203`.
Owner: approved by code

## Gaps

G-1. **Rounding on the way in.** The admin's three price inputs start with `toStringAsFixed(0)`, so a stored 200.50 shows as "201", and saving without retyping stores 201. `admin_app/.../price_sheet.dart:21`, `.../slot_editor_screen.dart:28`, `.../settings_form.dart:27`.
G-2. **One price, two shapes.** The backend stores two decimals and the player app renders 0 or 2; the admin inputs render whole numbers only. Nothing shows the admin the decimals the database holds.
G-3. **A price of 0 is allowed everywhere** (`Validators.cs:43`). Is a free slot a real state (a gift, a maintenance block) or should the minimum be 1?
G-4. **No party size or player count exists.** One booking is one slot regardless of how many people play. Confirm that is the product, because it decides what a price means.
G-5. **The cancel window counts from the hold, not from the confirmation** (`BookingService.cs:154`). A player who takes a while to confirm gets a shorter window than the number in Settings suggests.
G-6. **"Booked this week" is a rolling 7 days from now** (`AnnouncementSpecs.cs:63`), not a calendar week. Worth naming in the admin UI.
G-7. **Announcement counts mix players and devices on one card** (`AnnouncementService.cs:198-203`): recipients are people, delivered and failed are phones.
G-8. **A booking keeps its price while the slot's price moves** (M-05, M-06). Intended? And the player is shown the price they will pay only on the hold screen.
G-9. **A booking that has already started still counts against the upcoming cap** (`BookingWithSpecs.cs:70`), so a player at the pitch cannot book their next slot until the current one ends.
G-10. **The account page's counters stop at 10 pages** and show "N+" (`account_screen.dart:121-132`), so the number is a floor, not a count.
G-11. **The settings form shows 14 / 1 / 3 in the three limit fields when the limit is switched off** (`settings_form.dart:31-33`): a number on screen that the server does not hold, and a likely source of a wrong "expected" value.
G-12. **Staging's live settings differ from the code defaults** (cancel window 180 vs 10, opening 13:00 vs 15:00, price 200). Every expected number in a walk must come from `GET /admin/settings` at walk time.
