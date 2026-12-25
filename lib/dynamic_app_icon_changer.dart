import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'dynamic_app_icon_changer_platform_interface.dart';
import 'src/dynamic_icon_exception.dart';
import 'src/dynamic_icon_log.dart';
import 'src/protected_component.dart';
import 'src/schedule_info.dart';

export 'src/dynamic_icon_exception.dart';
export 'src/dynamic_icon_log.dart';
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

  /// Receives a log entry for each change and each failure. Off (`null`) by
  /// default.
  ///
  /// Use [DynamicIconLogs.boxed] for readable console output
  /// ([DynamicIconLogs.plain] for the same without colour), or pass your own
  /// function to forward entries to another logger:
  /// ```dart
  /// DynamicAppIconChanger.onLog = DynamicIconLogs.boxed;
  /// ```
  ///
  /// Covers calls made through this class. Work done by native code on its
  /// own (e.g. a scheduled change while the app is closed) is not included.
  static DynamicIconLogger? onLog;

  /// Whether the current platform supports alternate icons.
  ///
  /// Returns `true` on iOS 10.3+ and all supported Android versions.
  static Future<bool> get supportsAlternateIcons =>
      _guard('Checking icon support failed', _platform.supportsAlternateIcons);

  /// The name of the currently active alternate icon, or `null` when the
  /// default icon is in use.
  static Future<String?> get alternateIconName =>
      _guard('Reading the icon failed', _platform.getAlternateIconName);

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
  /// [relaunch] (Android-only) when `true`, `MainActivity` is restarted right
  /// after the change. Skipped when other screens are open in the app's task.
  ///
  /// Point each `<activity-alias>` at the plugin's `IconEntryActivity`;
  /// otherwise Android closes the app's open screens when the icon changes.
  /// Defaults to `false`.
  ///
  /// Throws a [DynamicIconException] if the change fails.
  static Future<void> setAlternateIconName(
    String? iconName, {
    List<String>? blacklistedBrands,
    bool relaunch = false,
  }) async {
    final before = onLog == null ? null : await _activeIconLabel();
    await _guard(
      'Icon change failed',
      () => _platform.setAlternateIconName(
        iconName,
        blacklistedBrands: blacklistedBrands,
        relaunch: relaunch,
      ),
    );
    if (onLog == null) return;

    final target = iconName ?? 'Default';
    final after = await _activeIconLabel();
    if (after != null && after != target) {
      _log(
        DynamicIconLogLevel.warning,
        'Icon not changed',
        message: blacklistedBrands?.isNotEmpty ?? false
            ? 'Still $after: this device matches blacklistedBrands'
            : 'Requested $target, still $after',
      );
    } else if (before == target) {
      _log(DynamicIconLogLevel.info, 'Icon already active', message: target);
    } else {
      _log(
        DynamicIconLogLevel.info,
        'Icon changed',
        message: before == null ? target : '$before → $target',
      );
    }
  }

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
    await _guard('Scheduling failed', () async {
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
      await _platform.scheduleAlternateIcon(
        iconName,
        startAt: startAt,
        endAt: endAt,
        blacklistedBrands: blacklistedBrands,
      );
    });
    if (onLog == null) return;

    if ((blacklistedBrands?.isNotEmpty ?? false) &&
        !await _isScheduled(iconName)) {
      _log(
        DynamicIconLogLevel.warning,
        'Icon not scheduled',
        message: 'This device matches blacklistedBrands',
      );
    } else {
      _log(
        DynamicIconLogLevel.info,
        'Icon scheduled',
        message: '$iconName\nFrom ${startAt ?? 'now'}\nUntil $endAt',
      );
    }
  }

  /// Cancel any active scheduled icon change.
  ///
  /// If [resetToDefault] is `true` (the default), the icon is immediately
  /// reverted to the default. If `false`, the current icon stays but the
  /// scheduled reset is cancelled.
  static Future<void> cancelScheduledIcon({bool resetToDefault = true}) async {
    await _guard(
      'Cancelling the schedule failed',
      () => _platform.cancelScheduledIcon(resetToDefault: resetToDefault),
    );
    _log(
      DynamicIconLogLevel.info,
      'Schedule cancelled',
      message: resetToDefault ? 'Icon reset to Default' : 'Current icon kept',
    );
  }

  /// Returns information about the current scheduled icon, or `null` if
  /// no schedule is active.
  static Future<ScheduleInfo?> get activeSchedule =>
      _guard('Reading the schedule failed', _platform.getActiveSchedule);

  /// Sets the app's badge number (iOS only).
  ///
  /// Pass `0` to clear the badge. On Android this is a no-op.
  static Future<void> setBadgeNumber(int count) =>
      _guard('Badge update failed', () => _platform.setBadgeNumber(count));

  /// Returns the current badge number (iOS only).
  ///
  /// Always returns `0` on Android.
  static Future<int> get badgeNumber =>
      _guard('Reading the badge failed', _platform.getBadgeNumber);

  /// Register Android components that should be protected during icon switches.
  ///
  /// After every icon change and on boot/update recovery, these components will
  /// be restored to their specified state.
  ///
  /// Optional: the plugin only changes the app's own icon aliases (and keeps
  /// `MainActivity` enabled). Use this when something else changes the state of
  /// a component.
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
  ) => _guard(
    'Registering components failed',
    () => _platform.registerProtectedComponents(components),
  );

  /// Runs [action] and converts any platform error into a
  /// [DynamicIconException], preserving the native error code. [failure] is
  /// the log title if it fails.
  static Future<T> _guard<T>(
    String failure,
    Future<T> Function() action,
  ) async {
    try {
      return await _convertErrors(action);
    } on DynamicIconException catch (e) {
      _log(
        DynamicIconLogLevel.error,
        failure,
        code: e.code,
        message: e.message,
        fix: _fixFor(e.code),
      );
      rethrow;
    }
  }

  static Future<T> _convertErrors<T>(Future<T> Function() action) async {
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
    } on UnimplementedError catch (e) {
      throw DynamicIconException(
        e.message ?? 'Not implemented on this platform',
        code: 'UNSUPPORTED_PLATFORM',
      );
    } on Exception catch (e) {
      throw DynamicIconException(e.toString());
    }
  }

  static void _log(
    DynamicIconLogLevel level,
    String title, {
    String? message,
    String? code,
    String? fix,
  }) {
    final logger = onLog;
    if (logger == null) return;
    try {
      logger(
        DynamicIconLog(
          level: level,
          title: title,
          message: message,
          code: code,
          fix: fix,
          platform: _platformName,
          time: DateTime.now(),
        ),
      );
    } catch (e) {
      // A broken logger must not break icon changes.
      debugPrint('DynamicAppIconChanger.onLog threw: $e');
    }
  }

  /// The active icon for log messages, or `null` if it cannot be read.
  static Future<String?> _activeIconLabel() async {
    try {
      return await _platform.getAlternateIconName() ?? 'Default';
    } catch (_) {
      return null;
    }
  }

  static Future<bool> _isScheduled(String iconName) async {
    try {
      return (await _platform.getActiveSchedule())?.iconName == iconName;
    } catch (_) {
      return true;
    }
  }

  static String get _platformName => kIsWeb
      ? 'Web'
      : switch (defaultTargetPlatform) {
          TargetPlatform.android => 'Android',
          TargetPlatform.iOS => 'iOS',
          TargetPlatform.macOS => 'macOS',
          TargetPlatform.windows => 'Windows',
          TargetPlatform.linux => 'Linux',
          TargetPlatform.fuchsia => 'Fuchsia',
        };

  static String? _fixFor(String? code) => switch (code) {
    'ICON_NOT_FOUND' => switch (_platformName) {
      'Android' => 'declare it as an <activity-alias> in AndroidManifest.xml',
      'iOS' => 'add it under CFBundleAlternateIcons in Info.plist',
      'macOS' => 'add it to Assets.xcassets or the app bundle',
      'Windows' => 'add the .ico file to assets/icons/ in pubspec.yaml',
      'Linux' => 'add the .png file to assets/icons/ in pubspec.yaml',
      _ => null,
    },
    'NO_ALIASES_FOUND' => 'follow "Android Setup" in the package README',
    'INVALID_SCHEDULE' => 'use an endAt in the future and after startAt',
    'UNSUPPORTED_PLATFORM' =>
      'check supportsAlternateIcons before changing the icon',
    _ => null,
  };
}
