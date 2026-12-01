# KALLAH POS — Build & Direct R2 Publish Scripts

Run from the APP repository root on Windows, branch `v1.0.1`:

```powershell
git pull origin v1.0.1
```

## 1-Click Direct Publish to Mounted R2 Drive (`R:\`)

Double-click directly in Windows Explorer (requires `R:` bucket mount):

- **Android:** `.ai\Scripts\android-publish.bat`
  - Builds signed ARM64 APK + `latest.json`
  - Copies `.apk` to `R:\app-updates\kallah-pos\android\releases\` **first**, verifies SHA-256, then updates `R:\app-updates\kallah-pos\android\latest.json`
- **Windows:** `.ai\Scripts\windows-publish.bat`
  - Builds Windows Release (`KALLAH_POS.exe`), compiles single Inno Setup `.exe` + `latest.json`
  - Copies `.exe` to `R:\app-updates\kallah-pos\windows\releases\` **first**, verifies SHA-256, then updates `R:\app-updates\kallah-pos\windows\latest.json`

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
