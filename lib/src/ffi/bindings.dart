// dart:ffi bindings for src/dynamic_app_icon_changer_ffi.h.
//
// Hand-written because the C surface is tiny; keep in sync with the header.

import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

/// `void (*DaiCompletion)(int64_t request_id, char* error)`
typedef DaiCompletionNative =
    Void Function(Int64 requestId, Pointer<Utf8> error);

/// Typed access to the plugin's exported C functions.
final class DaiBindings {
  DaiBindings(DynamicLibrary lib)
    : supportsAlternateIcons = lib
          .lookupFunction<Int32 Function(), int Function()>(
            'dai_supports_alternate_icons',
          ),
      getAlternateIconName = lib
          .lookupFunction<Pointer<Utf8> Function(), Pointer<Utf8> Function()>(
            'dai_get_alternate_icon_name',
          ),
      setAlternateIconName = lib
          .lookupFunction<
            Void Function(
              Pointer<Utf8>,
              Int64,
              Pointer<NativeFunction<DaiCompletionNative>>,
            ),
            void Function(
              Pointer<Utf8>,
              int,
              Pointer<NativeFunction<DaiCompletionNative>>,
            )
          >('dai_set_alternate_icon_name'),
      scheduleAlternateIcon = lib
          .lookupFunction<
            Void Function(
              Pointer<Utf8>,
              Int64,
              Int64,
              Int64,
              Pointer<NativeFunction<DaiCompletionNative>>,
            ),
            void Function(
              Pointer<Utf8>,
              int,
              int,
              int,
              Pointer<NativeFunction<DaiCompletionNative>>,
            )
          >('dai_schedule_alternate_icon'),
      cancelScheduledIcon = lib
          .lookupFunction<
            Void Function(
              Int32,
              Int64,
              Pointer<NativeFunction<DaiCompletionNative>>,
            ),
            void Function(
              int,
              int,
              Pointer<NativeFunction<DaiCompletionNative>>,
            )
          >('dai_cancel_scheduled_icon'),
      getActiveSchedule = lib
          .lookupFunction<
            Pointer<Utf8> Function(
              Pointer<Int64>,
              Pointer<Int64>,
              Pointer<Int32>,
            ),
            Pointer<Utf8> Function(
              Pointer<Int64>,
              Pointer<Int64>,
              Pointer<Int32>,
            )
          >('dai_get_active_schedule'),
      setBadgeNumber = lib
          .lookupFunction<Void Function(Int64), void Function(int)>(
            'dai_set_badge_number',
          ),
      getBadgeNumber = lib.lookupFunction<Int64 Function(), int Function()>(
        'dai_get_badge_number',
      ),
      free = lib
          .lookupFunction<
            Void Function(Pointer<Void>),
            void Function(Pointer<Void>)
          >('dai_free');

  /// Opens the plugin library for the current platform.
  factory DaiBindings.open() => DaiBindings(_openLibrary());

  final int Function() supportsAlternateIcons;
  final Pointer<Utf8> Function() getAlternateIconName;
  final void Function(
    Pointer<Utf8>,
    int,
    Pointer<NativeFunction<DaiCompletionNative>>,
  )
  setAlternateIconName;
  final void Function(
    Pointer<Utf8>,
    int,
    int,
    int,
    Pointer<NativeFunction<DaiCompletionNative>>,
  )
  scheduleAlternateIcon;
  final void Function(int, int, Pointer<NativeFunction<DaiCompletionNative>>)
  cancelScheduledIcon;
  final Pointer<Utf8> Function(Pointer<Int64>, Pointer<Int64>, Pointer<Int32>)
  getActiveSchedule;
  final void Function(int) setBadgeNumber;
  final int Function() getBadgeNumber;
  final void Function(Pointer<Void>) free;

  /// Copies a library-owned string into Dart and releases it.
  String? takeString(Pointer<Utf8> ptr) {
    if (ptr == nullptr) return null;
    try {
      return ptr.toDartString();
    } finally {
      free(ptr.cast());
    }
  }

  static const _symbol = 'dai_free';

  static DynamicLibrary _openLibrary() {
    if (Platform.isWindows) {
      // Flutter copies plugin DLLs next to the runner executable.
      return DynamicLibrary.open('dynamic_app_icon_changer_plugin.dll');
    }
    if (Platform.isLinux) {
      // Already loaded by the runner; dlopen returns the same handle.
      try {
        return DynamicLibrary.open('libdynamic_app_icon_changer_plugin.so');
      } on ArgumentError {
        return DynamicLibrary.process();
      }
    }
    if (Platform.isIOS || Platform.isMacOS) {
      // Statically linked (Swift Package Manager / static pods): the symbols
      // live in the app image. Dynamic frameworks: open the framework.
      final process = DynamicLibrary.process();
      if (process.providesSymbol(_symbol)) return process;
      return DynamicLibrary.open(
        'dynamic_app_icon_changer.framework/dynamic_app_icon_changer',
      );
    }
    throw UnsupportedError(
      'dart:ffi backend is not available on ${Platform.operatingSystem}',
    );
  }
}
