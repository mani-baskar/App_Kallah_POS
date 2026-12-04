# KALLAH POS — Build & Direct R2 Publish Scripts

Run from the APP repository root on Windows, branch `v1.0.1`:

```powershell
git pull origin v1.0.1
```

## DEV and TST release channels

Pass `-Environment dev` or `-Environment tst` to either build script. DEV
publishes to `kallah-dev`, TST publishes to `kallah-tst`, and the existing
PRD flow uses `kallah`. Nonproduction publishing uses the configured
`r2` rclone remote and the selected bucket name. It verifies the uploaded
installer hash before publishing its environment-marked `latest.json`.

Set the matching Ed25519 **public** key variable
`KALLAH_LEASE_PUBLIC_KEY_HEX_DEV` or `KALLAH_LEASE_PUBLIC_KEY_HEX_TST`
before building a nonproduction release. Include both variables when the
same installer will be used to activate devices in both environments.

```powershell
powershell.exe -NoProfile -File ".ai\Scripts\Build_Android_R2.ps1" -Target Phone -Environment dev -PublishToR2
powershell.exe -NoProfile -File ".ai\Scripts\Build_Windows_R2.ps1" -Environment tst -PublishToR2
```

Omit `-PublishToR2` for local artifacts. Publish a DEV/TST build after
its matching API and device activation are available.

## 1-Click Direct Publish to Mounted R2 Drive (`R:\`)

Double-click directly in Windows Explorer (requires `R:` bucket mount):

- **Android:** `.ai\Scripts\android-publish.bat`
  - Auto-bumps version by **`+0.1`** and `+1` build number (comparing `pubspec.yaml` and existing `R:\app-updates\kallah-pos\android\latest.json`, e.g. `1.0 (b3)` -> `1.1 (b4)` -> `1.2 (b5)` ... -> `1.9` -> `2.0`), updates `pubspec.yaml` automatically, and rolls back `pubspec.yaml` if the build/upload fails.
  - Builds signed ARM64 APK + `latest.json`
  - Copies `.apk` to `R:\app-updates\kallah-pos\android\releases\` **first**, verifies SHA-256, then updates `R:\app-updates\kallah-pos\android\latest.json`
- **Windows:** `.ai\Scripts\windows-publish.bat`
  - Auto-bumps version by **`+0.1`** and `+1` build number (or reuses the just-bumped `pubspec.yaml` version if Android was just published for the same release so Android & Windows stay in sync; rolls back `pubspec.yaml` on failure).
  - Builds Windows Release (`KALLAH_POS.exe`), compiles single Inno Setup `.exe` + `latest.json`
  - Copies `.exe` to `R:\app-updates\kallah-pos\windows\releases\` **first**, verifies SHA-256, then updates `R:\app-updates\kallah-pos\windows\latest.json`

### Auto-Bump Flags (Optional)
- Default with `-PublishToR2`: auto-bumps **`+0.1`** (and `+1` build) if `pubspec.yaml <= R2 latest.json` or no R2 manifest exists.
- `-NoAutoBump`: keep exact `pubspec.yaml` version without bumping.
- `-ForceBump`: force another `+0.1` bump even if `pubspec.yaml` is already ahead of R2 `latest.json`.

## Manual / Advanced CLI Usage

### Android — Android Studio SDK + Flutter

```powershell
# Interactive menu (Phone / Emulator / Combined / PlayStore), local output only:
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".ai\Scripts\Build_Android_R2.ps1"

# Build Phone APK and publish directly to R:\app-updates\kallah-pos\android:
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".ai\Scripts\Build_Android_R2.ps1" -Target Phone -PublishToR2

# Optional phone install over USB (-r preserves local data):
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".ai\Scripts\Build_Android_R2.ps1" -Target Phone -InstallOnPhone
```

### Windows — Visual Studio Desktop C++ + Inno Setup 6 + Flutter

```powershell
# Local build only:
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".ai\Scripts\Build_Windows_R2.ps1"

# Build and publish directly to R:\app-updates\kallah-pos\windows:
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".ai\Scripts\Build_Windows_R2.ps1" -PublishToR2
```
