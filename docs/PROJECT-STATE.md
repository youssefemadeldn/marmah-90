# Marmah 90: project state

What this file is: the record of where Marmah 90 stands, what was decided, and what is still open, so that nobody has to re-audit the project to find out. It was compiled on 14 December 2026 from the project's own documents and from the instructions given between 13 December 2026, 8:36 AM and 14 December 2026, 8:36 AM. Where a fact could be checked against the repository or the App Store record, the evidence is named next to it. It sits beside `docs/MASTER-DESIGN.md`, which holds the design, and `docs/phases/`, which holds the phase plans. This file holds the part those do not: what was decided, what was ruled out, and what is waiting.

---

## 1. What Marmah 90 is

Marmah 90 is a booking platform for football pitches. It is built as a multi-tenant platform: Marmah 90 is the parent, and every club that joins is a tenant with its own pitch, schedule, prices, staff and players. The first club is **Kafr El Regalt Club** in Cairo, and it is the only club today. It has one pitch. Everything currently in the database belongs to that club.

The software is three pieces:

- a **player app**: the club's live slot board, hold and confirm a booking, cancel it inside the club's cancel window, profile, announcements;
- a **club admin app**: the schedule, bookings, walk-in bookings, the player list, slot editing, venue settings, announcements;
- a **super-admin portal**, planned but not built: onboarding clubs, approving requests, cross-club metrics.

Underneath is one API on PostgreSQL. The player and admin apps are mobile apps for iOS and Android.

The commercial facts that shape the design:

- Free app, no in-app purchases. Players pay cash at the pitch. Online payment is out of scope for this design.
- Prices in EGP, times in Africa/Cairo, Arabic first with English available.
- Sold in Egypt only, because the venue it serves is in Cairo.

Stage: pre-launch. There are no real users, and every row in staging and production is test data for testing. No phase carries an obligation to preserve existing data, which is why the migration strategy is add, seed, point, enforce rather than a long phased backfill.

The repository is public by decision, and stays public until he says otherwise.

---

## 2. The phases, and where each one stands

The order is fixed: A, then B, then C, then D. Build work for a phase happens on staging while the previous phase is still in front of Apple, so nothing waits idle on a review.

| Phase | What it delivers | Where it stands on 14 December, 8:36 AM |
| --- | --- | --- |
| A | Player app submitted to the public App Store, accepted, held at manual release and not published | Open. Rejected once under 2.1, corrected, resubmitted 14 December 8:22 AM, now Waiting for Review |
| B | Backend tenancy foundation: clubs, pitches, club on every operational row, per-club settings, public API unchanged | Built, tested and running on staging. Not on main. Production not migrated. Cannot close without his go |
| C | Multi-tenant API, role rename, club claim and isolation, super-admin API, Register Your Club, player app 2.2, admin app 1.1 | Backend and admin app built on their branches, tests and CI green. Player app 2.2 and the staging verification are left. The five design questions were settled and the design corrected before code started |
| D | Angular super-admin portal, logo upload, approval queue, cross-club metrics | Built and running on staging, with its plan and its screen spec. Nine work items, portal CI green, the portal live on its own host. Not on main, and production untouched |
| E | Media in a bucket: club logos on Cloudflare R2, then uploads from both apps | On staging through E4: the bucket store, the upload path, the club logo screen in the admin app, the player and staff photo screens, and the photo on the board card. The two media goals are walks now. Covers, galleries, takedown and reporting are still to build. Production has no bucket settings and is untouched |

### Phase A: player app submitted and held at manual release

**Delivers:** the player app submitted to the public App Store and accepted, then held at manual release and not published. The purpose is to retire the 2.1 rejection risk and prove the submission pipeline, not to launch. Acceptance, not publication, is what matters here.

**Where it stands.** Open, and the end is now in Apple's hands.

- The player app (Marmah 90, iOS version 1.0.0) was rejected on 10 December under Guideline 2.1, App Completeness. The reply was rewritten to describe the app that is actually shipping: one club's pitch, no club list, no venue search, no discovery. Three replies were posted, a recording was attached to the first, and the App Review notes were filled in.
- Availability was changed to Egypt only. The page reads "Availability (1 Country or Region)": Egypt is the only country with "Available on App Release", the other 174 read "Not Available".
- Build 13 is on the 1.0.0 version record. The version was resubmitted at 8:22 AM on 14 December. The submission page now reads "Waiting for Review", Date Submitted "Dec 14, 2026 at 8:22 AM", Submission ID 563be18f-a4b3-43d8-9eec-a267a22d8094.
- Release is set to manual. When Apple approves, the app will not publish itself.

**What closes it:** Apple accepts the build and the app sits approved and unpublished at manual release.

The **admin app** is a separate record and a separate story. Its 1.0.0 version is still rejected with the submission in unresolved issues, and no reply has been written for it. Its build 1 cleared beta review on 14 December at 7:47 AM and is now in external testing, with the two external testers invited.

### Phase B: backend tenancy foundation

**Delivers:** the `Clubs` table with the Kafr El Regalt row, a `Pitches` table with one default pitch per club, club on every operational table with the foreign keys and index changes, per-club settings, and every existing query made club-aware inside the backend. The public API does not change: the existing player endpoints answer exactly as before and the admin app keeps working with its current login and role.

**Where it stands.** Complete in code and verified on staging. Not merged, and production is untouched.

- Branch `phase-b/tenancy-foundation` at 77fab27, fourteen commits, one per work item in the plan's order.
- Continuous integration green on that head: 116 tests, 0 failed, 0 skipped, including a migration smoke test that applies the real migrations to a throwaway PostgreSQL. The test host previously created the schema without ever running the migrations, so this test is what makes the migration set real.
- Staging runs that commit. The three migrations applied on 13 December at 18:16 with no errors, and every operational row is attached to the club: 1 club, 1 pitch, 1 settings row, 351 slots, 253 bookings, 8 announcements, 252 venue records, 2 admins with the club, 247 players without one by design. No nulls and no mismatches.
- The public API is unchanged in practice, not only on paper: six endpoints were captured before the deploy and compared after it, byte for byte apart from the response timestamp. Four were identical. Two differed only by a pair of slots on today's date, which the staging walk script itself parks in the past on every run.
- The admin and player walk suites passed against the migrated API, the background jobs ran against the new schema, and a restart re-applied nothing and left the counts identical.
- main is at 5c5b07d and has no club tables at all. Staging is fourteen commits ahead of main and one behind it (the iOS signing fix).

**What closes it:** the branch on main, and production running the migrated backend with a snapshot taken immediately before the deploy. Both wait on his word.

### Phase C: multi-tenant API, role rename, both clients, admin app submission

**Delivers:** `PLAYER`, `CLUB_ADMIN` and `SUPER_ADMIN` as the role values in the database, the token, the policies and both apps, with a migration that renames the values first and adds the role and club constraint after it. Club in the token, the isolation layer on by default, tests proving one club's admin cannot read another club's rows, the super-admin API, the Register Your Club intake, player app 2.2 with the marketplace, live slot updates scoped to the club, and admin app 1.1 submitted to the App Store.

**Where it stands.** The backend and the admin app are built on their branches. The player app and the staging verification are what is left.

- The plan is `docs/phases/PHASE-C-IMPLEMENTATION-PLAN.md` on branch `phase-c/plan`, commits e226b69 and 4c42b71. It was cut from the phase B branch, not from main, so it does not assume phase B is merged. The five design contradictions it listed were settled before any code was written, and the design document was corrected in place at the same time.
- Code is on branch `phase-c/multi-tenant-api`, cut from the plan branch, one commit per work item. The role values are renamed and the role-and-club constraint is in place, the club is in the token and in the policies, the middleware reads it, the club settings and super-admin APIs exist, Register Your Club is in, the player marketplace answers on the API, and the venue name has left the settings row. The admin app is at 1.1 with the club as its identity and the Register Your Club screen. The player app 2.2 is not written yet.
- The backend test suite is 151 tests, all passing, and continuous integration is green on the branch including the migration smoke test. That test had been red for ten runs before it was found and fixed: it inserted a user without the columns the entity declares required, so the database refused the row before the constraint under test could speak. The honest history is that CI was red from the fourth work item to the thirteenth and nobody looked, which is why the phase report names a CI run id rather than saying "green".
- Three migrations, all applied on a throwaway database by the smoke test: the role rename with the constraint, the audit log, and the drop of the venue name columns.

**One player-visible label changes in this phase, and it is intended.** The venue name used to live on the settings row and now comes from the club row. The player endpoint keeps its exact shape; only the value moves. Captured on staging with the same account before and after the deploy: the player endpoint answered "Marmah 90" and "مرمى 90" before, and answers "Kafr El Regalt Club" and "كفر الرجالات" now. This is the only player-visible value change in the phase, and no data was edited to produce it.

**One client gap is accepted rather than hidden.** The player app carries no club id today, so its live slot subscription cannot be scoped to a club until player 2.2 arrives with the marketplace. Until then an installed player build subscribes to the old topic names, gets no live pokes, and relies on its thirty-second refresh. Production is frozen and staging is a test phone, so nothing user-facing is affected, but it is a real gap in the phase until 2.2 lands.

**What the staging verification found.** The backend is deployed to staging and the ten verification steps are done except the emulator walks. Four of the six legacy endpoints answer byte-identically; the two that differ do so only by the venue label above and by the name fields that left the admin settings. One real bug surfaced: the Register Your Club intake never wrote the audit entry the plan promises, so the audit table was empty after a real submission. It is fixed, redeployed and checked. The isolation probe and the super-admin flow both ran against real second and third clubs, and staging was left clean afterwards: probe accounts deleted, probe clubs switched off, one club in the marketplace.

**One ordering rule inside the phase that cannot move:** the role rename breaks every admin app already installed on a phone, because the old admin app gates its login on the role being `Admin`. Admin 1.1 has to reach the staff phones before, or in the same hour as, the backend deploy.

### Phase D: Angular portal and onboarding at scale

**Delivers:** the super-admin portal on the super-admin API, club logo upload with object storage, the approval queue with applicant details, cross-club metrics, the club edit screen.

**Where it stands.** Built and running on staging: nine work items, portal CI green, the portal live on its own host, the approval queue and the metrics working. `PHASE-D-VERIFICATION.md` records the ten steps.

---

### Phase E: media in a bucket

**Delivers:** club logos in object storage instead of on the server's disk, then the capability he asked for on 16 December: club admins uploading their own logo from the admin app, and players uploading a profile photo. The first slice is only the storage half.

**Where it stands.** The bucket store is built and live on staging. The logo is stored in Cloudflare R2, and the round trip was checked byte for byte: the file uploaded through the portal, the public URL, and the object in the bucket are the same 10,362 bytes. Switching the store back to disk was rehearsed and also works, so the rollback is one variable. `PHASE-E-VERIFICATION.md` records it, including the first upload that failed because of how the AWS SDK signs a request and R2 does not accept that form.

E2 landed the same day: one `MediaAssets` table that records which club or account owns each picture, which slot it fills, what the bytes actually are and who uploaded it; and a presigned upload path where the phone sends the file straight to the bucket and the API checks the bytes that landed before publishing them. Verified against the real bucket with a club admin account, including the refusals: a file that is not a picture, a picture over the cap, and a key belonging to another club are all refused, and the club's real logo went back through the new path so nothing was left half done.

E3, the first upload screen, is on staging: a club admin sets their club's logo from the admin app (pick from the camera or the photos, square crop, a real progress bar, retry), with the picture downscaled to 512 px WebP on the phone before it leaves and the header updating the moment it is committed. It compiles, passes the keys guard and builds in CI, and the emulator walks run on every staging push.

What is not built: the cover and gallery screen, the takedown and report surfaces, image resizing, and the approval step for club images. The proposal covering all of that, with costs and the decisions only he can make, is with him. Production has no bucket settings.

E4 is on staging as well: a player sets their own photo from Profile, a staff account from the account screen, and the board card draws the photo of the player who booked the slot. The player app has no crop screen, because the crop plugin's Android module is compiled against an SDK the player app's dependency graph does not allow; the picker resizes to 512 px and the circle crops by drawing, which is recorded as a deviation in the phase plan. Phase E11 changed that part: the pick now comes in at full size and the app center-crops to a 512 px square before the encode, so a stored player photo is square in the bucket and not only in the circle. One field was added to the public slot payload for it, `bookedByAvatarUrl`, on his instruction of 16 December, with the shape guard's fixture regenerated and the diff inspected field by field rather than the guard loosened.

The two media goals are walks: the club logo on the admin app and the player photo on the player app, in `docs/user-goal-tests/002-2026-12-16-phase-e4-photos/`. Each is written in two layers and the document keeps them apart, because the system photo picker is outside the app and no integration test can tap it. The screen layer runs on any build. The upload layer runs on a build compiled with the walk seam, which every walk build now carries, and it walks downscale, presign, upload, commit and the picture landing on screen. Neither layer proves the picker: that is a person picking a real photo on a device. That check was made by him on a real device on 21 December 2026 - the pick and the crop both passed - and walk 002 records it. It stays his manual check and the seam stays the automated one; neither replaces the other, and the document keeps them apart.

E5, the cover and the gallery, is on staging: a club admin sets a cover and up to twelve gallery pictures from the account screen, in order, and the cover is what a player sees on the club card. Both halves are walked in `docs/user-goal-tests/003-2026-12-16-phase-e5-cover-gallery/`. The gallery walk had to be fixed before it meant anything: it passed once while changing nothing, because the walk uploads the same pictures each run and the server keys a picture by its bytes, so the adds were the same objects reused. It now starts from an emptied gallery, uploads different bytes every run, and asserts that the count rises by exactly three and that three different pictures are drawn. The screenshot is checked, not only named.

The staff half of the photos work was half built until the morning of 17 December: the account screen drew a staff account's own photo, but the users list drew no picture at all, so the goal that asks both screens to draw the photo with initials where there is none could not pass. The list now draws the photo or the initials, and run `50041987291` walked both states on both screens: initials on the account circle before the upload, the photo with the initials gone after it, every member card drawing exactly one of the two, and the list searched down to the one member who has a photo. G-MEDIA-04 is recorded in walk 002.

E6, the takedown, is in progress. Built and tested: the platform can list a club's pictures and take one down; the removal clears what the apps draw and starts a thirty-day clock; a job deletes the object and the row once the window has passed, and it is tested both ways (31 days gone, yesterday kept); and the portal's club screen has the pictures section - the cover, the gallery and the logo with what is drawn and a remove control, behind a confirm that names the picture and says what happens to it. One rule came out of building it and is written into the plan and onto the status enum: whether a picture is in use is answered by the club's own pointer, never by a status column, because a replaced picture keeps its row and stays active as the record of what it replaced. G-MEDIA-09 is walked: two walks per app, present then absent, with the takedown driven in the portal through a browser rather than replaced by an API call, and the pair restores its own cover so it is repeatable. The record, with run ids, log lines, the database checks and the screenshots that were looked at, is `docs/user-goal-tests/004-2026-12-17-phase-e6-takedown/`. The portal's pictures section is deployed on staging and reads a picture's state from the club's pointer, so a replaced picture shows as replaced and the drawn one as drawn - which is what the schema decided the rows mean.

The development workflow in the agents-workspace repo now applies to every phase, completely, on his ruling of 16 December. E1 was built before it was read, so it was retro-fitted afterwards: `PHASE-E1-IMPLEMENTATION-PLAN.md` is the plan as it was delivered, `PHASE-E1-RETROFIT.md` says what E1 had and what it did not, and `docs/user-goal-tests/001-2026-12-16-phase-e1-logo/` is the walk, with the two layers that were never captured reported as not checked rather than passed. The goals file he accepted on 16 December is the standard from E3 onward. His instruction also replaces the workflow's production pull request step: there is no production PR, work merges to staging and production waits for his word.

E7, the refusals, is walked: G-MEDIA-05 to 08 hold on staging, driven with real tokens by `scripts/walk-refusals.sh` and recorded in `docs/user-goal-tests/005-2026-12-17-phase-e7-refusals/`. Another club's prefix and another person's prefix are both refused with `MEDIA_KEY_NOT_OWNED`, an HTML payload is refused at commit with the object removed from the bucket, the three caps refuse with `MEDIA_TOO_LARGE`, and the twenty-first upload in an hour is refused with `MEDIA_RATE_LIMITED`. The route table is pinned by a test so "no media route names a user" is checked rather than remembered, and both apps now answer the five media codes in the app's own language instead of showing the server's English sentence.

One deliberate stopgap: the public route for images is the bucket's own Cloudflare URL, which is rate limited and not meant for real traffic, because he decided against buying a domain for now. Moving to a custom domain later is one setting.

---

## 3. Decisions he made

Dates are 2026. Times are Cairo.

| When | Decision | What it settles |
| --- | --- | --- |
| 13 Dec, 1:56 PM | A discussion is not over until he says it is over | Nobody closes a question on his behalf |
| 13 Dec, 1:56 PM | Decisions and design documents go in the project repo, in a `decisions` folder | Where the record lives (moved later the same day, see section 6) |
| 13 Dec, 2:14 PM | Ownership transfer between clubs is out of scope. Do not include it or consider it | Removes a whole branch of design work |
| 13 Dec, 2:14 PM | The repository stays public until he explicitly says to make it private | Source and design documents are public |
| 13 Dec, 2:14 PM | Design documents, decision records and implementation plans live in the Marmah 90 repo, not in the workspace repo | One repo is the record for this project |
| 13 Dec, 2:14 PM | The phases A to D are agreed as laid out | The roadmap is fixed |
| 13 Dec, 2:14 PM | Planning is two tiered: one master design for all phases, then a fresh audit and a dedicated implementation plan for each phase before any code in it | How every phase starts |
| 13 Dec, 2:26 PM | Cash at the pitch only. Online payment is out of scope | No payment integration in this design |
| 13 Dec, 2:26 PM | Maintenance windows are allowed, but only after Apple accepts the app, and work continues on staging in the meantime to save time | Nothing waits on Apple |
| 13 Dec, 2:26 PM | No second club is lined up yet, and he will say if one appears | Scope stays at one club for now |
| 13 Dec, 2:30 PM | Super admin is accepted as a role, and the existing Admin becomes club admin, in the backend and in both apps | The role model |
| 13 Dec, 2:33 PM | The player app's 2.1 reply is rewritten to describe the single-venue app that is shipping now | Honesty about the build in front of the reviewer |
| 13 Dec, 3:58 PM | Pre-launch: every row in staging and production is fake test data, so no phase has to preserve data | The migration strategy, and the freedom to change schema |
| 13 Dec, 3:58 PM | All recommendations on the remaining design questions are accepted | The twelve answers now in the design's decision table are his |
| 13 Dec, 4:03 PM | Kafr El Regalt has one pitch | The Pitch entity ships with one default pitch per club, and no pitch selector until a club has more than one |
| 13 Dec, 4:03 PM | Release stays manual, which is already how App Store Connect is configured | Approval and publication are separate events |
| 13 Dec, 4:03 PM | No separate design files; he is wary of design mistakes | Screens are specified and shown as screenshots rather than handed over as design files |
| 13 Dec, 4:33 PM | Hide the push diagnostics and the send-test button in the player app on iOS, and he records the review video after that | What the recorded build shows the reviewer |
| 13 Dec, 4:55 PM | TestFlight upload is automated in the build pipeline | No manual upload step |
| 13 Dec, 4:55 PM | The Apple developer account is owned by atefmazher@icloud.com; youssefemadeldin63@icloud.com is admin on it | Who holds the account |
| 13 Dec, 4:55 PM | The launch club's Arabic name is كفر الرجالات | The name that reaches the database and later the marketplace |
| 14 Dec, 6:51 AM | Anything long goes in one markdown file, named for what it contains, with a line saying what it answers. Several messages in a row are not accepted | How work is delivered |
| 14 Dec, 7:00 AM | The App Review correspondence is done in the browser signed in as him, with a screenshot at each step. Read-only checks can use the API key | How App Store work is done |
| 14 Dec, 8:02 AM | Go ahead for the whole Apple sequence, with a screenshot at every step | The reply, the recording, the notes and the resubmit |
| 14 Dec, 8:15 AM | The app is Egypt only. If the API cannot make the change, use the browser | Distribution |
| 14 Dec, 8:36 AM | **Production is frozen.** Nothing goes to production until every phase of the design is finished and he says go | The production deploy of B and C, and the gate the design put on Apple's acceptance |

---

## 4. Standing rules he has set

1. **Production is frozen.** No merge to main that puts production on a new schema, and no production deploy, until every phase of the design is finished and he says go.
2. **Every phase gets its own full implementation plan first**, written from a fresh audit of the code that phase touches, before any code is written in it.
3. **The Marmah 90 repository is the record.** Design, phase plans and decision records live there, not in a side repo.
4. **The repository stays public** until he explicitly says otherwise.
5. **Messages are text only, in English**, with technical terms left exactly as they are: file names, commands, API names, product names. A voice note only when he asks for one, and then in Arabic.
6. **Anything long goes in one file.** A markdown file, named for what it contains, declaring at the top what it answers. Not a run of chat messages.
7. **A discussion is not closed until he says it is closed**, and nothing proceeds until he has given everything he needs to give.
8. **Anything that changes the App Store record is done in the browser** signed in as him, with a screenshot of each step. Read-only checks may use the API key.
9. **Cash at the pitch.** No online payment, no in-app purchase, in any phase of this design.

---

## 5. What is blocked, and on whom

### Blocked on him

- **The production deploy of phase B, and the merge to main.** Production is frozen by his own rule until the whole design is finished. Phase B is built, tested and on staging, and it stays there until then.
- **Five items in the phase C plan** (section 7, items 1 to 5). They are wording and decisions, not code, and the plan cannot be executed faithfully without them.
- **PR 49, the walk seed guard.** Open, one file, not merged. It caps the staging junk at one parked pair of slots instead of adding a pair on every push to staging. He has not said whether to merge it.
- **Whether the walk workflow should run when the walk seed script changes.** Today no workflow is triggered by a change under `scripts/` alone, so that file is untested by CI. Running the walks on it costs about 25 minutes per change.
- **How staff test the admin app.** Installing the build is not the same as signing in: testers need either staff accounts on the server or the shared demo admin account. Until he decides, the testers can open the app but cannot get past the sign-in.
- **The admin app's App Store rejection.** Its 1.0.0 version is still rejected with no reply written. The store record reports 2.1 for both apps, while his own architecture note says the admin app was rejected under 3.2 for being a single-organization internal app. That has to be settled by reading the admin app's own review thread before any reply is written, and it also decides whether the admin app belongs on the public store at all.
- **Google Play.** Both apps still have to go up. The player app has a closed test with two opted-in testers on release 1.0.0 (10), Egypt only. The admin app has none.
- **Commission.** Whether to charge anything at all, and on what basis. The field and the snapshot rule are settled; the commercial decision is not.
- **The phase D portal content**, beyond the scope written in the design.

### Blocked on Apple

- **The player app's 1.0.0 review.** Waiting for Review since 14 December 8:22 AM. Nothing to do but wait, and nothing publishes on its own because release is manual.
- **The admin app's App Store version.** Rejected, unresolved, no reply written. Its build is separately approved for external testing, so testers can use it now.

### Blocked on Google Play

- **Player app:** closed testing, two opted-in testers, release 1.0.0 (10) active, Egypt only. A wider track waits on those testers.
- **Admin app:** no testing track live, no testers. It has not started on Play.

---

## 6. Decided, then changed

Recorded so nobody reopens a question that was settled and then moved.

- **The written language.** Arabic with English technical terms in the morning of 13 December, then English only the same day at 12:46 PM. English is the rule.
- **Voice notes.** Stopped entirely at 10:29 AM on 13 December, then allowed again at 1:59 PM on request only, in Arabic. On request is the rule.
- **Where decision records live.** A `decisions` folder was created in the workspace repo on 13 December at 1:58 PM, then deleted at 4:04 PM and created in the Marmah 90 repo instead. The Marmah 90 repo is the record.
- **The review build's version number.** The player app was moved from 1.0.2+12 to 1.0.0+13 so a build could attach to the rejected 1.0.0 record, then moved back to 1.0.2+12 in the project file, with the review version set at build time in the pipeline instead.
- **The player app's 2.1 reply.** The first draft described a multi-club marketplace, which the shipping build is not. It was rewritten to describe the one-pitch booking app.
- **TestFlight upload.** Manual, then automated in the build pipeline the same day.
- **The launch club's Arabic name.** A placeholder was used while building phase B, then corrected to كفر الرجالات.
- **Availability.** 174 territories became Egypt only on 14 December, and the App Review notes were corrected to match.
- **The review thread.** Rather than argue with the earlier answers or edit them, a fourth reply corrected the availability statement once the change was live: Egypt only, not 174 territories, nothing else in the answers changed.
- **His own first reply.** A draft he started, still carrying two unfilled placeholders and no attachment, was deleted and reposted from the final text with the recording attached.
- **The gate on the phase B production deploy.** The design gated it on Apple accepting phase A. It is now frozen until the whole design is finished and he says go, with Apple's acceptance as one condition inside that.

---

## 7. Open questions he has not answered

1. **Does phase C end at "submitted" or at "accepted" for the admin app?** The design says both in different places: the deliverables and exit criteria say submitted to and accepted on the public App Store, while the rollout paragraph says the admin app is not on the public store and its builds can be replaced without review. The plan assumes the phase ends at submitted, with acceptance treated as an external event like phase A.
2. **The club request's fields are missing from the Club entity in the design.** The design puts contact name, contact email and a note on the club row and rejects a separate request table, but its column list does not have those columns. The plan adds them in the first migration. The design text needs the same correction, or the next reader will build a table the design explicitly rejects.
3. **The venue name field is dropped in phase C while an endpoint must keep returning it.** The design drops the settings name in C, and another part of the design requires the legacy pitch endpoint to keep returning a name. The plan keeps the field and fills it from the club. The design should say so.
4. **"The admin app is accepted on the public App Store" cannot be verified from the repository.** It is an external event. Either the criterion changes, or the phase closes on something that can be evidenced.
5. **The one-time password email needs the email provider's key on staging and production** before the super admin flow can be walked end to end. If the key is not there, the provisioning endpoint has to return the temporary password to the super admin instead, which the plan does not want to build.
6. **Whether to correct `docs/MASTER-DESIGN.md` in place** for the contradictions above, or leave the plan as the authority and the design as history.
7. **Whether to merge PR 49**, and whether the walk workflow should run when the walk seed script changes.
8. **Staff testing accounts for the admin app:** real staff accounts on the server, or the shared demo admin account.
9. **Commission:** whether it is charged at all, and on what basis. No billing code exists in any phase.
10. **The phase D portal content**, beyond the scope already written.
11. **The admin app's App Store position:** reply to the existing rejection now, or let the phase C multi-tenant build answer it, and whether the app belongs on the public store or should be distributed unlisted.

---

## 8. Phase D, in its own words

**Where it stands.** Phase D is built and running on staging. The super-admin portal is a separate web application with its own container and its own host on staging, and it is the only way the platform's own screens exist: sign-in, the club list with each club's figures, one club with its logo and its admins, the queue of clubs waiting for a decision, and the platform's totals. Nothing of it is on main, and production is untouched.

**What was built.** A metrics endpoint that counts the platform and every club on demand rather than storing a copy; club logos uploaded as bytes, checked by their signature rather than their file name, stored on a volume and served under a static route; and the portal itself, in the Marmah 90 design system, Arabic by default and right to left, with every string in both languages. Nine work items, one commit each, with the portal's own CI running its build and its tests on every push.

**The storage deviation, and why.** The design allows a club logo to be a URL. The plan uploads the file instead, and stores it on a disk-backed store behind an interface rather than in an object bucket, because a bucket is a spending decision and spending is his. If he wants real object storage later, the interface is the seam: one implementation changes and nothing else does.

**The screen gate.** The design puts the sign-off in a pull request. His standing rule is no pull request unless he asks, so the spec and the screenshots are delivered as files: `docs/phases/PHASE-D-SCREENS.md` for the spec, `docs/phases/PHASE-D-SCREENS-SHOTS.md` for the screenshots taken from the portal on staging, in both languages, with an empty state and an error state among them.

**What it cost, and what it caught.** Three defects the phase found that the tests had not: the booking list never named the club a booking was at, so a player with bookings at two clubs could not tell the cards apart; the API could not create its media directory as the user it runs as, so the first deploy died in a restart loop; and the bootstrap seeder forced a club onto every account it matched, which a platform admin cannot have, so the second restart loop came from a platform admin existing at all. All three are fixed, each with the check that proves it.

**The logo, and what it taught.** The design says a club's logo shows in both mobile apps. It did not, and no test would have said so: the API answers the logo as a path on its own host and both apps handed that path to a widget that needs a host, so the upload worked, the file was served, and every screen showed the fallback. Both apps now resolve either shape against the API's origin, and the walk screenshots from run 49306446749 show the uploaded logo on the player's club card and in the admin app's header. The booking card also shows the club's logo and name now, in the screen's own language, which is the same rule he set for dates and money.

**The walks, and what they closed.** Every goal the two apps have is now green on a real emulator against staging: seventeen of seventeen player goals and ten of ten admin goals, in one run. Getting there turned up six things worth knowing, five of them in the walks themselves and one in the app: a booking card that named its club only in English on an Arabic screen, which the payload now answers in both languages. The walks that book now arrive with their own account instead of the shared one, tap again when a tap is swallowed, look past today when a day has no bookable slot left, and cancel the booking they made so a club's day is left as it was found.

**What is still open.** Two things, both outside the code. The admin signing in on the device with the emailed temporary password needs a real mail sender on staging, since the temporary password travels by email only. And the push goal cannot pass on the emulator image, where Firebase answers `AUTHENTICATION_FAILED` at token retrieval; it needs a real device or a Firebase project that accepts the emulator. Everything else in phase D is verified on staging.

---

## 9. The board the walks filled, and the cleanup that empties it

**What happened.** On 17 December 2026 the admin walk that books a slot for a walk-in customer, G-ADMIN-10,
failed twice in a row with "no slot on this board offers book" (runs 50091057214, 50097512503). It was not
the walk. The database had twenty-one slots on today and fourteen on the 18th, and the 18th already carried
four confirmed bookings: the walk opened that board, found four cards, and every one of them was taken.

**Why.** A walk that confirms a booking leaves it behind, on purpose and by design: G-MEDIA-04 confirms one
so the second account has a photo to see on a booked slot, and its own header says the hold is left to
expire. Nothing cancelled them. Staging's board is shared by every run, so the bookings accumulate run after
run until a day has no bookable slot left on it, and the first walk that needs one fails looking for a state
the board does not have.

**The answer, in two halves.** A walk should not depend on a previous run having tidied up, so G-ADMIN-10 now
looks forward from tomorrow to the first day that has a slot it can book, up to a week, and fails only if the
whole week is empty. And staging should not fill with our bookings, so `scripts/cleanup-walk-data.sh` runs
always at the end of the regular player and admin emulator jobs. It deletes only slots named by the harness
and reports deletions, already-absent slots and refusals separately. The harness records the exact held booking
ID. Cleanup searches the admin users endpoint for exact walk emails registered in that run, then cancels only
active player bookings whose booking-detail UserId matches a verified account ID. It reports skips when that
proof is missing and never changes accounts. The forward search remains useful when a prior run could not
clean up or older walk bookings still occupy the board.

**What this costs the next person if it is forgotten.** A day with no bookable slot looks exactly like an app
bug, and it is not one. If a walk that needs an Available slot starts failing on a day that should have
plenty, read the board's bookings before the app's code.


## 10. Reporting and avatar downscale on staging

- **G-MEDIA-10:** [run 50137390226](https://github.com/youssefemadeldn/marmah-90/actions/runs/50137390226) verified that the report leaves the booking visible and hides the photo for the reporter only. The owner still sees it on the same card after signing back in. See walk 006 for both screenshots and the staging API asset-ID fix.
- **G-MEDIA-11:** The original 4,000×3,000 fixture uploaded as 682×512 WebP. On the client crop fix, the next object was measured at **512×512 pixels, WebP, 4,932 bytes, and no EXIF or XMP**. The app center-crops before encoding and steps down from quality 80 to a floor of 40 only if needed to meet the strict 120,000-byte upload target. See walk 007 for the baseline, screenshot, and independent bucket check. The first crop verification job was red on log decoding; the object from that run was verified independently. [Focused rerun 50191522724](https://github.com/youssefemadeldn/marmah-90/actions/runs/50191522724) passed the player walk and its automatic R2 check with the same measurements. The unrelated Play-services push job remained red.
- **The system picker and the crop, on a device:** checked by him on a real device and passed, recorded 21 December 2026. This closes the one layer no walk can reach for the photo flow. It is a manual check by the product owner, not a repeatable test, and his report did not split it by app; walk 002 carries the detail and that caveat.
- No production changes or store submissions.

## 11. The staging media host, and what the rows still say

**What changed.** The staging API's `Storage__R2__PublicBaseUrl` moved from the bucket's `r2.dev` address to
`https://marmah-media-staging.vetlinkapp.com` on 21 December 2026. One environment variable and a deploy; no
row was rewritten, no code changed. Deployment `j8gcj5j4pavgmlvt78kb2ryj`, and `/health` answered ok
afterwards.

**What the rows said before and after.** Untouched, which is the point:

- `Clubs.LogoUrl` still `https://pub-d34c1d4d648a4f5aacfdddcf1f380a15.r2.dev/clubs/3f7c1a529b4e4d3a8c116a0b5e2d7001-9b519e9012127fec.webp`
- `AspNetUsers.AvatarUrl` still `https://pub-d34c1d4d648a4f5aacfdddcf1f380a15.r2.dev/users/9c427bec5f9e4090b97d23d8d11e7854-avatar-297822d9dca23056.webp`
- the gallery rows hold keys, not URLs, and did not change either

**What the API answers now, and the same object fetched through it.** All four classes, 200 `image/webp`,
byte-identical to the same key on `r2.dev` (same size, same sha256):

| Surface | URL | Bytes |
| --- | --- | --- |
| logo | `.../clubs/3f7c1a529b4e4d3a8c116a0b5e2d7001-9b519e9012127fec.webp` | 792 |
| cover | `.../clubs/3f7c1a529b4e4d3a8c116a0b5e2d7001-cover-ed456191762d4aec.webp` | 830 |
| gallery | `.../clubs/3f7c1a529b4e4d3a8c116a0b5e2d7001-gallery-fa7a1c3d0b008ee5.webp` | 1072 |
| player avatar | `.../users/9c427bec5f9e4090b97d23d8d11e7854-avatar-297822d9dca23056.webp` | 768 |

**Two shapes in the rows now, and both read the same.** A picture committed *after* the flip is stored with
the new host, because the commit answer and the resolver read the same setting: the cover row now holds
`https://marmah-media-staging.vetlinkapp.com/...`. A picture committed *before* it still holds an `r2.dev`
address and is rewritten at read. Neither needs a migration, and that is the whole reason the resolver exists.

**The apps, looked at, not assumed.** Run `50741799100`, ordinary lists on head `1afa05e`: player 20 of 20
green, admin 13 of 13 green, and the push job red as usual on the emulator image.

- `admin-G-MEDIA-01-05-stub-upload.png`: the club header, the account circle and the logo block all drawing
  pictures uploaded during that walk.
- `admin-G-MEDIA-02-05-cover-upload.png` and `admin-G-MEDIA-02-06-gallery-three.png`: the cover drawn, and
  three gallery pictures drawn with the count at "3 of 12".
- `player-G-MEDIA-04-06-board-card.png`: a booked slot drawing the booker's round avatar beside the nickname.

Not captured in this run: the player app's club-card cover, which no walk screenshot shows. The payload it
draws from is proven above; the screen itself is not, and this line is here so nobody reads the list as
covering it.

**Production, read and not touched.** The production API (`marmah-90-api`) has no storage settings at all - no
bucket, no public base - so production media is unconfigured rather than pointed somewhere wrong.
`marmah-media.vetlinkapp.com` resolves through Cloudflare and answers a missing key with the same `Not Found`
page the staging bucket host answers, which is what a bucket-attached custom domain looks like; it does not
say which bucket, and the staging key is absent from it. Whether production's custom domain is wired up
stays his to confirm.
