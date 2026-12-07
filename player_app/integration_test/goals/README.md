# Goal walks

One file per goal from `tests/goals/` (frozen, owner-approved), walked on an
Android emulator against staging through `flutter drive`. `lib.dart` holds the
shared helpers: the staging guard, the test accounts CI passes in as dart
defines, `pumpUntil`, and `Walk`, which numbers the steps, takes one screenshot
per step and names the step in a failure message.

A walk:

- reaches every element through the keys in `lib/core/keys.dart`, never through
  visible text;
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
| `g_player_03_test.dart` (G-PLAYER-03) | the staging player account | one refresh token for that account |
| `g_player_32_test.dart` (G-PLAYER-32) | nobody: the password is wrong on purpose | nothing |
| `g_player_21_test.dart` (G-PLAYER-21) | the staging player account | `NotifyOffers=false` for that account |
| `g_player_20_test.dart` (G-PLAYER-20) | the staging player account | one `DeviceTokens` row for that account |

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

## The first-launch consent dialog

A fresh install shows the analytics consent dialog about three seconds after the
first frame. Exactly one goal owns it: G-PLAYER-31. Every other goal launches
through `launchApp()` in `lib.dart`, which writes the stored consent choice
(`analytics_consent`) before the app starts, so the dialog never appears inside
a goal that is not about it. A new goal therefore gets that handling for free;
only a goal about the dialog calls `launchApp(acceptAnalyticsConsent: false)`.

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

## The push goals and the system permission

`g_player_20_test.dart` needs the notification permission, and the Android
permission dialog is a native window that a widget walk cannot answer. The
harness grants it with adb before the walk (`GRANT_NOTIFICATIONS=1`), and the
goal's evidence says the grant was made by the harness, not by a person. Driving
the native dialog blind would be a guess dressed as evidence.

What the walk then proves is what the app owns: with the permission held, the
diagnostics card offers "Send test" (the app shows that button only when the
permission is granted), the app asks the backend to send, and the backend answers
that it sent to a registered device. The notification arriving on the device is
checked outside the widget tree, against the device's own notification list
(`CHECK_NOTIFICATION_TEXT`), because a system notification is not in the tree.

## Accounts

Test accounts come from repository secrets as dart defines: `PLAYER_EMAIL`,
`PLAYER_PASSWORD`, `ADMIN_EMAIL`, `ADMIN_PASSWORD`. They are never written in a
file in this repo.
