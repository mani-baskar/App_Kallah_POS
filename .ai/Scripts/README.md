# KALLAH POS release builds

Build from the release branch that matches the destination.

| POS branch | Hosted API base | R2 bucket | License prefix |
| --- | --- | --- | --- |
| Dev_v02 | https://api.kallah.in/dev | kallah-dev | LD |
| Tst_v02 | https://api.kallah.in/tst | kallah-tst | LT |
| Prd_v02 | https://api.kallah.in/prd | kallah | LP |

On Windows, run one launcher at a time. Append --check to inspect the current channel and next version without changing files or uploading. Each publish increments the shared version. Close any app running directly from build/windows before a Windows build. PRD v02 is a future target and requires matching production signing for Android.

- Android combined DEV/TST APK or PRD ARM64 APK — `.\.ai\Scripts\android-publish.bat`
- Windows x64 installer — `.\.ai\Scripts\windows-publish.bat`

The launchers derive the R2 bucket from the current Git branch and compare it with the embedded app channel. The rclone remote is named `r2`. The same branch can use its scoped bucket under `R:\` when rclone is unavailable. Each platform writes the versioned artifact first, then its environment-marked `latest.json` under `app-updates/kallah-pos/android` or `app-updates/kallah-pos/windows`. Publishing bumps the higher local or remote version by default. The script restores the previous local version if the build or upload fails.

For local artifacts, omit `-PublishToR2`. Staged releases go under `build\R2_Upload\<bucket>\app-updates\kallah-pos\<platform>`.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".ai\Scripts\Build_Android_R2.ps1" -Target Phone
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".ai\Scripts\Build_Windows_R2.ps1"
~~~

The Android script also supports Emulator, Combined and PRD Play Store targets. `.\.ai\Scripts\android-publish.bat` automatically builds & publishes **Combined** (`android-arm64,android-x64`) on `Dev_v02` and `Tst_v02`, and **Phone** (`android-arm64`) on `Prd_v02`. Use `-InstallOnPhone` with Phone or Combined to install over USB. A PRD Android upgrade requires the same signing certificate as the installed app.

> **Mandatory ABI rule for DEV/TST R2 updates:** `DEV` (`kallah-dev`) and `TST` (`kallah-tst`) R2 Android releases MUST be `Combined` (`arm64-v8a` + `x86_64`) because both physical ARM64 phones and x86_64 Android Studio emulators receive the in-app R2 update notification. Publishing an ARM64-only (`-Target Phone`) APK to `kallah-dev` or `kallah-tst` causes an immediate `UnsatisfiedLinkError` (`libflutter.so` `EM_AARCH64 instead of EM_X86_64`) crash on x86_64 emulators after updating.

## Activation and local data

Enter the eight characters from the license body. The app supplies the branch prefix and sends uppercase `LD-XXXX-XXXX`, `LT-XXXX-XXXX`, or `LP-XXXX-XXXX`. A full key can also be pasted. A pasted historical LC license is still validated inside the selected environment. The device key keeps its DA format.

Each hosted channel uses its pinned Ed25519 public key. An explicit override uses `-LeasePublicKeyHex` or the matching `KALLAH_LEASE_PUBLIC_KEY_HEX_DEV`, `KALLAH_LEASE_PUBLIC_KEY_HEX_TST`, or `KALLAH_LEASE_PUBLIC_KEY_HEX_PRD` variable. Set it only when the matching server rotates its signing key.

DEV and TST install alongside PRD with separate app identities and local storage. Activate them as separate installations. PRD retains the original Android package, Windows installer ID, and PRD data paths. A saved session already bound to PRD at the older common URL is routed to `/prd` with its existing identity and database key.

Promote reviewed feature commits from DEV to TST, then to PRD. Keep the target branch's value in `lib/core/config/release_channel.dart` when promoting code.
