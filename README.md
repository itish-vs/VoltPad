# VoltPad 1.0.0

**Your phone. Your controller.**

Native Android Bluetooth Classic HID gamepad. Designed for Android TV / Google TV games with generic controller support. No companion TV app, Wi-Fi, Internet permission, analytics, advertising, external runtime libraries or root required. Original dark mint controller layout and adaptive launcher icon.

## Build on Windows
<img width="1285" height="582" alt="image" src="https://github.com/user-attachments/assets/eb076865-0d26-4af8-8a4d-a340f01ec1d8" />

Requirements (one-time):

* Android Studio with Android SDK Platform 36, Android SDK Build-Tools 35.0.0 and accepted Android SDK licences. Install Android SDK Command-line Tools (latest) if you want the script to install missing SDK packages.
* JDK 17 or 21 (Android Studio's bundled compatible JDK is fine). If your Studio bundles a newer unsupported JDK, explicitly point to JDK 17 or 21.
* Internet connection for first build: pinned Gradle 8.13, Android Gradle Plugin 8.13.2 and SDK dependencies. No separate Gradle installation required.

Extract project to a normal writable directory. Double-click `Build.bat` or run:

```powershell
powershell -ExecutionPolicy Bypass -File .\Build.ps1
```

Output: `out\VoltPad.apk` (debug-signed, installable). Script detects SDK and JDK, downloads and checksum-verifies Gradle, then builds APK. If tools are in custom paths:

```powershell
.\Build.ps1 -SdkPath 'C:\Android\Sdk' -JavaPath 'C:\Java\jdk-17'
```

If missing SDK licences, run SDK Manager in Android Studio or `sdkmanager.bat --licenses` from your SDK command-line tools. Script does not silently accept licences.

Copy APK to phone, open and allow installation from the chosen trusted file manager when prompted. Or use Android SDK Platform Tools with USB debugging enabled:

```powershell
adb install -r .\out\VoltPad.apk
```

For a source-only Java codec test (no Android SDK required):

```powershell
powershell -ExecutionPolicy Bypass -File .\Test.ps1
```

## Pair and play

1. Open VoltPad on Android 9 or later. Grant Nearby devices permission on Android 12+. Enable Bluetooth if requested. Wait for status **Ready**.
2. Tap **Devices** > **Make visible**; approve Android's discoverability dialog. Your phone will be visible temporarily (120 seconds requested). Leave VoltPad open. The TV may list your phone's Bluetooth name rather than VoltPad.
3. On Android TV, open **Settings > Remotes & Accessories > Pair accessory** (menu names vary). Select your phone and confirm matching pairing prompts on both devices. If TV is discoverable, alternatively use **Scan nearby** in VoltPad and select TV. Android 9–11 needs location permission and sometimes location enabled for scanning only.
4. When status reads **Connected**, start a controller-compatible game on TV. If pairing completes without HID connection, select TV in VoltPad's Devices list and tap it to connect.
5. Last successful TV address/name and haptics setting are saved locally. App attempts reconnection on fresh launch. Use **Reconnect** if disconnected, **Disconnect** to stop, or **Forget saved TV** to remove saved preference. Forget does not delete Android's system pairing; remove it in both devices' Bluetooth settings if necessary.

Use D-pad, two proportional sticks, face buttons (cross=A, circle=B, square=X, triangle=Y), L1/R1, L2/R2 (on/off trigger axes), L3/R3, Select and Start. Controls support multiple simultaneous touches. Stick movement includes radial deadzone. Buttons remain held until original finger lifts; stick and D-pad directions track drag. Haptics are local touch feedback, not game-driven rumble, and respect Android system haptic settings. Keep VoltPad visible; screen remains awake during use.

## Compatibility limits

* Android 9+ exposes `BluetoothHidDevice`, but some phone vendors disable this profile. No app can force unsupported firmware to act as a HID peripheral without additional privileged support.
* TV must accept Bluetooth Classic HID gamepads; some TVs accept only specific devices or pairing initiated from TV. Nearby scan is not guaranteed to discover non-discoverable TVs. Phone may appear under its normal Bluetooth name.
* Game needs native Android gamepad support; touch-only games and proprietary DualShock authentication are not supported. VoltPad presents generic HID, not Sony hardware. Button/axis mapping can vary by host; no guaranteed menu navigation. Triggers are digital touch input with 0/255 axis values. No game-controlled rumble, gyro or touchpad.
* Android may automatically unregister HID when VoltPad goes into background. Return to app and reconnect. Pairing dialogs can also interrupt registration; return to app, tap Reconnect and retry from TV. While HID peripheral is registered, Android may temporarily disable phone's HID host profile (connected keyboard/mouse). Exit VoltPad to restore normal behaviour.
* If phone/TV cannot pair, remove old bond on both, close other controller apps, turn Bluetooth off/on, open VoltPad, make visible, and pair from TV again. If unavailable persists, hardware/firmware restriction is likely.

## Release APK and Play bundle

Default build uses Android debug key, suitable for personal sideload/testing only. For publication, create a private release/upload keystore (once). Keep encrypted backups. Never distribute keys or passwords with project.

```powershell
keytool -genkeypair -v -keystore voltpad-release.jks -alias voltpad -keyalg RSA -keysize 2048 -validity 10000
```

Set the following environment variables for your PowerShell session. Use real passwords; avoid putting secrets in source control or shell history. Example uses secure prompts to avoid typing plaintext in commands (Gradle receives values via process environment).

```powershell
$env:VOLTPAD_KEYSTORE = (Resolve-Path .\voltpad-release.jks).Path
$env:VOLTPAD_KEY_ALIAS = 'voltpad'
$env:VOLTPAD_STORE_PASSWORD = [System.Net.NetworkCredential]::new('', (Read-Host 'Store password' -AsSecureString)).Password
$env:VOLTPAD_KEY_PASSWORD = [System.Net.NetworkCredential]::new('', (Read-Host 'Key password' -AsSecureString)).Password
try {
    .\Build.ps1 -Release -Bundle
} finally {
    Remove-Item Env:VOLTPAD_STORE_PASSWORD, Env:VOLTPAD_KEY_PASSWORD -ErrorAction SilentlyContinue
}
```

Outputs: `out\VoltPad-release.apk` and `out\VoltPad-release.aab`. Keep the signing identity stable for future updates; uninstall debug build before installing release signed with different key (local settings lost). Play Store publishing requires your own developer account, Play App Signing, privacy disclosures, listing and device testing. Check package name availability (`com.voltpad.controller`) and branding before submission, and update `versionCode` for every new release. Target SDK 36 is pinned; recheck Play requirements at submission time. No claim of Play approval or hardware certification.

## Implementation

* `MainActivity.java`: permissions, HID profile lifecycle, paired/nearby discovery, pairing, connection callbacks, local preferences, reconnect and haptics.
* `ControllerView.java`: native Canvas multitouch controls, held-button state, stick deadzone, direction tracking and neutral reset on focus loss. Landscape-first with proportional resizing.
* `PadReport.java`: HID descriptor and 9-byte report encoder, ID 1. Button bitfield (2 bytes), hat (1), four signed axis bytes, two unsigned trigger bytes. Uses Android CDD gamepad mappings.
* `tests/PadReportTest.java`: standalone test for button bit positions, report length/ID, combinations, axes, triggers and D-pad.
* `Build.ps1`, `Build.bat`: Windows packaging. `Test.ps1`: standalone test runner.

## Validation status

Standalone Java 17-compatible codec compiled and ran: 31 assertions passed. Full Android build, Windows PowerShell script, physical pairing, UI rendering and TV/game input have not been executed in the authoring environment (Android SDK and Windows unavailable). Treat this as a complete source project for first device validation, not a certified production binary.

Recommended device checks: clean install, permission denial and retry, Bluetooth disabled/enabled, unsupported HID profile, pairing and reconnection, combined left stick + face button, diagonal D-pad, both triggers, touch cancellation, app background/foreground, phone reboot and saved settings, disconnect and forget. On TV with developer access, `adb shell dumpsys input` can show recognized gamepad axes/buttons. Phone logs: `adb logcat -s VoltPad BluetoothHidDevice`.

## Privacy

App has no Internet permission and sends gamepad input only to connected Bluetooth host. Last successful device address/name and haptics setting remain in private preferences. Nearby discovery is performed only on request; discovered devices remain in memory. No user accounts, telemetry or cloud services. This describes app source, not Android OS Bluetooth behaviour.

## Technical references

- Android Bluetooth HID device API: https://developer.android.com/reference/android/bluetooth/BluetoothHidDevice
- Android gamepad mapping (CDD section 7.2.6.1): https://source.android.com/docs/compatibility/15/android-15-cdd
- AGP compatibility: https://developer.android.com/build/releases/agp-8-13-0-release-notes
- Gradle distribution checksums: https://gradle.org/release-checksums/
