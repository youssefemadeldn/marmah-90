# Goals: Marmah 90 player app (player_app)

Where it runs: staging flavor only. `flutter build apk --release --flavor staging --dart-define=ENVIRONMENT=staging` (CI job in `.github/workflows/build-apks.yml`, artifact `marmah90-player-staging`, package `com.marmah90.player.staging`); API `https://marmah-staging-api.169.58.64.110.sslip.io/api/v1` (`player_app/lib/core/constants/api_constants.dart:7,10-14`). Never production (`com.marmah90.player`, `marmah-api...`).
Devices: Android emulator, one profile per role: 411x891 dp, 420 dpi, Android 14 (record the real profile on the first walk; the app is built for a 390x844 design size, `app_constants.dart:1-2`, so also run once at the smallest supported width).
Roles: Player (this app); Admin (admin_app) as an observer and the other actor in cross-role goals.
Reset: none yet. Booking cleanup is a soft cancel (status Cancelled), never a delete. A player may hold at most 3 future bookings and 1 live hold at a time (money-rules.md C-04, C-05), so walks must start from a known state. See the seed/reset proposal in the run report.
Accounts: Player `Marmah 90 staging player` (vault; staging.player@marmah90.com, role Player). Admin `Marmah 90 staging admin` (vault) for the "seen by" steps.
Answer key: money-rules.md (owner-approved 2026-12-07)
Last walk: none yet

Money: no money moves in this app. Payment is cash at the pitch ("Pay cash at the pitch", `assets/translations/en.json` `cashAtPitch`). Every price is the slot's price (money-rules.md M-01..M-08).

---

## G-PLAYER-01: Open the app for the first time and land on sign-in
Roles: Player; seen by: -
Start: app freshly installed, no session stored, device online.
Steps (in words, as a person does them):
1. Player: opens the app.
2. Player: waits for the brand intro.
3. Player: arrives at the sign-in screen.
End, on screen: the animated brand splash, then the sign-in screen with email, password, "Forgot password", "Sign in" and "Create account".
End, in the data: no new rows.
Keys: SplashKeys.screen, LoginKeys.emailField, LoginKeys.passwordField, LoginKeys.signInButton, LoginKeys.forgotPasswordButton, LoginKeys.createAccountButton
Money: none
Status: new

## G-PLAYER-02: Create an account and land on the day's slots
Roles: Player; seen by: Admin
Start: not signed in; a phone number and an email that are not in use yet.
Steps:
1. Player: taps "Create account".
2. Player: types full name, a nickname of 3-20 characters, phone, email, password.
3. Player: taps "Create account".
End, on screen: the home screen with today's date strip and slot list; the app is signed in.
End, in the data: one `AspNetUsers` row with Role=Player, the typed nickname, the phone normalised to +20…, PreferredLanguage matching the device language; one `RefreshTokens` row.
Keys: LoginKeys.createAccountButton, RegisterKeys.fullNameField, RegisterKeys.nicknameField, RegisterKeys.phoneField, RegisterKeys.emailField, RegisterKeys.passwordField, RegisterKeys.submitButton, ShellKeys.navBar
Money: none
Status: new

## G-PLAYER-03: Sign in with email and password
Roles: Player; seen by: -
Start: not signed in; an existing player account.
Steps:
1. Player: types email and password.
2. Player: taps "Sign in".
End, on screen: home screen with slots for today.
End, in the data: a new `RefreshTokens` row for that user; access token accepted by `GET /me`.
Keys: LoginKeys.emailField, LoginKeys.passwordField, LoginKeys.signInButton
Money: none
Status: new

## G-PLAYER-04: Stay signed in across a restart, and past the 15-minute access token
Roles: Player; seen by: -
Start: signed in, on home.
Steps:
1. Player: closes the app completely and opens it again.
2. Player: (after leaving the app closed for more than 15 minutes) opens it and taps a slot.
End, on screen: step 1 lands on home without a login prompt; step 2 loads the slot sheet without an error.
End, in the data: the old refresh token is revoked and a new pair issued on refresh (rotation, `AuthService.cs:107-110`).
Keys: SplashKeys.screen, ShellKeys.homeTab, HomeKeys.slotCard(<slot id>), SlotSheetKeys.bookButton
Money: none
Status: new

## G-PLAYER-05: Recover a forgotten password
Roles: Player; seen by: -
Start: not signed in; a player account whose mailbox the walk can read.
Steps:
1. Player: taps "Forgot password" on the sign-in screen.
2. Player: types the account email and taps "Send reset link".
3. Player: sees the confirmation, then opens the emailed link and sets a new password.
4. Player: returns to the app and signs in with the new password.
End, on screen: step 3 shows the app's neutral message "If the email exists, a reset link was sent."; steps 3-4 continue outside the app on whatever page the link opens, then a successful sign-in.
End, in the data: one `PasswordResetTokens` row (hashed, 1-hour life), later `UsedAt` set; all that user's refresh tokens revoked; the password changed.
Keys: LoginKeys.forgotPasswordButton, ForgotPasswordKeys.emailField, ForgotPasswordKeys.submitButton
Money: none
Status: new
Known gap: the app has no screen for the reset link; the link target is `AppLinks:PasswordResetUrl` from the server environment, which the repo does not show. If that page does not exist, this goal ends outside the app and the step after the email cannot be walked. Also unverified: whether Resend is configured on staging, so whether the email arrives at all.

## G-PLAYER-06: Browse the schedule by day and read each slot's status and price
Roles: Player; seen by: -
Start: signed in; the next 7 business days have slots (generated).
Steps:
1. Player: on home, looks at the date strip and the slot list for today.
2. Player: taps another day in the strip.
3. Player: reads the times, prices and status chips.
End, on screen: the chosen day's slots, each with its time range, price in EGP and a status chip (Available / Held / Booked / Playing now / Booking closed / Closed / Past); the date card shows how many slots are available.
End, in the data: none changed.
Keys: ShellKeys.homeTab, HomeKeys.dateStrip, HomeKeys.dayTab(<yyyy-MM-dd>), HomeKeys.slotList, HomeKeys.slotCard(<slot id>)
Money: M-07 (price format), M-01 (generated price)
Status: new

## G-PLAYER-07: Hold a slot and confirm the booking inside the hold window
Roles: Player; seen by: Admin
Start: signed in; at least one Available slot in the future inside the booking window; the player has fewer than 3 future bookings and no live hold.
Steps:
1. Player: taps the slot card.
2. Player: reads the slot sheet (date, time, price, "Pay cash at the pitch") and taps "Book".
3. Player: on the hold screen, reads the countdown and taps "Confirm booking".
End, on screen: a "Booking confirmed" message and the My bookings tab with the booking listed under Upcoming, status Confirmed.
End, in the data: one `Bookings` row: Status=Confirmed, UserId=the player, PriceAtBooking=the slot's price at hold time, ConfirmedAt set, HoldExpiresAt null; the slot reads Booked to everyone.
Keys: HomeKeys.slotCard(<slot id>), SlotSheetKeys.bookButton, HoldKeys.countdown, HoldKeys.confirmButton, MyBookingsKeys.upcomingTab, MyBookingsKeys.card(<booking id>)
Money: M-05, M-07
Status: new

## G-PLAYER-08: Release a hold instead of confirming it
Roles: Player; seen by: Admin
Start: signed in; a live hold created in the previous step's screen.
Steps:
1. Player: on the hold screen, taps "Release slot".
End, on screen: back on home, a "Hold cancelled" message, the slot Available again.
End, in the data: the booking Status=Cancelled, CancelledBy=Player, CancelledAt set, HoldExpiresAt null; the slot free for others.
Keys: HoldKeys.releaseButton, HomeKeys.slotCard(<slot id>)
Money: none
Status: new

## G-PLAYER-09: Let a hold run out and see it released
Roles: Player; seen by: Admin
Start: a live hold whose HoldMinutes will elapse during the walk (the admin sets HoldMinutes to 1 for this goal, or the hold is seeded with an expiry a minute away).
Steps:
1. Player: holds a slot and does not confirm.
2. Player: watches the countdown reach zero.
End, on screen: the home banner turns into "Slot released" with "The hold time ended and the slot was released."; My bookings no longer offers to resume it.
End, in the data: booking Status=Expired, CancelledBy=System, CancelledAt set (by the 30-second job, `Jobs.cs:16-33`, or the effective-status read before it); the slot Available.
Keys: HoldKeys.countdown, HomeKeys.holdBanner
Money: C-01
Status: new

## G-PLAYER-10: Resume a live hold from the home banner
Roles: Player; seen by: -
Start: signed in, one live hold, sitting on home.
Steps:
1. Player: sees the banner with the countdown and taps "Complete booking".
2. Player: confirms.
End, on screen: the hold screen with the same slot and price, then Confirmed in My bookings.
End, in the data: as G-PLAYER-07.
Keys: HomeKeys.holdBanner, HomeKeys.holdBannerResumeButton, HoldKeys.confirmButton
Money: C-01, M-05
Status: new

## G-PLAYER-11: Resume a live hold from My bookings
Roles: Player; seen by: -
Start: signed in, one live hold.
Steps:
1. Player: opens My bookings, Upcoming.
2. Player: taps "Complete booking" on the held booking.
3. Player: confirms.
End, on screen: Confirmed card under Upcoming.
End, in the data: as G-PLAYER-07.
Keys: ShellKeys.myBookingsTab, MyBookingsKeys.upcomingTab, MyBookingsKeys.resumeHoldButton, HoldKeys.confirmButton
Money: C-01
Status: new

## G-PLAYER-12: Cancel a confirmed booking inside the cancel window
Roles: Player; seen by: Admin
Start: a confirmed booking created less than PlayerCancelMinutes ago (staging 10 minutes, owner baseline set 2026-12-07; the window counts from the hold).
Steps:
1. Player: opens My bookings, Upcoming, and the booking's card.
2. Player: taps "Cancel booking  <countdown>", then confirms "Yes".
End, on screen: a "Booking cancelled" message; the card shows Cancelled; the slot is Available again on home. A cancel attempted once the slot has started is refused with its own message, and the booking stays Confirmed.
End, in the data: Status=Cancelled, CancelledBy=Player, CancelledAt set.
Keys: MyBookingsKeys.card(<booking id>), BookingKeys.cancelButton, DialogKeys.confirmButton
Money: C-02, C-03
Status: new

## G-PLAYER-13: After the cancel window closes, contact the admin instead
Roles: Player; seen by: -
Start: a confirmed booking older than the cancel window.
Steps:
1. Player: opens the booking.
2. Player: reads "To cancel, contact the admin" and taps "Call the admin".
End, on screen: no Cancel button; the contact text and a call button with the pitch's phone number; the dialer opens with that number.
End, in the data: none changed.
Keys: BookingKeys.cancelButton (must be absent), BookingKeys.callAdminButton
Money: C-02
Status: new
Note: opening the dialer is system UI; the emulator needs a dialer app. If it has none, the goal is "not walked" at the last step and the rest still counts.

## G-PLAYER-14: Review past bookings
Roles: Player; seen by: -
Start: at least one cancelled and one expired booking in the past.
Steps:
1. Player: opens My bookings and switches to "Past".
2. Player: reads the statuses.
End, on screen: the past list with Cancelled / Expired chips and prices; nothing from the future.
End, in the data: none changed.
Keys: ShellKeys.myBookingsTab, MyBookingsKeys.pastTab, MyBookingsKeys.card(<booking id>)
Money: M-07
Status: new

## G-PLAYER-15: Open a booking's details
Roles: Player; seen by: -
Start: at least one upcoming booking.
Steps:
1. Player: opens My bookings, Upcoming.
2. Player: taps the booking card.
End, on screen: the details screen: status chip, full date, time range, price, "Pay cash at the pitch", and the cancel block or the contact block.
End, in the data: none changed.
Keys: MyBookingsKeys.card(<booking id>), BookingKeys.cancelButton / BookingKeys.callAdminButton
Money: M-05, M-07
Status: new
Gap: the details screen itself has no key, so "the details screen opened" is asserted through the shared booking keys and its text.

## G-PLAYER-16: Update name, nickname and phone
Roles: Player; seen by: Admin
Start: signed in.
Steps:
1. Player: opens Profile.
2. Player: changes the nickname and the phone.
3. Player: taps Save.
End, on screen: "Profile saved"; the new values stay after leaving and returning to Profile.
End, in the data: `AspNetUsers.FullName`, `Nickname`, `PhoneNumber` updated (phone normalised); the admin's user list and the slot board show the new nickname for that player's bookings.
Keys: ShellKeys.profileTab, ProfileKeys.fullNameField, ProfileKeys.nicknameField, ProfileKeys.phoneField, ProfileKeys.saveButton
Money: none
Status: new

## G-PLAYER-17: Change the app language and have it saved
Roles: Player; seen by: -
Start: signed in, language Arabic (default).
Steps:
1. Player: opens Profile.
2. Player: switches the language selector to English.
3. Player: closes and reopens the app.
End, on screen: the whole app in English, laid out left to right; after a restart still English.
End, in the data: `PreferredLanguage=En` for that user.
Keys: ProfileKeys.languageSelector, ShellKeys.navBar
Money: none
Status: new

## G-PLAYER-18: Turn analytics on or off
Roles: Player; seen by: -
Start: signed in, on Profile.
Steps:
1. Player: flips the analytics switch.
2. Player: leaves Profile and returns.
End, on screen: the switch keeps the new state.
End, in the data: the consent is stored on the device (no server row).
Keys: ProfileKeys.analyticsSwitch
Money: none
Status: new

## G-PLAYER-19: Read the privacy policy
Roles: Player; seen by: -
Start: signed in, on Profile.
Steps:
1. Player: taps the privacy row.
End, on screen: the privacy screen with its six paragraphs, and back returns to Profile.
Keys: ProfileKeys.privacyTile, PrivacyKeys.screen
Money: none
Status: new

## G-PLAYER-20: Turn push notifications on and send a test notification
Roles: Player; seen by: -
Start: fresh app state so the system permission dialog appears; signed in; notifications not yet allowed.
Steps:
1. Player: opens Profile, then Notifications.
2. Player: in the diagnostics card, taps "Enable" (or "Open settings" after a denial) and answers the system dialog.
3. Player: taps "Send test".
End, on screen: the diagnostics line reads permission Allowed and registered Yes; a notification arrives with "If you can read this, notifications work."; the snackbar reports it was sent.
End, in the data: one `DeviceTokens` row for that user with the FCM token.
Keys: ProfileKeys.notificationsTile, NotificationsKeys.enablePushButton, NotificationsKeys.sendTestButton
Money: none
Status: new
Note: FCM on an emulator needs Google Play services and the staging Firebase project; if the token never arrives, this goal is a prerequisite gap, not an app failure.

## G-PLAYER-21: Choose which announcement types may push
Roles: Player; seen by: Admin
Start: signed in, all three switches on.
Steps:
1. Player: opens Notifications.
2. Player: turns Offers off.
3. Player: reopens the screen.
End, on screen: the switch stays off.
End, in the data: `AspNetUsers.NotifyOffers=false`; an Offer announcement to all players still lands in this player's inbox but sends no push (see G-ADMIN-17).
Keys: ProfileKeys.notificationsTile, NotificationsKeys.offersSwitch
Money: none
Status: new

## G-PLAYER-22: Read an announcement in the inbox
Roles: Player; seen by: Admin
Start: at least one unread inbox row for this player (an admin announcement was sent).
Steps:
1. Player: opens Notifications.
2. Player: taps the announcement tile.
3. Player: returns to Profile.
End, on screen: the announcement's title and body in the player's language; the tile no longer shows the unread dot; the Profile row's unread badge is gone or reduced.
End, in the data: `UserNotifications.ReadAt` set for that row.
Keys: ProfileKeys.notificationsTile, NotificationsKeys.tile(<notification id>)
Money: none
Status: new

## G-PLAYER-23: Mark every notification read
Roles: Player; seen by: -
Start: two or more unread inbox rows.
Steps:
1. Player: opens Notifications.
2. Player: taps "Mark all read".
End, on screen: no unread dots; the action button disappears.
End, in the data: `ReadAt` set on all of that player's unread rows.
Keys: NotificationsKeys.markAllReadButton
Money: none
Status: new

## G-PLAYER-24: Sign out
Roles: Player; seen by: -
Start: signed in, with a live hold maybe.
Steps:
1. Player: opens Profile and taps "Log out".
2. Player: confirms.
End, on screen: the sign-in screen.
End, in the data: that refresh token revoked; the device token unregistered from `DeviceTokens`.
Keys: ShellKeys.profileTab, ProfileKeys.logoutButton, DialogKeys.confirmButton
Money: none
Status: new

## G-PLAYER-25: See the admin's cancellation and its reason
Roles: Admin then Player; seen by: Player
Start: a confirmed booking, the admin cancels it with a reason.
Steps:
1. Admin: cancels the booking with a reason (G-ADMIN-11).
2. Player: opens the app, then the booking.
End, on screen: the booking reads Cancelled, "Cancelled by the admin" and the reason text; a push arrived if the device is registered.
End, in the data: Status=Cancelled, CancelledBy=Admin, CancelledByUserId=the admin, CancelReason=the typed reason.
Keys: MyBookingsKeys.card(<booking id>), BookingKeys.cancelButton (absent)
Money: none
Status: new

## G-PLAYER-26: Open the app from a booking notification
Roles: Admin then Player; seen by: Player
Start: the player's device has a registered push token; the admin cancels that player's booking.
Steps:
1. Admin: cancels the booking (the push "Booking cancelled" is sent).
2. Player: taps the notification (app closed, then app in background).
End, on screen: the app opens on that booking's details screen, showing it cancelled.
End, in the data: none changed by the tap.
Keys: none for the notification itself (system UI); the screen it opens is reached with the booking id (`push_service.dart:115-128`).
Money: none
Status: new
Note: needs a working push path on the emulator; otherwise a prerequisite gap.

## G-PLAYER-27: Watch a slot change while the board is open
Roles: Admin then Player; seen by: Player
Start: the player is looking at a day's board with an Available slot; the admin books that slot for a walk-in.
Steps:
1. Admin: books the slot for a walk-in customer (G-ADMIN-10).
2. Player: keeps looking at home.
End, on screen: within a few seconds (live poke, or the 30-second fallback poll) the slot reads Booked with the customer's name.
End, in the data: the booking the admin created.
Keys: HomeKeys.slotCard(<slot id>)
Money: M-05
Status: new

## G-PLAYER-28: A blocked player cannot book or sign in
Roles: Admin then Player; seen by: Player
Start: an active player account with no bookings; the admin blocks it.
Steps:
1. Admin: blocks the player (G-ADMIN-14).
2. Player: tries to sign in.
3. Player: (with an already-open session) tries to hold a slot.
End, on screen: sign-in refused with the account-blocked message; a hold refused with the same message; nothing is created.
End, in the data: `IsBlocked=true`; that player's refresh tokens revoked; no new booking.
Keys: LoginKeys.emailField, LoginKeys.passwordField, LoginKeys.signInButton, SlotSheetKeys.bookButton
Money: none
Status: new

## G-PLAYER-29: The limits and the window refuse a booking
Roles: Player; seen by: -
Start: a player with 3 future bookings (or 1 live hold, for the hold case).
Steps:
1. Player: tries to hold a fourth future slot.
2. Player: tries to hold a second slot while a hold is live.
3. Player: tries to hold a slot beyond the booking window (if the board shows one).
End, on screen: each attempt is refused with its own message (booking limit, active hold exists, outside the window); no booking is created.
End, in the data: `Bookings` unchanged.
Keys: HomeKeys.slotCard(<slot id>), SlotSheetKeys.bookButton
Money: C-04, C-05, C-06
Status: new

## G-PLAYER-30: Recover from a failed load
Roles: Player; seen by: -
Start: signed in, device offline.
Steps:
1. Player: opens the app with no connection.
2. Player: restores the connection and taps Retry.
End, on screen: a clear error state, then the day's slots once the retry succeeds.
End, in the data: none changed.
Keys: ShellKeys.homeTab
Money: none
Status: new

## G-PLAYER-31: Accept the analytics consent on first launch
Roles: Player; seen by: -
Start: app freshly installed, no session stored, no consent choice stored, device online.
Steps (in words, as a person does them):
1. Player: opens the app and lands on the sign-in screen.
2. Player: a few seconds later the analytics consent dialog appears over the sign-in screen ("Help improve Marmah 90").
3. Player: taps "Allow".
End, on screen: the dialog is gone and the sign-in screen is still there with email, password, "Forgot password", "Sign in" and "Create account"; the choice is stored, so the dialog does not come back on the next launch.
End, in the data: the consent choice is stored on the device (`analytics_consent` in secure storage); no server row.
Keys: LoginKeys.emailField, LoginKeys.passwordField, LoginKeys.forgotPasswordButton, LoginKeys.signInButton, LoginKeys.createAccountButton, DialogKeys.confirmButton, DialogKeys.cancelButton
Money: none
Status: new
Note: the dialog comes from `AnalyticsConsentGate` about 3 seconds after the first frame, and only when no choice is stored. "No thanks" is `DialogKeys.cancelButton` and ends the same way with analytics off; this goal walks the "Allow" path. Every other goal runs with the choice pre-seeded by the harness, so this dialog never appears inside a goal that does not own it.

## G-PLAYER-32: The sign-in refuses wrong credentials
Roles: Player; seen by: -
Start: app freshly installed, no session stored; an existing player account, and a password that is not its own.
Steps:
1. Player: types the account's email and a wrong password.
2. Player: taps "Sign in".
End, on screen: still the sign-in screen, with the app's error snack bar carrying the message the refusal maps to (`lib/core/network/failure_messages.dart` via `SnackBarHelper.showError`); no shell, no board, nothing signed in.
End, in the data: no new `RefreshTokens` row.
Keys: LoginKeys.emailField, LoginKeys.passwordField, LoginKeys.signInButton
Money: none
Status: new
Note: a server error (5xx) is the same snack bar through the same mapping, but no walk induces one: it would need the staging API to fail on purpose.

## G-PLAYER-33: Delete my own account
Roles: Player; seen by: -
Start: signed in, on Profile, an account whose only bookings are its own.
Steps:
1. Player: taps "Delete my account" at the bottom of Profile.
2. Player: reads what will be removed and confirms.
End, on screen: the sign-in screen; the account no longer signs in (the same email and password are refused with the app's invalid-credentials message).
End, in the data: the AspNetUsers row and its UserNotifications, Bookings, RefreshTokens, PasswordResetTokens and DeviceTokens rows are gone; the slot its booking held is free.
Keys: ProfileKeys.deleteAccountTile, DialogKeys.confirmButton, LoginKeys.emailField, LoginKeys.passwordField, LoginKeys.signInButton
Money: none
Status: new
Note: this walk deletes the account it signs in with, so it needs its own throwaway player account (seeded per run), not the shared staging player.
