import 'package:flutter/services.dart';

import 'dynamic_app_icon_changer_platform_interface.dart';
import 'src/dynamic_icon_exception.dart';
import 'src/protected_component.dart';
import 'src/schedule_info.dart';

export 'src/dynamic_icon_exception.dart';
export 'src/protected_component.dart';
export 'src/schedule_info.dart';

/// Public API for changing app icons at runtime.
///
/// All methods are static and delegate to the registered platform
/// implementation ([DynamicAppIconChangerPlatform]). Every failure is
/// surfaced as a [DynamicIconException] whose [DynamicIconException.code]
/// carries the native error code (e.g. `ICON_CHANGE_FAILED`).
abstract final class DynamicAppIconChanger {
  static DynamicAppIconChangerPlatform get _platform =>
      DynamicAppIconChangerPlatform.instance;

  /// Whether the current platform supports alternate icons.
  ///
  /// Returns `true` on iOS 10.3+ and all supported Android versions.
  static Future<bool> get supportsAlternateIcons =>
      _guard(_platform.supportsAlternateIcons);

  /// The name of the currently active alternate icon, or `null` when the
  /// default icon is in use.
  static Future<String?> get alternateIconName =>
      _guard(_platform.getAlternateIconName);

  /// Switches the launcher icon to [iconName], or reverts to the default
  /// icon when [iconName] is `null`.
  ///
  /// On **Android**, [iconName] must match an `<activity-alias>` entry
  /// declared in `AndroidManifest.xml` (without the leading dot).
  ///
  /// On **iOS**, [iconName] must match a key under
  /// `CFBundleAlternateIcons` in `Info.plist`.
  ///
  /// [blacklistedBrands] (Android-only) is an optional list of
  /// manufacturer or model substrings on which the icon change should
  /// be silently skipped (case-insensitive). Example: `['samsung']`.
  ///
  /// [relaunch] (Android-only) when `true`, the app will be killed and
  /// relaunched after ~500ms so the launcher immediately reflects the new
  /// icon. Defaults to `false`.
  ///
  /// Throws a [DynamicIconException] if the change fails.
  static Future<void> setAlternateIconName(
    String? iconName, {
    List<String>? blacklistedBrands,
    bool relaunch = false,
  }) =>
      _guard(
        () => _platform.setAlternateIconName(
          iconName,
          blacklistedBrands: blacklistedBrands,
          relaunch: relaunch,
        ),
      );

  /// Schedule an icon change that automatically resets to default.
  ///
  /// The icon will be set to [iconName] at [startAt] (or immediately if
  /// [startAt] is `null` or in the past) and will automatically revert to
  /// the default icon at [endAt].
  ///
  /// **Android**: Uses `AlarmManager` for reliable background scheduling.
  /// The schedule survives reboots and app updates.
  ///
  /// **iOS**: The icon is set immediately (if within window) and the reset
  /// is checked every time the app enters the foreground. If the app is not
  /// opened after [endAt], the reset happens on the next launch.
  ///
  /// Only one schedule can be active at a time. Calling this again replaces
  /// any existing schedule.
  ///
  /// [blacklistedBrands] (Android-only) same as [setAlternateIconName].
  ///
  /// Throws a [DynamicIconException] with code `INVALID_SCHEDULE` if [endAt]
  /// is in the past or before [startAt], or if the operation fails natively.
  ///
  /// Example — Christmas icon from Dec 20 to Dec 26:
  /// ```dart
  /// await DynamicAppIconChanger.scheduleAlternateIcon(
  ///   'IconChristmas',
  ///   startAt: DateTime(2026, 12, 20),
  ///   endAt: DateTime(2026, 12, 26, 23, 59, 59),
  /// );
  /// ```
  static Future<void> scheduleAlternateIcon(
    String iconName, {
    DateTime? startAt,
    required DateTime endAt,
    List<String>? blacklistedBrands,
  }) async {
    if (endAt.isBefore(DateTime.now())) {
      throw DynamicIconException(
        'endAt must be in the future',
        code: 'INVALID_SCHEDULE',
      );
    }
    if (startAt != null && endAt.isBefore(startAt)) {
      throw DynamicIconException(
        'endAt must be after startAt',
        code: 'INVALID_SCHEDULE',
      );
    }
    await _guard(
      () => _platform.scheduleAlternateIcon(
        iconName,
        startAt: startAt,
        endAt: endAt,
        blacklistedBrands: blacklistedBrands,
      ),
    );
  }

  /// Cancel any active scheduled icon change.
  ///
  /// If [resetToDefault] is `true` (the default), the icon is immediately
  /// reverted to the default. If `false`, the current icon stays but the
  /// scheduled reset is cancelled.
  static Future<void> cancelScheduledIcon({bool resetToDefault = true}) =>
      _guard(
        () => _platform.cancelScheduledIcon(resetToDefault: resetToDefault),
      );

  /// Returns information about the current scheduled icon, or `null` if
  /// no schedule is active.
  static Future<ScheduleInfo?> get activeSchedule =>
      _guard(_platform.getActiveSchedule);

  /// Sets the app's badge number (iOS only).
  ///
  /// Pass `0` to clear the badge. On Android this is a no-op.
  static Future<void> setBadgeNumber(int count) =>
      _guard(() => _platform.setBadgeNumber(count));

  /// Returns the current badge number (iOS only).
  ///
  /// Always returns `0` on Android.
  static Future<int> get badgeNumber => _guard(_platform.getBadgeNumber);

  /// Register Android components that should be protected during icon switches.
  ///
  /// After every icon change and on boot/update recovery, these components will
  /// be restored to their specified state.
  ///
  /// This is useful for third-party SDK components (e.g., notification handlers,
  /// push trackers) that get disrupted when activity-alias states change.
  ///
  /// Has no effect on iOS.
  ///
  /// Example:
  /// ```dart
  /// await DynamicAppIconChanger.registerProtectedComponents([
  ///   ProtectedComponent(
  ///     className: 'com.moengage.pushbase.activities.PushTracker',
  ///     desiredState: ComponentState.enabled,
  ///   ),
  /// ]);
  /// ```
  static Future<void> registerProtectedComponents(
    List<ProtectedComponent> components,
  ) =>
      _guard(() => _platform.registerProtectedComponents(components));

  /// Runs [action] and converts any platform error into a
  /// [DynamicIconException], preserving the native error code.
  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DynamicIconException {
      rethrow;
    } on PlatformException catch (e) {
      throw DynamicIconException.fromPlatformException(e);
    } on MissingPluginException catch (e) {
      throw DynamicIconException(
        e.message ?? 'No platform implementation found',
        code: 'UNSUPPORTED_PLATFORM',
      );
    } on Exception catch (e) {
      throw DynamicIconException(e.toString());
    }
  }
}
