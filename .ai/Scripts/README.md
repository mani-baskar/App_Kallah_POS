# KALLAH POS — Build Scripts

Run these from the APP repository root on Windows, branch `v1.0.1`:

```powershell
git pull origin v1.0.1
```

## Android — Android Studio SDK + Flutter

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".ai\Scripts\Build_Android_R2.ps1"
```

Optional phone install (same package ID and signing certificate):

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".ai\Scripts\Build_Android_R2.ps1" -InstallOnPhone
```

R2 bucket `kallah`: upload `build/R2_Upload/app-updates/kallah-pos/android/releases/kallah-pos-v1.0.0-b3.apk` first, then `android/latest.json` under `app-updates/kallah-pos/android/latest.json`.

## Windows — Visual Studio Desktop C++ + Inno Setup 6 + Flutter

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".ai\Scripts\Build_Windows_R2.ps1"
```

Builds Windows Release (`KALLAH_POS.exe`), compiles the branded customer single installer via Inno Setup 6, and generates the Cloudflare R2 auto-update package at:
- `build/R2_Upload/app-updates/kallah-pos/windows/releases/kallah-pos-setup-v1.0.0-b3.exe`
- `build/R2_Upload/app-updates/kallah-pos/windows/latest.json`

R2 bucket `kallah`: upload the versioned `.exe` under `app-updates/kallah-pos/windows/releases/` **first**, then upload `latest.json` under `app-updates/kallah-pos/windows/latest.json`. Installed Windows POS apps automatically detect higher `version_code` releases, download with SHA-256 verification, apply silent in-place upgrades without UAC prompts or losing SQLCipher DB / device activation, and relaunch automatically.
