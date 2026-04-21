# WakeScan Pro

A production-grade Flutter alarm app that **forces the user to scan a QR or barcode** to stop the alarm. Inspired by Alarmy, but the QR/barcode value is supplied by the user (no in-app generation) — printed or stuck somewhere physically far from the bed.

> Android is the primary target with full lock-screen, full-screen-intent, foreground-service and exact-alarm support. iOS uses local notifications as a best-effort fallback (see *iOS Limitations*).

---

## Features

- **Scan-to-dismiss**: any physical QR / barcode (shampoo bottle, book, printed sticker) becomes the dismiss code. The alarm only stops when the scanner sees the same code.
- **Bounded snooze**: configurable snooze length (1–30 min) and maximum count (0–10) per alarm. The ring screen exposes a snooze button that silences the current ring, re-schedules, and tracks remaining uses until the limit is hit.
- **Lock-screen ring**: Android full-screen-intent + foreground service keeps the alarm ringing over the lock screen even when the app is killed.
- **Boot recovery**: all enabled alarms are restored automatically after reboot.
- **Repeat modes**: one-off, daily, or custom weekday set.
- **Obfuscated storage**: the target scan code is XOR-obfuscated and kept in secure storage; raw values are never logged.

---

## Architecture

Feature-first **Clean Architecture** with three layers per feature:

```
lib/
├── main.dart                 // bootstraps Hive, services, ProviderScope
├── app.dart                  // MaterialApp.router + theme
├── core/
│   ├── constants/            // app constants, colors
│   ├── theme/                // M3 theme
│   ├── router/               // go_router config
│   ├── services/             // platform channel, storage, notifications
│   └── utils/                // logger, time, obfuscation
└── features/
    ├── onboarding/
    ├── permissions/
    ├── alarm/
    │   ├── domain/           // entities + repository contracts
    │   ├── data/             // Hive models + repository impl
    │   └── presentation/     // screens, widgets, riverpod controllers
    ├── scanner/
    └── settings/
```

State management: **Riverpod** (`flutter_riverpod`).
Storage: **Hive** for alarms, **flutter_secure_storage** for the obfuscated scan code.
Scanner: **mobile_scanner** (MLKit-backed).
Routing: **go_router**.

---

## Android native bridge

Located in `android/app/src/main/kotlin/com/wakescan/pro/`:

| File | Responsibility |
|---|---|
| `MainActivity.kt`            | Method/event channel handler, configures show-when-locked. |
| `AlarmScheduler.kt`          | `setAlarmClock` / `setExactAndAllowWhileIdle`, persistence for boot recovery. |
| `AlarmReceiver.kt`           | BroadcastReceiver that boots the foreground service when an alarm fires. |
| `AlarmForegroundService.kt`  | Plays alarm sound, vibrates, holds wake-lock, posts full-screen-intent notification, launches `FullScreenAlarmActivity`. |
| `FullScreenAlarmActivity.kt` | Lock-screen trampoline that hands off to the Flutter ring screen. |
| `BootReceiver.kt`            | Restores all alarms on `BOOT_COMPLETED` / package replacement. |
| `OemAutostartHelper.kt`      | Best-effort opener for autostart pages on Xiaomi / Vivo / Oppo / Realme / Huawei. |

The Flutter side talks to Kotlin via `MethodChannel('com.wakescan.pro/alarm')` and listens to `EventChannel('com.wakescan.pro/alarm_events')` for `TRIGGERED`, `STOPPED`, `BOOT_RESTORED`.

---

## Permissions handled

Declared in `AndroidManifest.xml`, requested at runtime via the onboarding & permissions screens:

- `CAMERA` (scanner)
- `POST_NOTIFICATIONS`
- `SCHEDULE_EXACT_ALARM` / `USE_EXACT_ALARM` (Android 12+)
- `FOREGROUND_SERVICE` + `FOREGROUND_SERVICE_SPECIAL_USE` (Android 14+) + `FOREGROUND_SERVICE_MEDIA_PLAYBACK`
- `WAKE_LOCK`, `DISABLE_KEYGUARD`, `TURN_SCREEN_ON`
- `RECEIVE_BOOT_COMPLETED`
- `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`
- `USE_FULL_SCREEN_INTENT` (Android 14+)
- `SYSTEM_ALERT_WINDOW`
- `VIBRATE`

The app never requests anything silently — every permission is presented inside the **PermissionsScreen** with a description and a "Required" badge.

---

## Setup

### 1. Toolchain

- Flutter `>= 3.19` stable
- Android Studio Hedgehog+ with **Android SDK 34**, **JDK 17**
- (iOS) Xcode 15+, CocoaPods

### 2. Configure Flutter SDK path

Create `android/local.properties`:

```
sdk.dir=/path/to/Android/Sdk
flutter.sdk=/path/to/flutter
flutter.versionCode=1
flutter.versionName=1.0.0
```

### 3. Install dependencies

```bash
flutter pub get
```

### 4. (Optional) Regenerate Hive adapters

The repo ships hand-written `*.g.dart` adapters so the project builds out of the box. If you change a Hive model, regenerate with:

```bash
dart run build_runner build --delete-conflicting-outputs
```

### 5. Drop in launcher icons

Replace `android/app/src/main/res/mipmap-*/ic_launcher.png` and the iOS `AppIcon` set with your own assets (or use `flutter_launcher_icons`).

### 6. Run on a real device (recommended)

```bash
flutter run -d <device-id>           # debug
flutter build apk --release          # release APK
flutter build appbundle              # Play Store bundle
```

> **Always test on a real device.** Emulators don't reliably reproduce Doze / battery-saver / lock-screen / boot behaviors.

---

## Testing checklist (real device)

| Scenario | Expected |
|---|---|
| Set an alarm 1 min ahead, lock the device, leave the app in foreground | Full-screen alarm fires over the lock screen, scan to dismiss works |
| Set an alarm 5 min ahead, swipe the app from recents (kill it) | Alarm still fires; notification + full-screen UI appears |
| Set an alarm, **reboot** the device, wait | After unlock, alarm is restored automatically (BootReceiver → AlarmScheduler.restoreAll) |
| Try to dismiss with hardware back / home / swipe | Blocked. Only a successful scan dismisses |
| Scan a wrong QR | Error toast, alarm continues |
| Scan the right QR | Alarm stops, screen routes back to dashboard |
| Tap snooze while ringing (max > 0) | Ring stops, alarm re-fires after `snoozeMinutes`, remaining-count decrements |
| Tap snooze after limit reached | Button shows "No snoozes left" and is disabled — only a scan dismisses |
| Set `Max snoozes` to 0 and let alarm ring | Snooze button is greyed out from the first ring — scan is the only path |
| Force-stop the app from system settings | Alarms won't fire until you open the app once. **Onboarding warns about this.** |
| Toggle "Ignore battery optimizations" off, set alarm > 30 min away on Xiaomi/Realme | Alarm may be killed — onboarding & settings prompt the user to disable battery optimization & autostart |

---

## iOS limitations (read this)

iOS does **not** allow third-party apps to:

- Override the lock screen with a custom UI
- Force the screen on at an exact time
- Play arbitrary audio while the app is terminated for unbounded duration

WakeScan therefore falls back on iOS to a **Time Sensitive local notification** (`UNNotificationInterruptionLevel.timeSensitive`) with a custom alarm sound. When the user taps the notification, the app opens the scanner. Use Critical Alerts (requires Apple entitlement) if you ship to the store and want full-volume override.

---

## Security & abuse prevention

- The stored target scan-code is XOR-obfuscated (`CodeObfuscator`) and kept in `flutter_secure_storage` (Keychain on iOS, EncryptedSharedPreferences on Android).
- The ring screen wraps everything in `PopScope(canPop: false)` and `FullScreenAlarmActivity` consumes back/home key events so the alarm can't be dismissed without a scan.
- Constant-time comparison (`CodeObfuscator.matches`) avoids leaking length info via timing.
- The raw scan value is **never** logged — only a `sha256` fingerprint prefix.

---

## Logging

`AppLogger` (logger package) emits coloured logs in debug. On Android, native code logs under tags `AlarmService`, `AlarmReceiver`, `AlarmScheduler`, `BootReceiver` — filter with `adb logcat | grep -E 'AlarmService|AlarmScheduler'`.

---

## Roadmap / known gaps

- [ ] Add `flutter_launcher_icons` config and ship a real icon set
- [ ] Drop a custom alarm sound at `assets/sounds/alarm.caf` (iOS) and `res/raw/alarm.mp3` (Android) for branded ringing
- [ ] Add unit tests for `AlarmController` (including snooze limit / reschedule paths) and `CodeObfuscator`
- [ ] Add an iOS Critical Alert entitlement once the Apple form is approved
- [ ] Scale snooze interval progressively (e.g. 5 → 3 → 1 min) as remaining uses shrink
