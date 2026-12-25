import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'src/protected_component.dart';
import 'src/schedule_info.dart';

/// Platform-agnostic interface for the dynamic_app_icon_changer plugin.
///
/// Each platform registers its implementation at startup through Flutter's
/// Dart plugin registrant:
///
/// | Platform | Implementation | Bridge |
/// |---|---|---|
/// | Android | `DynamicAppIconChangerAndroid` | JNI (`package:jni`, jnigen) |
/// | iOS, macOS, Windows, Linux | `DynamicAppIconChangerFfi` | `dart:ffi` C ABI |
/// | Web | `DynamicAppIconChangerWeb` | `dart:js_interop` (`package:web`) |
///
/// Implementations should extend this class rather than implement it, so new
/// methods can be added without breaking them (see [PlatformInterface]).
abstract class DynamicAppIconChangerPlatform extends PlatformInterface {
  DynamicAppIconChangerPlatform() : super(token: _token);

  static final Object _token = Object();

  static DynamicAppIconChangerPlatform _instance = _PlaceholderImplementation();

  /// The currently registered platform implementation.
  static DynamicAppIconChangerPlatform get instance => _instance;

  /// Registers a new platform implementation.
  static set instance(DynamicAppIconChangerPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  /// Whether alternate icons are supported on this platform.
  Future<bool> supportsAlternateIcons() =>
      _unimplemented('supportsAlternateIcons');

  /// Returns the name of the currently active alternate icon, or `null`
  /// if the default icon is active.
  Future<String?> getAlternateIconName() =>
      _unimplemented('getAlternateIconName');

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
  }) => _unimplemented('setAlternateIconName');

  /// Schedule an icon change with automatic reset to default at [endAt].
  ///
  /// If [startAt] is `null` or in the past, the icon is set immediately.
  Future<void> scheduleAlternateIcon(
    String iconName, {
    DateTime? startAt,
    required DateTime endAt,
    List<String>? blacklistedBrands,
  }) => _unimplemented('scheduleAlternateIcon');

  /// Cancel any active scheduled icon change.
  Future<void> cancelScheduledIcon({bool resetToDefault = true}) =>
      _unimplemented('cancelScheduledIcon');

  /// Returns info about the current schedule, or `null` if none is active.
  Future<ScheduleInfo?> getActiveSchedule() =>
      _unimplemented('getActiveSchedule');

  /// Sets the app badge number (iOS/macOS; no-op elsewhere).
  Future<void> setBadgeNumber(int count) => _unimplemented('setBadgeNumber');

  /// Returns the current badge number (0 where unsupported).
  Future<int> getBadgeNumber() => _unimplemented('getBadgeNumber');

  /// Registers Android components that should be protected during icon
  /// switches. No-op on other platforms.
  Future<void> registerProtectedComponents(
    List<ProtectedComponent> components,
  ) => _unimplemented('registerProtectedComponents');

  Never _unimplemented(String method) => throw UnimplementedError(
    '$method() has not been implemented on this platform.',
  );
}

/// Used until a platform implementation registers (e.g. in unit tests or on
/// an unsupported platform). Every call throws [UnimplementedError].
class _PlaceholderImplementation extends DynamicAppIconChangerPlatform {}
