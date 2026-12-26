# dynamic_app_icon_changer

A Flutter plugin for changing app icons dynamically at runtime on **all 6 platforms** — Android, iOS, macOS, Windows, Linux, and Web — with built-in state recovery that works seamlessly alongside third-party SDKs.

## Features

- Switch app icons at runtime on **all platforms**
- **Scheduled icon changes** with automatic reset (e.g., holiday icons)
- **Relaunch support** — optionally restart the app after icon switch (Android)
- Built-in state recovery on boot, app update, and engine attach (Android)
- Optional Protected Components API to restore component states changed by other code
- OEM blacklist support to skip problematic Android devices
- Badge number support (iOS + macOS dock badge + web title badge)
- **Boxed console logs** you can turn on with one line, or forward to your own logger
- Zero manual recovery code needed in consuming apps

## Platform Support

| Feature                | Android | iOS       | macOS      | Windows   | Linux     | Web       |
|------------------------|---------|-----------|------------|-----------|-----------|-----------|
| Alternate icon switch  | API 24+ | iOS 15+   | 12+        | Win 10+   | GTK 3+    | All       |
| Get current icon name  | API 24+ | iOS 15+   | 12+        | Win 10+   | GTK 3+    | All       |
| Scheduled icon change  | API 24+ | iOS 15+   | 12+        | Win 10+   | GTK 3+    | All       |
| Relaunch after switch  | API 24+ | --        | --         | --        | --        | --        |
| Protected components   | API 24+ | --        | --         | --        | --        | --        |
| OEM blacklist          | API 24+ | --        | --         | --        | --        | --        |
| Badge number           | --      | iOS 15+   | 12+        | --        | --        | Title     |

> **How icons work per platform:**
> - **Android**: Enables/disables `<activity-alias>` entries — changes the launcher icon permanently.
> - **iOS**: Uses `UIApplication.setAlternateIconName` — changes the home screen icon permanently.
> - **macOS**: Sets `NSApplication.applicationIconImage` — changes the Dock icon. Persists via UserDefaults and re-applies on launch.
> - **Windows**: Uses `WM_SETICON` to change the window/taskbar icon. Icons loaded from `assets/icons/` in the Flutter assets directory.
> - **Linux**: Uses `gtk_window_set_icon` to change the window icon. Icons loaded from `assets/icons/` in the Flutter assets directory.
> - **Web**: Dynamically changes the `<link rel="icon">` favicon. Icons served from `web/icons/`.
>
> Desktop and web icon changes are **session-scoped** (revert on app restart) but the plugin persists the choice and re-applies it on next launch.

## Installation

Add this to your `pubspec.yaml`:

```yaml
dependencies:
  dynamic_app_icon_changer: ^1.0.0
```

Then run:

```bash
flutter pub get
```

### Upgrading from 0.0.x

Apps on `^0.0.x` stay on their current version until you change the constraint to `^1.0.0`. Method names and parameters are unchanged, and saved icons and schedules use the same storage keys.

1. **Check your minimum versions:** Flutter 3.35.6, Dart 3.9, iOS 15 and macOS 12.
2. **Update error handling:** catch `DynamicIconException` instead of `PlatformException`. Every method now throws it, including the badge and getter calls.
3. **Update your Android manifest (recommended):** set each alias's `android:targetActivity` to `com.srkstudios.dynamic_app_icon_changer.IconEntryActivity`. See [Manifest Rules](#manifest-rules).
4. **Remove direct uses of `MethodChannelDynamicAppIconChanger`:** the class no longer exists.

---

## Android Setup

On Android, dynamic icon switching works by enabling/disabling `<activity-alias>` entries declared in `AndroidManifest.xml`. Each alias represents one icon variant.

### Step 1: Add icon drawables

Place your icon PNG files in the appropriate `mipmap-*` density directories:

```
android/app/src/main/res/
  mipmap-hdpi/
    ic_launcher.png            (default icon, already exists)
    ic_launcher_blue.png
    ic_launcher_green.png
  mipmap-xhdpi/   (same set)
  mipmap-xxhdpi/  (same set)
  mipmap-xxxhdpi/ (same set)
```

### Step 2: Update AndroidManifest.xml

> **Critical:** `MainActivity` must **NOT** have a `LAUNCHER` intent-filter. The launcher entry is handled entirely through `<activity-alias>` entries. This ensures `MainActivity` always remains enabled, preventing the _"Activity class does not exist"_ error.

```xml
<application ...>

    <!--
      MainActivity: NO LAUNCHER intent-filter.
      Always enabled so Flutter/adb can start it directly.
    -->
    <activity
        android:name=".MainActivity"
        android:exported="true"
        android:launchMode="singleTop"
        android:theme="@style/LaunchTheme"
        android:configChanges="orientation|keyboardHidden|keyboard|screenSize|smallestScreenSize|locale|layoutDirection|fontScale|screenLayout|density|uiMode"
        android:hardwareAccelerated="true"
        android:windowSoftInputMode="adjustResize">
        <meta-data
            android:name="io.flutter.embedding.android.NormalTheme"
            android:resource="@style/NormalTheme" />
    </activity>

    <!--
      DEFAULT icon alias: android:enabled="true"
      The plugin identifies this as the default because enabled="true".
    -->
    <activity-alias
        android:name=".DefaultIcon"
        android:enabled="true"
        android:exported="true"
        android:icon="@mipmap/ic_launcher"
        android:label="My App"
        android:targetActivity="com.srkstudios.dynamic_app_icon_changer.IconEntryActivity">
        <intent-filter>
            <action android:name="android.intent.action.MAIN"/>
            <category android:name="android.intent.category.LAUNCHER"/>
        </intent-filter>
    </activity-alias>

    <!--
      ALTERNATE icon aliases: android:enabled="false"
      Add one block per alternate icon.
    -->
    <activity-alias
        android:name=".IconBlue"
        android:enabled="false"
        android:exported="true"
        android:icon="@mipmap/ic_launcher_blue"
        android:label="My App"
        android:targetActivity="com.srkstudios.dynamic_app_icon_changer.IconEntryActivity">
        <intent-filter>
            <action android:name="android.intent.action.MAIN"/>
            <category android:name="android.intent.category.LAUNCHER"/>
        </intent-filter>
    </activity-alias>

    <activity-alias
        android:name=".IconGreen"
        android:enabled="false"
        android:exported="true"
        android:icon="@mipmap/ic_launcher_green"
        android:label="My App"
        android:targetActivity="com.srkstudios.dynamic_app_icon_changer.IconEntryActivity">
        <intent-filter>
            <action android:name="android.intent.action.MAIN"/>
            <category android:name="android.intent.category.LAUNCHER"/>
        </intent-filter>
    </activity-alias>

</application>
```

### Manifest Rules

Follow these rules:

| Rule | What breaks if you skip it |
|------|---------------------------|
| `MainActivity` has **no** `LAUNCHER` intent-filter | `flutter run` / `adb am start .MainActivity` fails after any icon switch, and a second icon stays in the launcher |
| Each alias targets the plugin's `IconEntryActivity` | Icons still switch, but Android closes the app's open screens when the icon changes |
| Default alias has `android:enabled="true"` | Plugin can't identify or restore the default icon |
| All other aliases have `android:enabled="false"` | Multiple launcher icons appear simultaneously |

> **Why `IconEntryActivity`?**
>
> Android closes an app's screens when the alias that opened them is disabled. `IconEntryActivity` is a screen-less activity inside the plugin that opens `MainActivity` by its own name, so the running app does not depend on any alias. You don't need to declare it, and `MainActivity`'s `launchMode` does not need to change.

#### Finding `MainActivity`

The plugin picks the activity that has Flutter's `NormalTheme` meta-data, or else the one named `MainActivity`. If neither rule matches exactly one activity, name it inside `<application>`:

```xml
<meta-data
    android:name="com.srkstudios.dynamic_app_icon_changer.MAIN_ACTIVITY"
    android:value="com.example.app.MainActivity" />
```

A value starting with a dot is resolved against the application ID, so use the full class name if your application ID differs from your code's package.

### Matching the splash screen (Android 12+)

This is optional. Without it, the splash screen keeps the app's normal icon. The Recents screen follows the chosen icon automatically.

1. Add a style for each alternate icon in `res/values-v31/styles.xml`:

```xml
<style name="SplashBlue" parent="LaunchTheme">
    <item name="android:windowSplashScreenAnimatedIcon">@drawable/splash_blue</item>
</style>
```

2. Add `res/drawable/splash_blue.xml`. Android crops the splash icon to a circle, so the padding keeps the whole icon visible:

```xml
<inset xmlns:android="http://schemas.android.com/apk/res/android"
    android:drawable="@mipmap/ic_launcher_blue"
    android:inset="25%" />
```

3. Name the style on the alias:

```xml
<activity-alias android:name=".IconBlue" ...>
    <meta-data
        android:name="com.srkstudios.dynamic_app_icon_changer.SPLASH_THEME"
        android:resource="@style/SplashBlue" />
    <!-- intent-filter as above -->
</activity-alias>
```

The default alias needs none.

> **Known limit:** if Android closed the app in the background and it is still in Recents, reopening it can show the previous splash icon. The splash is right again the next time the app starts after being swiped away.

---

## iOS Setup

On iOS, dynamic icon switching uses `UIApplication.setAlternateIconName` (iOS 15+  ).

### Step 1: Add icon files

Place your alternate icon PNG files in the Runner directory (or a subfolder):

- `IconBlue@2x.png` (120x120)
- `IconBlue@3x.png` (180x180)
- `IconGreen@2x.png` (120x120)
- `IconGreen@3x.png` (180x180)

### Step 2: Configure Info.plist

In `ios/Runner/Info.plist`, add the `CFBundleIcons` dictionary:

```xml
<key>CFBundleIcons</key>
<dict>
    <key>CFBundleAlternateIcons</key>
    <dict>
        <key>IconBlue</key>
        <dict>
            <key>CFBundleIconFiles</key>
            <array>
                <string>IconBlue</string>
            </array>
            <key>UIPrerenderedIcon</key>
            <false/>
        </dict>
        <key>IconGreen</key>
        <dict>
            <key>CFBundleIconFiles</key>
            <array>
                <string>IconGreen</string>
            </array>
            <key>UIPrerenderedIcon</key>
            <false/>
        </dict>
    </dict>
</dict>
```

### Step 3: Include files in Xcode

1. Open `ios/Runner.xcworkspace` in Xcode
2. Right-click the Runner folder > "Add Files to Runner..."
3. Select your icon PNG files (check "Copy items if needed")
4. Verify they appear in **Build Phases > Copy Bundle Resources**

---

## macOS Setup

macOS uses `NSApplication.applicationIconImage` to change the Dock icon at runtime.

### Option A: Asset Catalog (recommended)

1. Open `macos/Runner.xcworkspace` in Xcode
2. In `Assets.xcassets`, create new Image Sets named `IconBlue`, `IconGreen`, etc.
3. Add the icon images to each set

### Option B: Loose files

Place PNG or ICNS files directly in `macos/Runner/`:
- `IconBlue.png`
- `IconGreen.icns`

The plugin searches for the icon by name using `NSImage(named:)` and falls back to loading from the app bundle and Flutter assets.

---

## Windows / Linux Setup

On Windows and Linux, the plugin changes the **window icon** (taskbar/title bar) at runtime.

### Step 1: Add icon files to Flutter assets

Place your icon files in your project's assets directory:

```
assets/
  icons/
    IconBlue.ico       (Windows: .ico preferred)
    IconBlue.png       (Linux: .png preferred)
    IconGreen.ico
    IconGreen.png
```

### Step 2: Register assets in pubspec.yaml

```yaml
flutter:
  assets:
    - assets/icons/
```

The plugin resolves icons from `<exe_dir>/data/flutter_assets/assets/icons/<iconName>`.

---

## Web Setup

On the web, the plugin changes the **favicon** dynamically.

### Step 1: Add icon files

Place your icon PNG files in the `web/icons/` directory:

```
web/
  icons/
    IconBlue.png
    IconGreen.png
  favicon.png          (default favicon)
```

### Step 2: Ensure default favicon exists

The plugin resets to `favicon.png` when reverting to the default icon. Make sure this file exists in your `web/` directory.

---

## Usage

### Import

```dart
import 'package:dynamic_app_icon_changer/dynamic_app_icon_changer.dart';
```

### Check support

```dart
final isSupported = await DynamicAppIconChanger.supportsAlternateIcons;
```

### Get current icon

```dart
final iconName = await DynamicAppIconChanger.alternateIconName;
// Returns null when the default icon is active.
```

### Switch icon

```dart
// Switch to an alternate icon
await DynamicAppIconChanger.setAlternateIconName('IconBlue');

// Restore the default icon
await DynamicAppIconChanger.setAlternateIconName(null);
```

### Relaunch after icon switch (Android only)

Pass `relaunch: true` to restart the app's `MainActivity` right after the icon changes:

```dart
await DynamicAppIconChanger.setAlternateIconName(
  'IconBlue',
  relaunch: true, // MainActivity restarts immediately
);
```

> **Note:** `MainActivity` is restarted immediately in a fresh task. If other screens are open in the same task, the relaunch is skipped to keep them open; the icon still changes. Each alias must target `IconEntryActivity` (see [Manifest Rules](#manifest-rules)); otherwise Android can close the app instead of restarting it. On iOS this parameter is ignored.

### OEM blacklist (Android only)

Silently skip icon changes on devices known to have issues:

```dart
await DynamicAppIconChanger.setAlternateIconName(
  'IconBlue',
  blacklistedBrands: ['Samsung', 'Xiaomi'],
);
```

### Badge number (iOS only)

```dart
await DynamicAppIconChanger.setBadgeNumber(5);
await DynamicAppIconChanger.setBadgeNumber(0); // clear
final badge = await DynamicAppIconChanger.badgeNumber;
```

> **Note:** On iOS the badge is only visible when the user has granted
> notification permission with the badge option (e.g. via
> `UNUserNotificationCenter.requestAuthorization` or a plugin such as
> `firebase_messaging` / `flutter_local_notifications`). Without it, the
> call silently does nothing.

---

## Scheduled Icon Changes

Schedule an icon to be active during a specific time window, then automatically reset to the default icon when the window ends. Perfect for seasonal/holiday icons, events, or time-limited promotions.

### Schedule an icon

```dart
// Christmas icon: Dec 20 to Dec 26
await DynamicAppIconChanger.scheduleAlternateIcon(
  'IconChristmas',
  startAt: DateTime(2026, 12, 20),
  endAt: DateTime(2026, 12, 26, 23, 59, 59),
);

// Start immediately, reset after 24 hours
await DynamicAppIconChanger.scheduleAlternateIcon(
  'IconPromo',
  endAt: DateTime.now().add(Duration(hours: 24)),
);
```

| Parameter | Required | Description |
|-----------|----------|-------------|
| `iconName` | Yes | The alias name to activate |
| `endAt` | Yes | When to reset back to the default icon |
| `startAt` | No | When to activate the icon. If `null` or in the past, activates immediately |
| `blacklistedBrands` | No | Same as `setAlternateIconName` |

### Check active schedule

```dart
final schedule = await DynamicAppIconChanger.activeSchedule;
if (schedule != null) {
  print('Icon: ${schedule.iconName}');
  print('Active: ${schedule.isActive}');
  print('Ends: ${schedule.endAt}');
}
```

### Cancel a schedule

```dart
// Cancel and reset to default
await DynamicAppIconChanger.cancelScheduledIcon();

// Cancel but keep the current icon
await DynamicAppIconChanger.cancelScheduledIcon(resetToDefault: false);
```

### How scheduling works

| Platform | Mechanism | Reliability |
|----------|-----------|-------------|
| **Android** | `AlarmManager` with `setExactAndAllowWhileIdle` | Fires in background even if app is killed. Alarms are re-registered on reboot via `BOOT_COMPLETED` receiver. |
| **iOS** | `UserDefaults` + `willEnterForegroundNotification` | Schedule is checked every time the app enters the foreground. If the app isn't opened after `endAt`, the reset happens on the next launch. |
| **macOS / Windows / Linux** | Local prefs + startup/activation checks | Transitions apply at launch (and on macOS whenever the app becomes active). |
| **Web** | `localStorage` + in-page timers | Transitions within the current session fire via timers; otherwise they apply on the next page load. |

> **Android 12+ exact alarms:** the plugin declares
> `android.permission.SCHEDULE_EXACT_ALARM` so scheduled changes fire at the
> exact time. On Android 12–12L it is granted automatically. On Android 13+
> the user may need to enable **"Alarms & reminders"** for your app in system
> settings — without it, the plugin falls back to inexact alarms, which Doze
> can delay. You can prompt the user with
> `ACTION_REQUEST_SCHEDULE_EXACT_ALARM` if exact timing matters to you.
>
> **Force-stop caveat:** if the user force-stops the app, Android cancels its
> alarms. The schedule is then reconciled the next time the app is launched.

**Schedule lifecycle:**
1. `scheduleAlternateIcon()` is called
2. If `startAt` is now/past → icon changes immediately. If future → alarm is set.
3. `AlarmManager` fires `ACTION_SCHEDULE_START` → icon changes (Android)
4. `AlarmManager` fires `ACTION_SCHEDULE_END` → icon resets to default
5. On reboot → `IconStateRecoveryReceiver` re-registers alarms and checks for expired schedules
6. On app update → recovery runs (debug builds also re-enable the default alias for `flutter run`)

Only one schedule can be active at a time. Calling `scheduleAlternateIcon()` again replaces any existing schedule.

---

## Protected Components (Android)

The plugin only changes the app's own icon aliases (and keeps `MainActivity` enabled), so registering protected components is optional. It is only useful when something else changes the enabled state of a component, such as a third-party SDK or a leftover alias from a previous build.

### Usage

Register the components and the plugin restores them to the states you choose:

```dart
await DynamicAppIconChanger.registerProtectedComponents([
  // Keep MoEngage PushTracker always enabled
  const ProtectedComponent(
    className: 'com.moengage.pushbase.activities.PushTracker',
    desiredState: ComponentState.enabled,
  ),
  // Keep a legacy alias always disabled
  const ProtectedComponent(
    className: '.momTurnsOne',
    desiredState: ComponentState.disabled,
  ),
]);
```

Call this once at app startup (e.g., in your `main()` or root widget's `initState`). The plugin persists the configuration and enforces it:

| Trigger | What happens |
|---------|-------------|
| Every icon switch | Protected components are restored immediately after alias toggle |
| Device reboot | `IconStateRecoveryReceiver` restores all states (auto-registered via manifest merger) |
| App update | Same receiver triggers on `MY_PACKAGE_REPLACED` (debug builds also re-enable the default alias) |
| Flutter engine attach | Recovery runs as a safety net on every app launch |

### ComponentState values

| Value | Effect |
|-------|--------|
| `ComponentState.enabled` | Explicitly enable the component |
| `ComponentState.disabled` | Explicitly disable the component |
| `ComponentState.defaultState` | Respect the manifest's declared value |

This is **Android-only** — all other platforms ignore this call.

---

## How Recovery Works

The plugin includes a multi-layered recovery system that runs automatically:

1. **After every icon switch** — re-enables `MainActivity`, restores protected components
2. **On Flutter engine attach** — runs a full state reconciliation from persisted SharedPreferences, checks active schedules
3. **On `BOOT_COMPLETED`** — `IconStateRecoveryReceiver` restores alias states + protected components, re-registers schedule alarms (lost on reboot), checks for expired schedules
4. **On `MY_PACKAGE_REPLACED`** — same receiver handles app updates. If the update removed or renamed the icon in use, the default icon is restored. In debug builds only, it also re-enables the default alias so `flutter run` works (see [Troubleshooting](#troubleshooting))

The recovery receiver has **zero Flutter dependencies** and runs before the Flutter engine starts. No manual manifest changes or receiver registration needed in consuming apps.

---

## Error Handling

The plugin throws `DynamicIconException` on failures:

```dart
try {
  await DynamicAppIconChanger.setAlternateIconName('IconBlue');
} on DynamicIconException catch (e) {
  print('Error: ${e.message}');  // Human-readable message
  print('Code: ${e.code}');      // Machine-readable code (e.g., ICON_NOT_FOUND)
}
```

### Error codes

| Code | Meaning |
|------|---------|
| `NO_ALIASES_FOUND` | No `<activity-alias>` entries with `MAIN+LAUNCHER` in manifest |
| `ICON_NOT_FOUND` | The requested alias name doesn't exist in the manifest |
| `ICON_CHANGE_FAILED` | An exception occurred during the component state change |
| `INVALID_ARGUMENTS` | Invalid arguments passed to a method |
| `INVALID_SCHEDULE` | `endAt` is in the past, or `endAt` is before `startAt` |
| `SCHEDULE_FAILED` | An exception occurred while setting up the schedule |
| `CANCEL_SCHEDULE_FAILED` | An exception occurred while cancelling the schedule |
| `GET_SCHEDULE_FAILED` | Reading the persisted schedule failed (Android) |
| `REGISTER_COMPONENTS_FAILED` | Saving protected components failed (Android) |
| `UNAVAILABLE` | Desktop: the plugin is not attached to a window yet |
| `UNSUPPORTED_PLATFORM` | No implementation is registered for this platform |

Every method throws `DynamicIconException` (never a raw `PlatformException` or
JNI exception); `details` carries extra native information when available.

---

## Logs

Logs are off by default. Turn them on before `runApp`:

```dart
DynamicAppIconChanger.onLog = DynamicIconLogs.boxed;
```

```
┌─ Dynamic App Icon ─────────────────────────────────── INFO
│ ✅ Icon changed
│ Default → IconBlue
│ Android · 23:04:18
└───────────────────────────────────────────────────────────

┌─ Dynamic App Icon ────────────────────────────────── ERROR
│ ❌ Icon change failed
│ ICON_NOT_FOUND
│ No activity-alias named 'IconPink' was found.
│ 🔧 Fix: declare it as an <activity-alias> in
│ AndroidManifest.xml
│ Android · 23:04:18
└───────────────────────────────────────────────────────────
```

Boxes are coloured by level on Android, Windows and Linux: green for info, yellow for warnings, red for errors. iOS, macOS and web are plain, because their consoles often show colour codes as text. Use `DynamicIconLogs.plain` to turn colour off everywhere, which is useful if Logcat shows the codes.

To log only while developing, use `if (kDebugMode)`. To use another logger, pass your own function:

```dart
DynamicAppIconChanger.onLog = (entry) => myLogger.log(entry.toString());
```

Each `DynamicIconLog` has a `level`, `title`, `message`, `code`, `fix`, `platform` and `time`. Logs cover the calls your app makes. Work done by native code on its own, such as a scheduled change while the app is closed, only appears in the system log (Logcat or Console).

---

## Troubleshooting

### iOS release build: `Failed to lookup symbol 'dai_free'`

With Swift Package Manager or static CocoaPods linking, the plugin's C
functions live in your app binary and Dart finds them with `dlsym`. If Xcode
strips all symbols from release builds, set **Runner → Build Settings → Strip
Style** to **Non-Global Symbols**.

### "Activity class does not exist" when running `flutter run`

After switching icons, `flutter run` fails with:
```
Error: Activity class {com.example.app/com.example.app.MainActivity} does not exist.
```

**Fix:** `MainActivity` must have **no LAUNCHER intent-filter** and must never be disabled. Follow the manifest setup above. In debug builds only, the plugin re-enables the default alias on `MY_PACKAGE_REPLACED` (triggered by every `flutter run` install) to prevent this error. After an icon switch, `flutter run --release` or `--profile` may fail to open the app; in that case, tap its icon.

If you're already in this state, re-enable it manually:

```bash
adb shell pm enable com.your.package/.MainActivity
```

### Two app icons appear (Android)

- `MainActivity` still has a `LAUNCHER` intent-filter.
- More than one alias has `android:enabled="true"`.
- Version 0.0.x showed both icons after an app update until the app was opened (fixed in 1.0.0).

### The app closes when the icon changes (Android)

**Fix:** set each alias's `android:targetActivity` to `com.srkstudios.dynamic_app_icon_changer.IconEntryActivity`. See [Manifest Rules](#manifest-rules).

### Icon doesn't change on Android

1. Verify default alias has `enabled="true"`, alternates have `enabled="false"`
2. Ensure `MainActivity` has no LAUNCHER intent-filter
3. Ensure the alias `android:name` (without the dot) matches what you pass to `setAlternateIconName()`
4. Some launchers cache aggressively — try restarting the launcher or rebooting

### Icon doesn't change on iOS

1. Confirm icon files are listed in `Info.plist` under `CFBundleIcons > CFBundleAlternateIcons`
2. Ensure PNG files are included in Xcode's **Copy Bundle Resources**
3. The icon name must exactly match the string passed to `setAlternateIconName()`

### Scheduled icon didn't reset on iOS

The iOS schedule check runs on foreground entry. If the app isn't opened after the `endAt` time, the reset happens on the next launch. Background execution is not guaranteed on iOS.

### Notifications stop working after icon switch (Android)

The plugin does not change third-party components. If something else in your app disables one (for example MoEngage PushTracker), `registerProtectedComponents()` can restore it. See [Protected Components](#protected-components-android).

---

## Notes and Caveats

- **iOS system alert:** iOS always shows a confirmation dialog when changing icons. This cannot be suppressed.
- **Android launcher delay:** The launcher may take a few seconds to reflect the new icon.
- **Pre-bundled icons only:** You cannot download and set arbitrary icons at runtime. All icons must be included in the app bundle at build time.
- **Android OEM quirks:** Some OEM launchers may not reflect the change correctly. Use `blacklistedBrands` to skip problematic devices.
- **Badge numbers:** Only supported on iOS. On Android, `setBadgeNumber` is a no-op and `badgeNumber` always returns 0.
- **BOOT_COMPLETED permission:** The plugin's manifest declares `RECEIVE_BOOT_COMPLETED` for the recovery receiver. This merges automatically into your app.
- **Exact alarm permission (Android 12+):** For precise schedule timing, the app should have the `SCHEDULE_EXACT_ALARM` permission. If not granted, the plugin falls back to inexact alarms which may have a few minutes of delay.
- **One schedule at a time:** Calling `scheduleAlternateIcon()` replaces any existing schedule.

---

## License

See [LICENSE](LICENSE) for details.
