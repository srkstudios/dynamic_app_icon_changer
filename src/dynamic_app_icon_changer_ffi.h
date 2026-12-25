// C ABI shared by the iOS, macOS, Windows and Linux implementations of
// dynamic_app_icon_changer. Dart binds to these symbols with dart:ffi
// (see lib/src/ffi/bindings.dart); there is no MethodChannel.
//
// Conventions
// - All strings are NUL-terminated UTF-8.
// - Every `char*` handed to Dart (return values and completion errors) is
//   allocated with malloc() by the plugin and must be released with
//   dai_free(), so allocation and deallocation share one C runtime.
// - Errors are encoded as "CODE\nmessage" (e.g. "ICON_NOT_FOUND\nNo icon...").
// - Mutating operations are asynchronous: they always invoke `done` exactly
//   once, possibly from another thread and possibly before returning. Dart
//   receives it through a NativeCallable.listener.
//
// Keep this file in sync with lib/src/ffi/bindings.dart, ios/Classes,
// macos/Classes, windows/ and linux/.

#ifndef DYNAMIC_APP_ICON_CHANGER_FFI_H_
#define DYNAMIC_APP_ICON_CHANGER_FFI_H_

#include <stdint.h>

#if defined(_WIN32)
#define DAI_EXPORT __declspec(dllexport)
#else
#define DAI_EXPORT __attribute__((visibility("default"))) __attribute__((used))
#endif

#ifdef __cplusplus
extern "C" {
#endif

// Completion for asynchronous calls. `error` is NULL on success; otherwise it
// is owned by the receiver and must be released with dai_free().
typedef void (*DaiCompletion)(int64_t request_id, char* error);

// 1 when alternate icons are supported on this device, else 0.
DAI_EXPORT int32_t dai_supports_alternate_icons(void);

// The active alternate icon, or NULL for the default icon.
DAI_EXPORT char* dai_get_alternate_icon_name(void);

// Switches to `icon_name`, or back to the default icon when NULL.
DAI_EXPORT void dai_set_alternate_icon_name(const char* icon_name,
                                            int64_t request_id,
                                            DaiCompletion done);

// Shows `icon_name` from `start_ms` (0 = now) until `end_ms` (epoch millis).
DAI_EXPORT void dai_schedule_alternate_icon(const char* icon_name,
                                            int64_t start_ms,
                                            int64_t end_ms,
                                            int64_t request_id,
                                            DaiCompletion done);

// Cancels the schedule; resets to the default icon when `reset_to_default`.
DAI_EXPORT void dai_cancel_scheduled_icon(int32_t reset_to_default,
                                          int64_t request_id,
                                          DaiCompletion done);

// Returns the scheduled icon name and fills the out-parameters, or returns
// NULL when no schedule exists. `start_ms` is 0 if it started immediately.
DAI_EXPORT char* dai_get_active_schedule(int64_t* start_ms,
                                         int64_t* end_ms,
                                         int32_t* is_active);

// App badge (iOS: icon badge, macOS: Dock badge, elsewhere a no-op / 0).
DAI_EXPORT void dai_set_badge_number(int64_t count);
DAI_EXPORT int64_t dai_get_badge_number(void);

// Releases memory returned by this library.
DAI_EXPORT void dai_free(void* ptr);

#ifdef __cplusplus
}  // extern "C"
#endif

#endif  // DYNAMIC_APP_ICON_CHANGER_FFI_H_
