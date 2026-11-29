# Marmah 90 Admin (Flutter)

Admin app for Mostafa and Mohsen: schedule, bookings, users, settings, account. Dark theme only. Arabic and English (RTL follows the language).

Architecture: Clean Architecture, feature-first (auth, schedule, bookings, settings, users). Cubits, get_it + injectable, one `ApiManager` returning `Either<Failure, T>`, go_router, ScreenUtil on a 390 x 844 canvas.

## Run
    flutter pub get
    dart run build_runner build --delete-conflicting-outputs   # DI config
    flutter run --dart-define=DEV_API_URL=http://10.0.2.2:5000/api/v1
    flutter build apk --dart-define=ENVIRONMENT=prod --dart-define=PROD_API_URL=https://your-api/api/v1

Defaults: dev `http://10.0.2.2:5000/api/v1` (Android emulator to host machine), prod placeholder. Set the real prod URL with `--dart-define=PROD_API_URL=...`.

## Notes
- Times are shown in the pitch time zone (`kPitchTimeZone` in `lib/core/constants/app_constants.dart`, Africa/Cairo).
- Only accounts with role Admin can sign in. Admins set their password through the backend forgot-password flow.
- Bundle id: com.marmah90.admin (assumed, change when confirmed).

## Test
    flutter test
