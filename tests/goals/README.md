# Frozen goals and money rules

These three files are the approved answer key for the Marmah 90 user-goal tests:

- `player-app-goals.md` - the player app's goals (`player_app`)
- `admin-app-goals.md` - the admin app's goals (`admin_app`)
- `money-rules.md` - every price, count and date rule the numbers in a walk are checked against

**Owner-approved and frozen on 2026-12-07.** Emad approved them as they stood at 13:52 EET that day. From here they are read-only: a walk, a build brief and a report compare against them, and nothing in a run edits them.

The files keep the text they were written with, including their header lines that say owner approval was still pending. Those lines predate the freeze and were left untouched; the approval is recorded on this page.

## Changing a frozen file means going back to the owner

A missing goal, a wrong rule or a stale value is fixed by asking Emad for the change, not by editing the file. Record the new approval here with its date. Do not edit a frozen file to make a test pass: a test that fails against a frozen rule is a finding about the app, not about the rule.

## How these relate to the `user-goal-tests-mobile` skill

The skill (`instinct/common/skills/user-goal-tests-mobile` in `youssefemadeldn/agents-workspace`) finds every goal and every money rule itself, has the owner approve them once, then walks the goals on a staging build and judges five layers per goal. Its files live in the project under `tests/goals/`, one goals file per app with `money-rules.md` next to it, which is the layout here.

- The goals files are the one list that every walk and every build brief uses (`references/goals-file.md`). Goal ids never change, so frozen tests and reports stay linked to them.
- `money-rules.md` is the answer key (`references/money-rules.md`): an expected number is worked out from it before the screen is read, never read back from the screen.
- The goals that pass a walk are frozen into integration tests under `integration_test/goals/` (`references/freeze-brief.md`). A later run walks only new or changed goals and reruns the frozen tests.
- The skill writes no test code itself and never edits these files.
