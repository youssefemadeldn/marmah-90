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

A walk that signs in leaves one sign-in behind, and a walk that reaches booking
leaves one booking (cancelled, never deleted). Add a row here when you add one.

## Accounts

Test accounts come from repository secrets as dart defines: `PLAYER_EMAIL`,
`PLAYER_PASSWORD`, `ADMIN_EMAIL`, `ADMIN_PASSWORD`. They are never written in a
file in this repo.
