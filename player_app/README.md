# Marmah 90 - Player app

Flutter app for players: browse the 14-day slot calendar, hold a slot, confirm, cancel inside the window, push reminders. Dark theme only, Arabic and English (RTL).

## Run
    flutter pub get
    dart run build_runner build --delete-conflicting-outputs
    flutter run --dart-define=DEV_API_URL=http://10.0.2.2:5000/api/v1
Production: `--dart-define=ENVIRONMENT=prod --dart-define=PROD_API_URL=https://<your-host>/api/v1`

## Push (Firebase)
Add `android/app/google-services.json` and `ios/Runner/GoogleService-Info.plist`, plus the google-services Gradle plugin. Without them the app runs and push is skipped.

## Structure
Translations: easy_localization (assets/translations/en.json and ar.json, typed wrapper in lib/l10n/app_strings.dart).
Clean Architecture, feature-first (auth, slots, bookings, profile), Cubit + injectable, ApiManager returning Either<Failure, T>, go_router. Push wrapper lives in `lib/core/push`.

## Tests
    flutter test

## Known limits
- Not run on a device or emulator yet, only `flutter analyze` and unit tests.
- Bundle id `com.marmah90.player` is an assumption.
- My bookings tab is stale if opened before a new booking; pull to refresh.

## Live API test
With the backend running in Development mode: `flutter test test_live` (uses the real data layer against http://localhost:5000, override with --dart-define=LIVE_API=...).
