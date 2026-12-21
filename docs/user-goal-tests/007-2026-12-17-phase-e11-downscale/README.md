# Walk 007: Stored player avatar downscale (G-MEDIA-11)

**Status: the staging player walk and its automated R2 check passed.**

The staging-only picker seam uses a 4000×3000 JPEG with synthetic GPS in a valid EXIF directory. It exercises device-side processing, upload and commit, not the phone's photo picker - that pick, with
the crop, was checked by him on a real device and passed (recorded in walk 002, 21 December 2026). The independent checker downloads the committed R2 object. The app's circular portrait alone cannot prove that the object is square.

## Baseline

[Focused run 50164571122](https://github.com/youssefemadeldn/marmah-90/actions/runs/50164571122) on `781bb42` confirmed a fresh account opened Profile. The upload step's finder lost its button when the spinner replaced it; the failure screenshot shows the spinner. The upload still completed and `POST /api/v1/me/avatar/commit` returned 200. Reading that exact walk account's fresh profile provided the committed object URL, and R2 returned the object with HTTP 200. The WebP measured **682×512, 16,198 bytes**, so it failed the square requirement. `0df347e` makes the walk wait on the avatar block across the spinner. The app fix follows: center-crop to 512×512 before encoding, strip metadata, and put only an object strictly under 120,000 bytes.


## After the crop fix

[Focused run 50188984977](https://github.com/youssefemadeldn/marmah-90/actions/runs/50188984977) on `c3f4547` uploaded the fixture. `G-MEDIA-11-02-uploaded-still.png` in the [walk artifact](https://github.com/youssefemadeldn/marmah-90/actions/runs/50188984977/artifacts/17178702978) shows the committed landscape in the Profile avatar. The runner marked its verification step red because `logcat.txt` contained a non-UTF-8 byte. After correcting the log reader, the independent checker read the original run's exact object URL from the saved artifact and fetched the object with HTTP 200. Result: **WebP, 512×512 pixels, 4,932 bytes, no EXIF or XMP**. This is proof from the object, not inference from the screenshot.


## Automated confirmation

[Focused run 50191522724](https://github.com/youssefemadeldn/marmah-90/actions/runs/50191522724) on `684ac56` passed both the player upload and the automatic R2 byte check. The object was **WebP, 512×512 pixels, 4,932 bytes, with no EXIF or XMP**. `G-MEDIA-11-02-uploaded-still.png` in the [walk artifact](https://github.com/youssefemadeldn/marmah-90/actions/runs/50191522724/artifacts/17179554151) shows the uploaded fixture. The separate Play-services push job failed; it did not perform the media check. The admin emulator was skipped on this focused run.
