# Phase E1 - Club logos on R2, behind the store that already exists

Status: **plan, not approved**. Nothing here has been applied to code, config or infrastructure.
Written 16 Dec 2026, after Emad's decision to move media to Cloudflare R2.

---

## 1. What this phase is, and what it is not

One slice: the club logo stops living on the Docker volume and starts living in an R2 bucket,
without changing anything a caller sees. Same endpoint, same 2 MB cap, same magic-byte check, same
`Clubs.LogoUrl` column, same URL shape for the apps.

This is step 1 of the revised order in the media proposal (R2 + the store, proxied). It is the
smallest change that makes the bucket real, and the only one that can be verified byte for byte
against today's upload path.

Explicitly **not** in this phase: the media table, presigned direct upload, player avatars, club
covers and galleries, image transforms, any mobile code, any production change.

---

## 2. Why an environment variable alone does nothing

The instruction "set `Storage__Provider` and the R2 variables" describes where this ends up, not
something that can be done now. In the staging code today:

| Thing | Where | Reality |
| --- | --- | --- |
| The interface | `backend/Marmah90.Services/Abstractions/Abstractions.cs:51` | `IClubLogoStore` with `SaveAsync(clubId, stream, extension)` and `Root()` |
| The only implementation | `backend/Marmah90.Services/Infrastructure/ClubLogoStore.cs:13` | `DiskClubLogoStore`, content-addressed files under `Storage:ClubLogoPath`, default `media/clubs` |
| The registration | `backend/Marmah90.WebAPI/Helpers/ServiceRegistration.cs:65` | `AddSingleton<IClubLogoStore, DiskClubLogoStore>()` - one line, no switch |
| The static route | `backend/Marmah90.WebAPI/Program.cs:131` | mounts `Root()` at `/media/clubs` |
| The caller | `backend/Marmah90.Services/Services/SuperAdminService/SuperAdminService.cs:314` | `logoStore.SaveAsync(...)`, then writes `club.LogoUrl` and an audit row |

There is no `Storage:Provider` key, no S3 client and no package that could speak to R2. Setting
`Storage__Provider=r2` on the container today would be read by nothing, the portal would keep
writing to the volume, and a "fetch it back from the bucket" check would fail because the bucket was
never touched - or, worse, appear to pass if it fetched the file from the disk route instead. That is
the failure mode worth avoiding: a verification that proves the wrong thing.

So the config step is real work, and it needs the code first.

---

## 3. Preconditions before a line changes

1. **Emad's approval of the media proposal.** His standing instruction is no code, config or
   infrastructure changes until he approves the plan.
2. **The R2 token in the vault.** Entry "Marmah 90 media bucket - Cloudflare R2" (link
   `request_ECUDPREAFGVDG7YYRRLOXRXMGAUK3XDE`), holding the Access Key ID and Secret Access Key.
   One token covers both buckets; the bucket name differs per environment.
3. **Two non-secrets in chat:** the Cloudflare account id (received:
   `87e4371c73069a74b2c074980cb32ee0`), and the staging bucket's public base URL - its `r2.dev` URL,
   which he is switching on now. Without it players cannot load the logo, so the phase cannot close
   without it, and it is not something to guess.
4. **Staging only.** Production's Coolify variables are not touched in this phase.

---

## 4. The configuration contract

Names follow the existing `Section:Key` / `Section__Key` convention already used for `Storage`,
`Firebase`, `Resend` and `AppLink`.

| Key | Env var | Staging value | Secret |
| --- | --- | --- | --- |
| `Storage:Provider` | `Storage__Provider` | `r2` | no |
| `Storage:R2:AccountId` | `Storage__R2__AccountId` | the account id | no |
| `Storage:R2:AccessKeyId` | `Storage__R2__AccessKeyId` | from the vault | yes |
| `Storage:R2:SecretAccessKey` | `Storage__R2__SecretAccessKey` | from the vault | yes |
| `Storage:R2:Bucket` | `Storage__R2__Bucket` | `marmah90-media-staging` | no |
| `Storage:R2:PublicBaseUrl` | `Storage__R2__PublicBaseUrl` | the staging bucket's `r2.dev` URL | no |
| `Storage:ClubLogoPath` | unchanged | `media/clubs` | no |

`Storage:Provider` defaults to `disk` when absent, so a container with no R2 keys behaves exactly
as it does today and the rollback is one variable, not a revert.

**The public base URL is per environment and it is `r2.dev` for now.** Emad's decision (16 Dec):
both environments use the bucket's `r2.dev` URL until he buys a domain for Marmah. So the value is
`https://pub-<hash>.r2.dev` for staging, and the production bucket's own `r2.dev` URL when production
moves. Swapping to a custom domain later is this one variable and nothing else - no code, no
redeploy of anything but the container's environment. Two things to say plainly about the stopgap:
Cloudflare rate-limits `r2.dev` and documents it as not for production traffic, so it is fine for
staging and for a first production cutover, and it should be raised again before Marmah has real
traffic on it. It is also a different URL per bucket, which is why it is an environment variable
and not a constant.

---

## 5. Code changes, file by file

**`Abstractions.cs`** - one addition to `IClubLogoStore`:

```csharp
/// <summary>Where local files are served from, or null when the store keeps nothing locally.</summary>
string? LocalRoot { get; }
```

`Root()` stays for `DiskClubLogoStore` and its tests. A bucket has no local root, so the host can
tell the two apart without knowing which class it got.

**`Infrastructure/ClubLogoStore.cs`** - `DiskClubLogoStore.LocalRoot => Root();` Nothing else moves.

**New `Infrastructure/R2ClubLogoStore.cs`** - same content-addressing contract as the disk store so
that two uploads of one picture are one object and a replaced logo gets a new key instead of being
overwritten under a cache:

- object key `clubs/{clubId:N}-{hash16}.{ext}` (matches the disk file name exactly)
- upload with `AWSSDK.S3`, `ServiceURL = https://{AccountId}.r2.cloudflarestorage.com`,
  `AuthenticationRegion = "auto"`, `ForcePathStyle = true`
- `ContentType` from the sniffed extension, `Cache-Control: public, max-age=31536000, immutable`
  (safe because the name contains the hash of the bytes)
- returns the absolute URL `{PublicBaseUrl}/clubs/{file}`
- no delete, no listing, no presign in this phase
- fails loudly: an R2 error is an error, not a silent fall back to disk. Falling back would put a
  logo on a volume that nobody backs up and report success.

**`ServiceRegistration.cs`** - replace the single line with a provider choice:

```csharp
var provider = configuration["Storage:Provider"];
if (string.Equals(provider, "r2", StringComparison.OrdinalIgnoreCase))
    services.AddSingleton<IClubLogoStore, R2ClubLogoStore>();
else
    services.AddSingleton<IClubLogoStore, DiskClubLogoStore>();
```

**`Program.cs`** - mount the static route only when there is a local root:

```csharp
var localRoot = app.Services.GetRequiredService<IClubLogoStore>().LocalRoot;
if (localRoot is not null) { Directory.CreateDirectory(localRoot); app.UseStaticFiles(...); }
```

**`Marmah90.WebAPI.csproj`** (or the Services project, where the store lives) - add `AWSSDK.S3`.
It is the only new dependency, and it is the official client.

**Nothing else changes.** `SuperAdminService` already takes `IClubLogoStore`, and the controller,
the 2 MB cap, the PNG/JPEG/WebP magic-byte sniff and the `club.logo.changed` audit row are all
untouched. That is the whole point of the interface the phase D plan put there.

---

## 6. Tests

- Existing `ClubLogoUploadTests` keep passing against `DiskClubLogoStore` (unchanged behaviour).
- New unit tests for `R2ClubLogoStore` with a stubbed S3 client: key shape, hash dedupe, content
  type, returned URL, and that an S3 failure surfaces as an error rather than a disk write.
- New unit test for the provider selection: `Storage:Provider=r2` resolves the R2 store, absent
  resolves the disk store, and an unknown value fails at startup instead of silently choosing disk.
- The static route is absent when the provider is `r2` (checked in the test host).

---

## 7. Deploy and the byte-for-byte check

1. Branch `phase-e/r2-store` off staging, CI green, merge to staging (no deploy happens on merge).
2. Set the six variables on the staging API in Coolify, deploy by hand, confirm `/health`.
3. Verification, with the same super admin account used before:
   a. generate a small PNG of known bytes in the workspace and keep its `sha256`;
   b. upload it through the portal as a club's logo;
   c. read `Clubs.LogoUrl` from the staging DB and confirm it is the R2 host, not `/media/clubs`;
   d. fetch that URL twice, confirm the bytes' `sha256` matches the original file and
      `Cache-Control` is the immutable one;
   e. list the object in the bucket (S3 client with the same credentials) and confirm one key,
      matching size;
   f. confirm `/media/clubs/<name>` is no longer served for the new upload.
4. Then flip `Storage__Provider=disk`, redeploy, upload a second logo, confirm it lands on the
   volume and the route serves it - the rollback is proven before it is needed, not after.
5. Flip back to `r2` and leave staging there.
6. Record the run ids and the two hashes in `docs/phases/PHASE-E-VERIFICATION.md`, and update
   `docs/PROJECT-STATE.md` on staging in plain language.

One honest wrinkle: a logo stored while on disk has a relative URL, and a logo stored on R2 has an
absolute one. Both keep working when the provider flips, because R2 objects are not deleted on
rollback and the disk route still serves its own files. Mixed rows are expected during the switch
and are not a bug.

---

## 8. Cost and time

- Storage: about 2 cents a month at the year-one shape in the proposal; the staging bucket holds
  kilobytes today.
- Code: one new class, one new property, three small edits, tests. It is a day of work including
  the CI round trips, and it does not touch a screen.

---

## 9. What I need to close it

- Approval to start (Emad).
- The vault entry filled (Access Key ID, Secret Access Key).
- In chat: the account id, and the staging public base URL.
