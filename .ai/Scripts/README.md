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

R2 bucket `kallah`: upload `build/R2_Upload/app-updates/kallah-pos/android/releases/kallah-pos-v1.0.0-b2.apk` first, then `android/latest.json` under its matching R2 path. ADB is found from Android Studio SDK automatically.

## Windows — Visual Studio Desktop C++ + Windows SDK + Flutter

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".ai\Scripts\Build_Windows_R2.ps1"
```

Builds Windows Release and packages the **complete EXE + DLLs + data** as `build/R2_Upload/app-updates/kallah-pos/windows/releases/kallah-pos-windows-v1.0.0-b2.zip`. Upload the ZIP to R2 bucket `kallah` manually. The `windows/release-info.json` generated locally is informational, **not** an auto-update manifest. Unzip the ZIP on Windows and run `app_kallah_pos.exe`; it is **not** a Windows installer.

**Notes:** The Android script may use debug signing unless `KALLAH_RELEASE_*` credentials are configured; it is then test-only. The Windows EXE is **not code-signed**, so SmartScreen may warn. Windows SQLCipher builds can require Visual Studio ATL (`atlstr.h`); run `flutter doctor -v` if compilation fails. Neither script uploads files itself. The first native build can be slow; both print stage durations.

**Version:** `pubspec.yaml` is currently `1.0.0+2` (displayed as **1.0**). Increment the `+build` number for future releases.
