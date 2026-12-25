import 'dart:async';
import 'dart:ffi';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';

import '../../dynamic_app_icon_changer_platform_interface.dart';
import '../dynamic_icon_exception.dart';
import '../protected_component.dart';
import '../schedule_info.dart';
import 'bindings.dart';

/// iOS, macOS, Windows and Linux implementation, backed by dart:ffi.
///
/// Synchronous queries call straight into native code. Mutating calls pass a
/// [NativeCallable.listener] completion so native code can finish
/// asynchronously (e.g. iOS `setAlternateIconName(_:completionHandler:)`).
class DynamicAppIconChangerFfi extends DynamicAppIconChangerPlatform {
  /// Creates the implementation. Tests may inject [bindings].
  DynamicAppIconChangerFfi({DaiBindings? bindings})
    : _bindingsOverride = bindings;

  /// Registered by Flutter's generated Dart plugin registrant.
  static void registerWith() {
    DynamicAppIconChangerPlatform.instance = DynamicAppIconChangerFfi();
  }

  final DaiBindings? _bindingsOverride;
  late final DaiBindings _native = _bindingsOverride ?? DaiBindings.open();

  final _pending = <int, Completer<void>>{};
  int _nextRequestId = 0;

  late final NativeCallable<DaiCompletionNative> _completion =
      NativeCallable<DaiCompletionNative>.listener(_onComplete)
        ..keepIsolateAlive = false;

  void _onComplete(int requestId, Pointer<Utf8> error) {
    final message = _native.takeString(error);
    final completer = _pending.remove(requestId);
    if (completer == null) return;
    if (message == null) {
      completer.complete();
    } else {
      completer.completeError(parseNativeError(message));
    }
  }

  /// Starts an async native call and returns its completion.
  Future<void> _async(
    void Function(
      int requestId,
      Pointer<NativeFunction<DaiCompletionNative>> done,
    )
    start,
  ) {
    final id = _nextRequestId++;
    final completer = _pending[id] = Completer<void>();
    try {
      start(id, _completion.nativeFunction);
    } catch (e) {
      _pending.remove(id);
      rethrow;
    }
    return completer.future;
  }

  /// Decodes the `"CODE\nmessage"` error format used by the C ABI.
  @visibleForTesting
  static DynamicIconException parseNativeError(String encoded) {
    final split = encoded.indexOf('\n');
    if (split < 0) return DynamicIconException(encoded, code: encoded);
    return DynamicIconException(
      encoded.substring(split + 1),
      code: encoded.substring(0, split),
    );
  }

  @override
  Future<bool> supportsAlternateIcons() async =>
      _native.supportsAlternateIcons() != 0;

  @override
  Future<String?> getAlternateIconName() async =>
      _native.takeString(_native.getAlternateIconName());

  @override
  Future<void> setAlternateIconName(
    String? iconName, {
    List<String>? blacklistedBrands, // Android-only.
    bool relaunch = false, // Android-only.
  }) {
    return using((arena) {
      final name = iconName?.toNativeUtf8(allocator: arena) ?? nullptr;
      // Native code copies the string before returning.
      return _async((id, done) => _native.setAlternateIconName(name, id, done));
    });
  }

  @override
  Future<void> scheduleAlternateIcon(
    String iconName, {
    DateTime? startAt,
    required DateTime endAt,
    List<String>? blacklistedBrands, // Android-only.
  }) {
    return using((arena) {
      final name = iconName.toNativeUtf8(allocator: arena);
      return _async(
        (id, done) => _native.scheduleAlternateIcon(
          name,
          startAt?.millisecondsSinceEpoch ?? 0,
          endAt.millisecondsSinceEpoch,
          id,
          done,
        ),
      );
    });
  }

  @override
  Future<void> cancelScheduledIcon({bool resetToDefault = true}) => _async(
    (id, done) => _native.cancelScheduledIcon(resetToDefault ? 1 : 0, id, done),
  );

  @override
  Future<ScheduleInfo?> getActiveSchedule() async {
    return using((arena) {
      final start = arena<Int64>();
      final end = arena<Int64>();
      final active = arena<Int32>();
      final icon = _native.takeString(
        _native.getActiveSchedule(start, end, active),
      );
      if (icon == null) return null;
      return ScheduleInfo(
        iconName: icon,
        startAt: start.value == 0
            ? null
            : DateTime.fromMillisecondsSinceEpoch(start.value),
        endAt: DateTime.fromMillisecondsSinceEpoch(end.value),
        isActive: active.value != 0,
      );
    });
  }

  @override
  Future<void> setBadgeNumber(int count) async => _native.setBadgeNumber(count);

  @override
  Future<int> getBadgeNumber() async => _native.getBadgeNumber();

  @override
  Future<void> registerProtectedComponents(
    List<ProtectedComponent> components,
  ) async {
    // Android-only concept; nothing to protect on these platforms.
  }
}
