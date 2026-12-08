# Goal walks

One file per goal from `tests/goals/` (frozen, owner-approved), walked on an
Android emulator against staging through `flutter drive`. `lib.dart` holds the
shared helpers: the staging guard, the test accounts CI passes in as dart
defines, `pumpUntil`, and `Walk`, which numbers the steps, takes one screenshot
per step and names the step in a failure message.

A walk:

- reaches every element through the keys in `lib/core/keys.dart`, never through
  visible text, and leaves a screen through `goBack()` (the app bar's back
  control, then the platform back gesture) - `tester.pageBack()` looks for an
  English "Back" tooltip, and this app runs in Arabic, so it throws;
- asserts the goal's end state as the goals file writes it, and nothing beyond
  it (no database);
- runs on the staging build only: `assertStagingBuild()` fails the walk before
  its first step if the build points anywhere else.

## Run one

From CI, the workflow does it. By hand, with an emulator booted:

```
scripts/emulator-walk.sh player_app \
  integration_test/goals/g_player_01_test.dart player-G-PLAYER-01 \
  com.marmah90.player.staging
```

Evidence lands in `player_app/build/emulator-evidence/<run-name>/`:
`screenshots/` (one per step), `run.mp4`, `logcat.txt`, `walk.log`.

## What a walk leaves on staging

| Walk | Signs in as | Creates |
| --- | --- | --- |
| `g_player_01_test.dart` (G-PLAYER-01) | nobody | nothing |
| `g_player_31_test.dart` (G-PLAYER-31) | nobody | nothing (stores the consent choice on the device) |
| `g_player_03_test.dart` (G-PLAYER-03) | the shared staging player account | one refresh token for that account |
| `g_player_32_test.dart` (G-PLAYER-32) | nobody: the shared account's email with a password that is wrong on purpose | nothing |
| `g_player_14_test.dart` (G-PLAYER-14) | the account the seed registers for this run | one refresh token; the past bookings it reads are seeded before the walks by `scripts/seed-goal-state.sh` |
| `g_player_21_test.dart` (G-PLAYER-21) | an account it registers for itself | `NotifyOffers=false` for that account |
| `g_player_20_test.dart` (G-PLAYER-20) | the shared staging player account | one `DeviceTokens` row for that account |
| `g_player_06_test.dart` (G-PLAYER-06) | an account it registers for itself | one refresh token for that account |
| `g_player_18_test.dart` (G-PLAYER-18) | an account it registers for itself | one refresh token; leaves the analytics choice as it found it (on) |
| `g_player_19_test.dart` (G-PLAYER-19) | an account it registers for itself | one refresh token for that account |
| `g_player_24_test.dart` (G-PLAYER-24) | an account it registers for itself | one refresh token, then signs out: it ends signed out |
| `g_player_07_test.dart` (G-PLAYER-07) | an account it registers for itself | one refresh token and one booking, cancelled again by the walk's cleanup |
| `g_player_08_test.dart` (G-PLAYER-08) | an account it registers for itself | one refresh token; the hold it takes is released, so no booking is left |
| `g_player_15_test.dart` (G-PLAYER-15) | an account it registers for itself | one refresh token and one booking, cancelled again by the walk's cleanup |
| `g_player_12_test.dart` (G-PLAYER-12) | an account it registers for itself | one refresh token and one booking, cancelled by the goal itself |

Every walk that books, holds or changes an account's settings registers its own
account first (`registerWalkAccount()` in `lib.dart`): the app's Create account
screen, filled in with a stamped email, and the walk signs in as it. Two runs of
the same walk therefore never share a booking limit, a leftover hold or a settings
change, and a walk that fails leaves its mess on an account nothing else reads.
Three accounts are shared: the staging player account (the sign-in goal, the push
goal, and the refusal walk that only types its email), and the account the seed
registers for its own run.

The accounts the walks register stay behind on staging until account deletion
ships (PR #35), which is the only thing that removes an account. They are stamped
`walk-<goal>-<run>@example.test`, so they are easy to pick out.
| `g_player_33_test.dart` (G-PLAYER-33) | a throwaway player account this walk registers through the app, then deletes | the account itself, deleted again by the walk; nothing left behind |

Every walk that books, holds or changes an account's settings registers its own
account first (`registerWalkAccount()` in `lib.dart`): the app's Create account
screen, filled in with a stamped email, and the walk signs in as it. Two runs of
the same walk therefore never share a booking limit, a leftover hold or a settings
change, and a walk that fails leaves its mess on an account nothing else reads.
Three accounts are shared: the staging player account (the sign-in goal, the push
goal, and the refusal walk that only types its email), and the account the seed
registers for its own run.

The accounts the walks register stay behind on staging, stamped
`walk-<goal>-<run>@example.test` so they are easy to pick out. G-PLAYER-33 is the
one walk that ends by deleting its own account, because that is its goal; the rest
will delete theirs the same way once the harness calls the same endpoint after the
walk.

A walk that signs in leaves one sign-in behind, and a walk that reaches booking
leaves one booking (cancelled, never deleted). Add a row here when you add one.

## Short-lived screens

`Walk.step` settles a screenshot by pumping frames with time on them, which is
what a screen that stays put needs. A screen that is already animating away - the
brand splash in G-PLAYER-01 - is gone by then, because those pumps move the app's
own clock forward. A step like that passes `settle: false`, which pumps with no
duration and waits in real time only, so the picture is the screen the step
asserted. Use it only for a screen with a life shorter than the settle.

Reading a screenshot back from the emulator costs more than a second, which is
longer than the native launch window lives, so a step can also pass
`shoot: false`: it keeps its assertion and its name in the failure message, and
the screen itself is in `run.mp4`. G-PLAYER-01's launch step does that, so the
intro's own picture is taken early enough to catch the intro.

## The two first-launch asks

A fresh install asks two things. The analytics consent dialog appears about
three seconds after the first frame; the push explainer appears on the home
board once the player is signed in. Exactly one goal owns the consent dialog:
G-PLAYER-31. No goal owns the push explainer yet.

Every other goal launches through `launchApp()` in `lib.dart`, which answers
both before the app starts: the consent choice is stored as `analytics_consent`
= 'yes', and the push explainer is stored as already answered
(`push_prompted` = '1', which is what tapping "Later" writes). Storing
"already asked" is not a grant: the notification permission is left exactly as
the device has it, so nothing about push delivery is faked, and the held
G-PLAYER-20 walk still gets its permission from the harness's adb grant. A new goal gets that
handling for free; a goal about one of these dialogs passes
`launchApp(acceptAnalyticsConsent: false)` or `answerPushPrompt: false` and
drives it itself.

## A walk that stops

`scripts/emulator-walk.sh` bounds one walk with `DRIVE_TIMEOUT_SECONDS`
(default 480). A walk that fails inside the app can leave the driver waiting for
a reply that never comes: run 47845207249 sat in G-PLAYER-21 for 47 minutes
until the job's own 60-minute timeout killed it, and no logcat, recording or
screenshot survived. With the bound, that walk ends in eight minutes, the
evidence is collected, and the run says the driver never returned. A wedged
driver is a failed walk, not a wait.

## A goal that signs in

`g_player_03_test.dart` signs the staging player account in for real: it types
the email and password CI hands in, taps "Sign in", and waits for the signed-in
shell and the home board. A refusal from staging is a finding about staging, not
a reason to weaken the step, so the walk fails and says what it waited for.

`g_player_32_test.dart` walks the refusal the other way round: the same email
with a password that is wrong on purpose, and the end state is the sign-in
screen still up with the app's error snack bar and nothing signed in. It cannot
cover a server error, because no walk makes the staging API fail on purpose.

Both read the account through `requireAccount()` in `lib.dart`, which fails the
walk before its first step when the dart define is empty. Nothing is skipped.

## The push goal and the system permission

G-PLAYER-20 (test notification) needs an image that can deliver a push: the
API 34 `google_apis` image cannot (Play services answers
`SERVICE_VERSION_UPDATE_REQUIRED` for the cloud messaging service). It therefore
runs in its own job, on api-level 35 `google_apis_playstore`, where the
notification does land on the device and the walk proves it. That image is heavy
enough that a shared job lost its emulator three walks in, so the walks that were
green on the older image keep it.

A walk that never attached is reported as a device failure, not a failed walk:
`emulator-walk.sh` waits for the device before it starts, and says so plainly when
the emulator goes offline or stops answering mid-walk. The harness keeps
the two options it needs (`GRANT_NOTIFICATIONS`, `CHECK_NOTIFICATION_TEXT`) so
the held branch is the only thing that has to change.

The permission dialog is a native window a widget walk cannot answer, so the
harness grants it with adb before the walk and the goal's evidence says the
grant was made by the harness, not by a person. The notification arriving on the
device is checked outside the widget tree, against the device's own notification
list, because a system notification is not in the tree.

That list is read while the walk is still running, every two seconds, and the
first reading that carries the text is kept. A notification posted by the app is
cancelled the moment the app is force-stopped, and `flutter drive` force-stops it
as soon as the walk ends, so a dump taken afterwards is empty for a notification
that did arrive (run 47870628736: the app posted one and the post-run dump had
nothing). That check is never
loosened: a goal that passes without a notification arriving is worse than a
goal that is honestly blocked.

## Accounts

The shared accounts come from repository secrets as dart defines:
`PLAYER_EMAIL`, `PLAYER_PASSWORD`, `ADMIN_EMAIL`, `ADMIN_PASSWORD`. They are never
written in a file in this repo.

The seeded goal's account is not a secret: `scripts/seed-goal-state.sh` registers
it during the run and hands it to the walk as `SEEDED_PLAYER_EMAIL` and
`SEEDED_PLAYER_PASSWORD` through `$GITHUB_ENV`, and the build passes both on. A
local run without the seed leaves those defines empty, and the walk fails before
its first step saying so.

## A goal whose start state has to be seeded

`g_player_14_test.dart` reads a cancelled and an expired booking in the past, and
neither can be made from inside the app: a booking can only be made on a slot that
is still ahead. `scripts/seed-goal-state.sh` runs as a step before the walks in the
player job and makes that state over the API - it books while the slots are in the
future, then moves those slots into the past through the admin API, which is the
same edit an admin can make on the board. Nothing is deleted and no slot is
invented. The expired half needs a hold that has run out, so the script sets the
hold to one minute for the moment it takes to make that hold and puts the setting
back exactly as it found it.

The script also registers the account it seeds for, stamped with the run, so the
walk signs in as an account this run made and no other run has touched. It signs
in the staging admin only for the slot and booking edits that need an admin.

The walk itself changes nothing: it signs in, opens My bookings, switches to Past
and reads the statuses with the app's own labels.

## A goal that deletes what it used

`g_player_33_test.dart` walks account deletion. The account is the walk's own: it
registers a fresh one through the app's registration screen with an email and a
phone carrying the run's stamp, deletes it from Profile, and then proves the same
credentials are refused. Nothing of it is left on staging and no throwaway
credential has to be passed in.

The goal's note asks for an account of its own per run rather than the shared
staging player; registering it in the app is how this walk gets one, without a
seed step and without a secret. What the walk cannot see is the rows in the
database: that half of the goal is covered by `AccountDeletionTests` in the API.
