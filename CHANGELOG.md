## 1.0.0

First stable release. From here on, breaking changes only come with a new major
version. The Dart methods you already call keep their names and parameters; see
[Upgrading from 0.0.x](README.md#upgrading-from-00x) for what to check.

* **Android – other screens and components are left alone**:
  * Only the app's own launcher aliases are toggled; aliases added by
    libraries (e.g. LeakCanary) are ignored, and the alias list is
    always read from the installed app.
  * New `IconEntryActivity`: point each alias at it so that changing the icon
    keeps the app open. Without it icons still switch, but Android closes the
    app's open screens. `MainActivity`'s `launchMode` does not need to change.
  * Optional `com.srkstudios.dynamic_app_icon_changer.MAIN_ACTIVITY` meta-data,
    needed only if the plugin cannot find your main activity.
  * `relaunch` restarts `MainActivity` immediately (the delayed launch was
    blocked by Android, so the app did not reopen), and is skipped when other
    screens are open.
* **Android – Recents** now shows the chosen icon.
* **Android – splash screen** (12+): optional `SPLASH_THEME` meta-data on an
  alias shows that icon on the splash screen too.
* **New – boxed logs**: set `DynamicAppIconChanger.onLog = DynamicIconLogs.boxed`
  to see each change and failure in the console, coloured by level, with a
  suggested fix for common errors. `DynamicIconLogs.plain` prints without
  colour. Off by default; pass your own function to use another logger.
* **No more platform channels.** Dart now calls native code directly:
  * **Android**: JNI via `package:jni` / `jni_flutter`, with bindings generated
    by `jnigen` (`tool/jnigen.dart`) for the new `DynamicIconBridge` Kotlin API.
    Native errors arrive as a typed `DynamicIconError` and keep their code.
  * **iOS / macOS**: `dart:ffi` into `@_cdecl` Swift functions. Both platforms
    now share one `darwin/` source (`sharedDarwinSource`), with Swift Package
    Manager and CocoaPods support.
  * **Windows / Linux**: `dart:ffi` into a C ABI (`src/dynamic_app_icon_changer_ffi.h`)
    implemented once in a shared C++ core (`src/desktop_icon_core.cc`).
  * **Web**: unchanged, `dart:js_interop` via `package:web`.
  * Each platform registers through `dartPluginClass`; web builds never import
    `dart:ffi` or `jni`.
* **Breaking – error handling**: every `DynamicAppIconChanger` method throws
  `DynamicIconException` with the native `code` (and `details` when present).
  Unregistered platforms report `UNSUPPORTED_PLATFORM`.
* **Breaking**: removed `MethodChannelDynamicAppIconChanger`
  (`dynamic_app_icon_changer_method_channel.dart`).
* **Breaking**: minimums raised to Flutter 3.35.6 / Dart 3.9 (required by
  `jni_flutter`), iOS 15, macOS 12. Developed on Flutter 3.50.0 (`.fvmrc`).
* Fixes:
  * Android: release builds no longer show two launcher icons after an app
    update. The default alias is now re-enabled on update in debug builds only.
  * Android: if an app update removes or renames the icon in use, the app goes
    back to the default icon instead of losing its launcher icon. A schedule for
    a removed icon is dropped.
  * Android: the new icon is turned on before the old one is turned off (in a
    single call on Android 13+), so an interrupted change always leaves an icon.
  * Windows: the icon is now set on the top-level window (it was sent to the
    Flutter child view, so the taskbar icon never changed), and a missing
    `.ico` reports `ICON_NOT_FOUND` instead of silently succeeding.
  * Windows: a saved icon is shown again after the app restarts (it was applied
    before the app's window was ready).
  * Linux: restored the GObject class typedefs the plugin header needs to
    compile; GTK calls are marshalled onto the main loop; a missing image
    reports `ICON_NOT_FOUND`.
  * iOS/macOS privacy manifest now declares the `UserDefaults` required-reason
    API (`CA92.1`).
* `ProtectedComponent` and `ScheduleInfo` are immutable value types with
  `==`/`hashCode`; `ScheduleInfo` gained `toMap()`.
* Android: the plugin applies the Kotlin Gradle plugin only when the app's
  Android Gradle Plugin (AGP) does not compile Kotlin itself, so it is set up
  for both AGP 8 and AGP 9 apps.
* Example app: Android toolchain on the Flutter 3.50 template versions
  (Gradle 9.5.0, AGP 9.3.1, Kotlin 2.4.20), desktop icon assets added.

## 0.0.4

* **Multi-platform support**: macOS (Dock icon), Windows (window/taskbar icon),
  Linux (window icon), and Web (favicon + title badge) implementations, all with
  schedule support.
  * Desktop/web state is persisted and re-applied on the next launch; desktop
    prefs are namespaced per executable so multiple apps using the plugin don't
    clobber each other.
  * Web schedules fire via in-page timers while the page stays open, and favicon
    paths resolve against the document base href so deep-linked routes work.
* Errors thrown by `setAlternateIconName` / `scheduleAlternateIcon` /
  `cancelScheduledIcon` now surface the platform error code via
  `DynamicIconException.code` (e.g. `ICON_NOT_FOUND`).
* Android: `getActiveSchedule` now reconciles expired schedules (e.g. after a
  force-stop cancelled the reset alarm), the plugin manifest declares
  `SCHEDULE_EXACT_ALARM` for exact scheduling on Android 12+, and
  `getAlternateIconName` reads the persisted state for deterministic results.
* iOS: badges are set via `UNUserNotificationCenter.setBadgeCount` on iOS 16+.
* Raised minimum SDK to Dart 3.3 / Flutter 3.19 (required by `package:web`).

## 0.0.3

* **Scheduled icon changes**: New `scheduleAlternateIcon()` API lets you set an
  icon with a start time and end time — the icon automatically resets to default
  when the schedule expires.
  * Android: Uses `AlarmManager` with `setExactAndAllowWhileIdle` for reliable
    background triggers. Schedules survive reboots (alarms are re-registered on
    `BOOT_COMPLETED`) and app updates.
  * iOS: Persists schedule in `UserDefaults` and checks on every foreground entry
    via `willEnterForegroundNotification`.
* **Schedule management**: Added `cancelScheduledIcon()` and `activeSchedule`
  getter to inspect or cancel running schedules.
* **Relaunch support** (Android-only): `setAlternateIconName()` now accepts an
  optional `relaunch` parameter. When `true`, the app is killed and relaunched
  via `AlarmManager` after ~500ms so the launcher immediately reflects the new icon.
* New `ScheduleInfo` model class for inspecting schedule state from Dart.
* New `ScheduledIconReceiver` broadcast receiver for handling `AlarmManager`
  callbacks on Android.
* Boot recovery now re-registers schedule alarms (lost on reboot) and checks for
  expired schedules.
* Plugin now implements `ActivityAware` on Android to support relaunch.
* Added 10 new integration tests covering schedule and relaunch features.

## 0.0.2

* Added MIT License and verified package publishing requirements.

## 0.0.1

* Initial release of `dynamic_app_icon_changer` (renamed from `dynamic_app_icon`).
* **Android**: Activity-alias + `PackageManager` based icon switching.
  * OEM blacklist support (`blacklistedBrands`).
  * Automatic state recovery on boot / app-update via `IconStateRecoveryReceiver`.
  * `MainActivity` safety-net: explicitly re-enabled after every alias toggle.
  * Protected Components API: register third-party components (e.g., push trackers)
    that should be restored to a specific enabled state after every icon change.
* **iOS**: `UIApplication.setAlternateIconName` based icon switching.
* Badge number support (`setBadgeNumber` / `getBadgeNumber`).
