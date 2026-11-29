# Marmah 90 Backend

.NET 11, PostgreSQL, layers: Data -> Repository -> Services -> WebAPI. Tests in Marmah90.WebAPI.Tests (xUnit, in-memory Sqlite).

## Setup
Secrets go in user-secrets or environment variables, never in appsettings.json.

    cd Marmah90.WebAPI
    dotnet user-secrets init
    dotnet user-secrets set "ConnectionStrings:Marmah90DB" "Host=localhost;Database=marmah90;Username=...;Password=..."
    dotnet user-secrets set "Jwt:Key" "<at least 32 random chars>"
    dotnet user-secrets set "Resend:ApiKey" "<key>"
    dotnet user-secrets set "Resend:From" "Marmah 90 <no-reply@yourdomain>"
    dotnet user-secrets set "AppLinks:PasswordResetUrl" "<reset page url>"
    dotnet user-secrets set "Firebase:CredentialsPath" "<path to service account json>"

## Admin
Only one admin is seeded: Mohsen (Mohsen.Ayman@marmah90.com), set in `SeedAdmins` in appsettings.json. More admins: add entries there (FullName, Email, optional Phone).
In production the admin sets a password through forgot-password (needs Resend). For a first local run (Development only) set a temporary password:

    dotnet user-secrets set "SeedAdmins:0:Password" "<temporary password, 8+ characters>"

This is ignored outside Development.

Without Resend or Firebase keys, email and push are logged only.

## Migrations
    dotnet ef database update --project Marmah90.Data --startup-project Marmah90.WebAPI
Development applies migrations on start and seeds mock data. Production: apply migrations manually.

## Run / test
    dotnet run --project Marmah90.WebAPI
    dotnet test
