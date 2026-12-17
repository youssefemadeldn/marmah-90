# Walk 006: Reporting a board photo (G-MEDIA-10)

**Status: passed on the updated staging API (player emulator).**

The owner sets a photo and books a slot. A second account sees the photo on that same card, reports it, and sees the card without the photo. Then the owner signs back in and still sees the photo on the same card. The final screenshot is required: a blank card for the reporter alone would not distinguish a personal hide from a takedown. The picker seam exercises upload and display, not the phone's photo picker.

## Staging runs that did not complete the goal

- [50111504081](https://github.com/youssefemadeldn/marmah-90/actions/runs/50111504081), `0d31707`: step 6 found the photo; step 7 did not open the report sheet (`G-MEDIA-10-07-report-failed.png`). The running staging API returned avatar URLs but omitted `bookedByAvatarAssetId`, which the app needs in order to offer reporting. No report was submitted. This result does not judge the gesture with valid data.
- [50120865123](https://github.com/youssefemadeldn/marmah-90/actions/runs/50120865123), `b6d4b40`: stopped at step 6 (`G-MEDIA-10-06-photo-drawn-failed.png`). The screenshot showed Dec 19 selected but only afternoon and evening slots. A live read confirmed the exact booked card was on Dec 19 in the early morning. The harness now waits for the selected day's response and searches from the top if the card is not visible (`823c7b3`). It does not change the app gesture.

The staging API was then deployed from `b6d4b40`. A fresh read of the Dec 18 club board returned an asset ID on all seven cards with photos, compared with none before the deploy. [50137390226](https://github.com/youssefemadeldn/marmah-90/actions/runs/50137390226) is the first run after that check.


## Passing run

Run `50137390226` on `823c7b3`, player emulator: ten screenshots, drive exit 0. POST `/media/reports` returned HTTP 200. On the Dec 19 8:00–9:30 AM card:

- Step 6, `G-MEDIA-10-06-photo-drawn.png`: the reporter sees the owner's photo before submitting.
- Step 8, `G-MEDIA-10-08-photo-gone-still.png`: the reporter still sees the same booking and nickname, with no photo and with the report confirmation.
- Step 10, `G-MEDIA-10-10-owner-still-there.png`: after signing back in, the owner still sees the photo on the same card.

[Screenshots and recordings](https://github.com/youssefemadeldn/marmah-90/actions/runs/50137390226/artifacts/17158874182). Player and admin emulators passed. The separate push job failed. Build APKs on this commit still had one widget hit-test failure (72 tests passed). Booking cleanup got HTTP 429 at sign-in and skipped all six candidates; it cancelled none.
