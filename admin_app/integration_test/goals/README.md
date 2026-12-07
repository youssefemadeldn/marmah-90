# Goal walks

One file per goal from `tests/goals/admin-app-goals.md` (frozen, owner-approved),
walked on an Android emulator against staging through `flutter drive`. `lib.dart`
holds the shared helpers: the staging guard, the test accounts CI passes in as
dart defines, `requireAccount`, `pumpUntil`, and `Walk`, which numbers the steps,
takes one screenshot per step and names the step in a failure message.

A walk:

- reaches every element through the keys in `lib/core/keys.dart`, never through
  visible text;
- asserts the goal's end state as the goals file writes it, and nothing beyond
  it (no database);
- runs on the staging build only: `assertStagingBuild()` fails the walk before
  its first step if the build points anywhere else.

The admin app has no analytics consent gate, so there is no first-launch dialog
to keep out of a goal here; `launchApp()` just starts the app.

## Run one

From CI, the workflow does it. By hand, with an emulator booted:

```
scripts/emulator-walk.sh admin_app \
  integration_test/goals/g_admin_01_test.dart admin-G-ADMIN-01 \
  com.marmah90.admin.staging
```

Evidence lands in `admin_app/build/emulator-evidence/<run-name>/`:
`screenshots/` (one per step), `run.mp4`, `logcat.txt`, `walk.log`.

## What a walk leaves on staging

| Walk | Signs in as | Creates |
| --- | --- | --- |
| `g_admin_01_test.dart` (G-ADMIN-01) | the staging admin account | one refresh token for that account |
| `g_admin_28_test.dart` (G-ADMIN-28) | nobody: the password is wrong on purpose | nothing |

A walk that reaches booking leaves one booking (cancelled, never deleted). Add a
row here when you add a walk.

## A goal that signs in

`g_admin_01_test.dart` signs the staging admin account in for real: the email and
password CI hands in, "Sign in", then the schedule board. A refusal from staging
is a finding about staging, not a reason to weaken the step, so the walk fails
and says what it waited for. The goals file records that the admin splash has no
key, so the board's key is what proves the app got past the splash.

`g_admin_28_test.dart` walks the refusal the other way round: the same email with
a password that is wrong on purpose, ending on the sign-in screen with the app's
error snack bar and nothing signed in. It cannot cover a server error, because no
walk makes the staging API fail on purpose.

Both read the account through `requireAccount()` in `lib.dart`, which fails the
walk before its first step when the dart define is empty. Nothing is skipped.

## Accounts

Test accounts come from repository secrets as dart defines: `ADMIN_EMAIL`,
`ADMIN_PASSWORD`. They are never written in a file in this repo.
