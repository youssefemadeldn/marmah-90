# Phase E1, retro-fitted to the workflow

Written 16 December 2026, after he ruled that the development workflow applies completely with no
exception for any phase. E1 was built before the goals file existed, so this document says what it had,
what it did not have, and what was added afterwards. It is not a claim that E1 followed the workflow at
the time.

## What E1 had

- **A plan before code.** `PHASE-E1-IMPLEMENTATION-PLAN.md` was written and sent at 1:09 PM on 16
  December, and the go came at 1:10 PM. The plan gate was met, by accident of ordering rather than by
  the workflow: the plan was written because the build was blocked without one (the settings it named
  did not exist in the code), not because the workflow required it. It is committed here so the record
  has it in the repo rather than only in a delivered file.
- **Tests with the code.** `ClubLogoStoreSelectionTests`, seven tests, committed with the store in
  `6c66379`. CI run 49783123392 failed on one of them (the test expected the container to throw at
  build time rather than at resolve time), fixed in `8c8b1d3`, green in 49783424942 and 49784501718.
- **Verification against the real system.** The byte-for-byte check on staging: upload through the
  portal, read `Clubs.LogoUrl`, two anonymous fetches compared to the file by sha256, the object listed
  in the bucket, the old `/media/clubs` route 404, and the rollback rehearsal back to disk and forward
  to the bucket again.
- **Docs.** `PHASE-E-VERIFICATION.md` and the `PROJECT-STATE.md` row, at `82a6b37`.

## What E1 did not have

- **No goals entry.** `PHASE-E-GOALS.md` did not exist when E1 ran, so E1 was never judged against an
  approved goal. The goals file he accepted on 16 December covers the media work from E3 onward; the
  portal's super-admin logo path is S2 in the design and has no goal of its own in that file.
- **No user-goal-tests walk.** What E1 got was a byte-for-byte check and screenshots, which is strong
  evidence for the storage half and is not the skill's five layers across roles.
- **No record of screen health.** The portal screens were photographed but the console and the failed
  network calls were not captured at the time.

## The retro-fit walk

`docs/user-goal-tests/001-2026-12-16-phase-e1-logo/` holds it: the goals as they apply to E1, the five
layers per goal with the evidence that exists and the layers that were not checked, marked as such
rather than passed. The rule the skill sets is followed in the reporting: no tick without a screenshot,
the database rows and the numbers, so the two layers that were never captured are reported as not
checked.

## Why this happened, plainly

The workflow arrived as a standing rule in the agents-workspace repo, and I read it on 16 December after
he asked whether it was being followed. E1 was built before that read, on his instruction to build. The
gap is mine: the document existed and I had not read it before starting the build.

## What changes from E3

The plan comes first and is committed before any screen code; the goals file is the accepted one and is
the standard; every phase boundary runs the walk across roles with the five layers, and a layer that
cannot be checked is reported as not checked rather than skipped.
