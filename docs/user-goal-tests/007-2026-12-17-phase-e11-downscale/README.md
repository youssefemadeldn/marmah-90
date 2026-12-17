# Walk 007: Stored player avatar downscale (G-MEDIA-11)

**Status: awaiting verification after the crop fix.**

The staging-only picker seam uses a 4000×3000 JPEG with synthetic GPS in a valid EXIF directory. It exercises device-side processing, upload and commit, not the phone's photo picker. The independent checker downloads the committed R2 object. The app's circular portrait alone cannot prove that the object is square.

## Baseline

[Focused run 50164571122](https://github.com/youssefemadeldn/marmah-90/actions/runs/50164571122) on `781bb42` confirmed a fresh account opened Profile. The upload step's finder lost its button when the spinner replaced it; the failure screenshot shows the spinner. The upload still completed and `POST /api/v1/me/avatar/commit` returned 200. Reading that exact walk account's fresh profile provided the committed object URL, and R2 returned the object with HTTP 200. The WebP measured **682×512, 16,198 bytes**, so it failed the square requirement. `0df347e` makes the walk wait on the avatar block across the spinner. The app fix follows: center-crop to 512×512 before encoding, strip metadata, and put only an object strictly under 120,000 bytes.
