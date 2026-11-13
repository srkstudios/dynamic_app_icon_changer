import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'src/protected_component.dart';
import 'src/schedule_info.dart';
import 'dynamic_app_icon_changer_method_channel.dart';

/// Platform-agnostic interface for the dynamic_app_icon_changer plugin.
///
/// Platform-specific implementations should extend this class rather than
/// implement it directly, so that new methods can be added without breaking
/// existing implementations.  See [PlatformInterface] for details.
abstract class DynamicAppIconChangerPlatform extends PlatformInterface {
  DynamicAppIconChangerPlatform() : super(token: _token);

  static final Object _token = Object();

  static DynamicAppIconChangerPlatform _instance =
      MethodChannelDynamicAppIconChanger();

  /// The currently registered platform implementation.
  static DynamicAppIconChangerPlatform get instance => _instance;

  /// Registers a new platform implementation.
  ///
  /// Must be called before any plugin method is used (usually in the
  /// platform-specific plugin class).
  static set instance(DynamicAppIconChangerPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  /// Whether alternate icons are supported on this platform.
  Future<bool> supportsAlternateIcons();

  /// Returns the name of the currently active alternate icon, or `null`
  /// if the default icon is active.
  Future<String?> getAlternateIconName();

  /// Changes the launcher icon.
  ///
  /// Pass `null` for [iconName] to revert to the default icon.
  /// [blacklistedBrands] (Android-only) silently skips the change on
  /// matching manufacturers/models.
  /// [relaunch] (Android-only) restarts the app after the icon change.
  Future<void> setAlternateIconName(
    String? iconName, {
    List<String>? blacklistedBrands,
    bool relaunch = false,
  });

  /// Schedule an icon change with automatic reset to default at [endAt].
  ///
  /// If [startAt] is `null` or in the past, the icon is set immediately.
  Future<void> scheduleAlternateIcon(
    String iconName, {
    DateTime? startAt,
    required DateTime endAt,
    List<String>? blacklistedBrands,
  });

  /// Cancel any active scheduled icon change.
  Future<void> cancelScheduledIcon({bool resetToDefault = true});

  /// Returns info about the current schedule, or `null` if none is active.
  Future<ScheduleInfo?> getActiveSchedule();

  /// Sets the app badge number (iOS only; no-op on Android).
  Future<void> setBadgeNumber(int count);

  /// Returns the current badge number (always 0 on Android).
  Future<int> getBadgeNumber();

  /// Registers Android components that should be protected during icon
  /// switches. No-op on iOS.
  Future<void> registerProtectedComponents(List<ProtectedComponent> components);
}
