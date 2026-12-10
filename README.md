# Marmah 90

Pitch booking system for Marmah 90.

## Structure
- `backend/` .NET 11 Web API, layered (Data, Repository, Services, WebAPI, Tests), PostgreSQL.
- `admin_app/` Flutter admin app (Mohsen).
- `player_app/` Flutter player app.
- `scripts/e2e_backend_check.py` end-to-end check against a running backend.

No secrets live in this repo. Connection string, JWT key and the dev admin password are set with `dotnet user-secrets` (see below). Build outputs and APKs are not committed.

## How to run

## 0. Install once
- Docker Desktop (for the database). Or a local PostgreSQL 15+ if you prefer, see 1b.
- .NET SDK 11 (dotnet.microsoft.com). Check: `dotnet --version`
- Flutter SDK 3.50 or newer plus Android Studio (for the Android emulator and SDK). Check: `flutter doctor` and fix what it marks in red for Android.
- For iPhone or iOS simulator you need a Mac with Xcode. Not needed for Android.

## 1. Database
### 1a. With Docker
    docker run --name marmah-db -e POSTGRES_PASSWORD=postgres -e POSTGRES_DB=marmah90 -p 5432:5432 -d postgres:17
Later: `docker start marmah-db` after a restart.
### 1b. Local PostgreSQL
Create an empty database named `marmah90` and use your own user and password in step 2.

## 2. Backend
    cd backend/Marmah90.WebAPI
    dotnet user-secrets init
    dotnet user-secrets set "ConnectionStrings:Marmah90DB" "Host=localhost;Port=5432;Database=marmah90;Username=postgres;Password=postgres"
    dotnet user-secrets set "Jwt:Key" "put-any-random-text-of-40-or-more-characters-here"
    dotnet user-secrets set "SeedAdmins:0:Password" "ChooseATempPassword1"
Run it (Development mode creates the tables and test data by itself):

    export ASPNETCORE_ENVIRONMENT=Development          # Windows PowerShell: $env:ASPNETCORE_ENVIRONMENT="Development"
    dotnet run --urls http://0.0.0.0:5000

Check: open http://localhost:5000/swagger. You should see the API page.
What you get: admin Mohsen (Mohsen.Ayman@marmah90.com) with the temporary password above, and a few test players: `player1@example.test` to `player5@example.test`, password `Dev-Passw0rd`, with sample slots and bookings.
The temporary password only works in Development. Email (Resend) and push (Firebase) are not needed for this run; they are only logged.
Keep this terminal open while you test.

## 3. Apps (same steps for both)
Open a second terminal. Replace `admin_app` with `player_app` for the other one.

    cd admin_app
    flutter pub get
    dart run build_runner build --delete-conflicting-outputs

### Android emulator (easiest)
Start an emulator in Android Studio (Device Manager), then:

    flutter run
The app already points to `http://10.0.2.2:5000/api/v1`, which is how the emulator reaches your computer.

### Real Android phone
1. Phone and computer on the same Wi-Fi. Enable USB debugging and plug the phone in.
2. Find your computer's IP (for example 192.168.1.20). Allow port 5000 through the firewall if asked.
3. Run: `flutter run --dart-define=DEV_API_URL=http://192.168.1.20:5000/api/v1`

### iOS simulator (Mac only)
    flutter run --dart-define=DEV_API_URL=http://localhost:5000/api/v1

## 4. What to try
- Admin app: log in as Mohsen. Open Schedule, check slots from 3 PM, close and reopen one, book for a customer, cancel with a reason, look at Users and Settings, switch language to Arabic.
- Player app: log in as player1@example.test. Pick a day, tap a slot, Book, watch the countdown, Confirm. Open My bookings and try Cancel. Try a second hold and the limits.
- Use both apps together: a player books, then the admin sees it.

## 5. If something fails
- App says "No connection": backend not running, wrong URL, or firewall. Open `http://<same address>:5000/swagger` in the phone browser to test.
- Backend says "No database connection": step 2 secrets are wrong or Docker is stopped.
- Build errors: send me the exact message and the command you ran. Fix rounds are expected after a first run.

## 6. Still needed from you later (not for this run)
- Resend sender address and API key (sent only through a secure vault link, never chat). Needed for password reset emails.
- Firebase project and its two config files (google-services.json, GoogleService-Info.plist). Needed for push reminders.
- Where to host the backend and its public URL. Needed for release builds.
- Email for the second admin, Mostafa, when you want him added.

## Choosing the environment (both apps)
The apps pick the API at build time with `--dart-define=ENVIRONMENT=...`:

| ENVIRONMENT | API |
| --- | --- |
| `dev` (default) | `DEV_API_URL`, default `http://10.0.2.2:5000/api/v1` (local backend from the Android emulator) |
| `staging` | `https://marmah-staging-api.169.58.64.110.sslip.io/api/v1` |
| `prod` | `https://marmah-api.169.58.64.110.sslip.io/api/v1` |

    flutter run --flavor staging --dart-define=ENVIRONMENT=staging
    flutter build apk --release --flavor prod --dart-define=ENVIRONMENT=prod

Each URL can be overridden with `DEV_API_URL`, `STAGING_API_URL` or `PROD_API_URL`. Each app also has `.vscode/launch.json` with dev, staging and prod run configurations. In Android Studio add the same `--dart-define` under Run, Edit Configurations, Additional run args.

## Build flavors, package ids and releases

Both apps have two Android flavors. They differ in package id and app name, so a staging build and a production build can be installed on the same phone:

| Flavor | Player package id | Admin package id | App name |
| --- | --- | --- | --- |
| `prod` | `com.marmah90.player` | `com.marmah90.admin` | Marmah 90 / Marmah 90 Admin |
| `staging` | `com.marmah90.player.staging` | `com.marmah90.admin.staging` | Marmah 90 Staging / Marmah 90 Admin Staging |

Flutter needs the flavor on every build or run:

    flutter run --flavor prod --dart-define=ENVIRONMENT=dev
    flutter build apk --release --flavor staging --dart-define=ENVIRONMENT=staging
    flutter build apk --release --flavor prod --dart-define=ENVIRONMENT=prod

Firebase config is per flavor and is never committed: put the file at `android/app/src/<flavor>/google-services.json`. CI writes it from repository secrets (`GOOGLE_SERVICES_{PLAYER,ADMIN}_STAGING_JSON` for staging, `GOOGLE_SERVICES_{PLAYER,ADMIN}_JSON` for production). The staging flavor is registered in the `marmah-90-staging` Firebase project, production in `marmah-90`. Without the file the app builds but push and crash reporting stay off.

The app version lives in each `pubspec.yaml` (`version: 1.0.2+12`), and the APK `versionName` follows it. CI publishes three kinds of release:

- `v<version>` on `main`: immutable and never overwritten. If the tag already exists the release job skips publishing, writes a warning and a summary line naming the tag, and stays green; the APKs stay as that run's artifacts. Bump `version` in both apps to cut a new release.
- `staging-v<version>` on `staging`: written once, on the first push of that version, and never touched again, so a build that was tested can still be fetched exactly. A later push of the same version keeps its APKs as that run's artifacts, writes a line in the run summary, and the job stays green.
- `staging-latest`: one rolling prerelease that always follows the newest `staging` build, with fixed asset names and notes naming the commit. It never deletes or replaces a version tag.
