# Phase D screens: the screenshots

Taken from the portal built from this branch and served on staging, at
https://marmah-portal.169.58.64.110.sslip.io/, against the staging API and the staging data, on
14 December 2026. Not mockups, not a design tool.

| File | Screen | Language | State |
| --- | --- | --- | --- |
| `portal-sign-in-ar.png` | Sign in | Arabic | Empty form |
| `portal-clubs-ar.png` | Clubs | Arabic | Seven clubs, real per-club figures, Arabic digits and date |
| `portal-clubs-en.png` | Clubs | English | The same seven clubs, English digits and a written date |
| `portal-clubs-empty-filter-ar.png` | Clubs | Arabic | Empty: status Pending and city Giza match nothing, with Clear filters |
| `portal-club-detail-ar.png` | One club | Arabic | A real club: fields, status, phone, the 90 mark where it has no logo |
| `portal-requests-ar.png` | Requests | Arabic | Four clubs waiting, each with what the applicant wrote |
| `portal-totals-ar.png` | Totals | Arabic | The platform's eight figures |
| `portal-totals-error-ar.png` | Totals | Arabic | Error: the API is down, with the retry |

The files live in the agent's downloads folder; they are delivered with the phase report.

**What the error state took.** With the API stopped, a full page reload signs the portal out, because
the session is checked against the API on load. The error state is therefore reached the way an admin
reaches it: sign in with the API up, then navigate inside the app while the API is down. The
screenshot is that: the Totals screen, its error line, and its retry button.

**What is not here.** A screenshot of a club admin's own app showing the club logo, and of the player
app's club card: those are the two apps, and their evidence is the emulator walks rather than a
browser.
