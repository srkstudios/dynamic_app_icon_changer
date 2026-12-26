// iOS + macOS implementation of dynamic_app_icon_changer.
//
// Dart calls the `dai_*` functions below directly through dart:ffi; the C ABI
// is documented in src/dynamic_app_icon_changer_ffi.h. The FlutterPlugin class
// only installs lifecycle observers (schedule checks, macOS icon restore).

#if os(iOS)
import Flutter
import UIKit
import UserNotifications
#elseif os(macOS)
import Cocoa
import FlutterMacOS
#endif
import os.log

private let log = OSLog(subsystem: "com.srkstudios.dynamic_app_icon_changer", category: "DynamicAppIconChanger")

/// `void (*)(int64_t request_id, char* error)` — see DaiCompletion in the C header.
public typealias DaiCompletion = @convention(c) (Int64, UnsafeMutablePointer<CChar>?) -> Void

// MARK: - Flutter registration

public class DynamicAppIconChangerPlugin: NSObject, FlutterPlugin {
    public static func register(with registrar: FlutterPluginRegistrar) {
        let instance = DynamicAppIconChangerPlugin()
        registrar.publish(instance)  // Retain for the engine's lifetime.

        #if os(iOS)
        let foreground = UIApplication.willEnterForegroundNotification
        #elseif os(macOS)
        // Only fires for this app, unlike NSWorkspace activation notifications.
        let foreground = NSApplication.didBecomeActiveNotification
        #endif
        NotificationCenter.default.addObserver(
            instance, selector: #selector(onForeground), name: foreground, object: nil)

        MainActor.assumeIsolated {
            IconEngine.reconcileSchedule()
            #if os(macOS)
            // The Dock icon does not survive restarts; re-apply the active one.
            IconEngine.restorePersistedIcon()
            #endif
        }
        DaiExports.retain()
        os_log(.debug, log: log, "Plugin registered (dart:ffi)")
    }

    @objc private func onForeground() {
        MainActor.assumeIsolated { IconEngine.reconcileSchedule() }
    }
}

// MARK: - Icon engine (main actor)

@MainActor
enum IconEngine {
    private static let scheduleIconKey = "dic_schedule_icon_name"
    private static let scheduleStartKey = "dic_schedule_start_millis"
    private static let scheduleEndKey = "dic_schedule_end_millis"
    private static let activeIconKey = "dic_active_icon_name"  // macOS only

    private static var defaults: UserDefaults { .standard }

    struct Schedule {
        let iconName: String
        let startMillis: Int64  // 0 = started immediately
        let endMillis: Int64
    }

    /// `nonisolated`: also called from the C exports, outside the main actor.
    nonisolated static func nowMillis() -> Int64 { Int64(Date().timeIntervalSince1970 * 1000) }

    // MARK: Icons

    static var supportsAlternateIcons: Bool {
        #if os(iOS)
        return UIApplication.shared.supportsAlternateIcons
        #else
        return true
        #endif
    }

    static var activeIcon: String? {
        #if os(iOS)
        return UIApplication.shared.alternateIconName
        #else
        return defaults.string(forKey: activeIconKey)
        #endif
    }

    /// Applies the icon and calls `completion` with an encoded error or nil.
    static func setIcon(_ name: String?, errorCode: String = "ICON_CHANGE_FAILED",
                        completion: @escaping @Sendable (String?) -> Void) {
        #if os(iOS)
        UIApplication.shared.setAlternateIconName(name) { error in
            if let error {
                os_log(.error, log: log, "setIcon failed: %{public}@", error.localizedDescription)
                completion("\(errorCode)\n\(error.localizedDescription)")
            } else {
                completion(nil)
            }
        }
        #else
        guard let name else {
            NSApp.applicationIconImage = nil
            defaults.removeObject(forKey: activeIconKey)
            return completion(nil)
        }
        guard let image = loadImage(named: name) else {
            return completion("ICON_NOT_FOUND\nIcon '\(name)' was not found in the app bundle. "
                + "Add it to Assets.xcassets, the Runner resources, or assets/icons/.")
        }
        NSApp.applicationIconImage = image
        defaults.set(name, forKey: activeIconKey)
        completion(nil)
        #endif
    }

    #if os(macOS)
    private static func loadImage(named name: String) -> NSImage? {
        if let image = NSImage(named: name) { return image }
        for ext in ["png", "icns", "jpg", "jpeg", "tiff"] {
            if let path = Bundle.main.path(forResource: name, ofType: ext) {
                return NSImage(contentsOfFile: path)
            }
        }
        if let resources = Bundle.main.resourcePath {
            let assets = "\(resources)/Frameworks/App.framework/Resources/flutter_assets/assets/icons"
            for ext in ["png", "icns", "jpg"] {
                let path = "\(assets)/\(name).\(ext)"
                if FileManager.default.fileExists(atPath: path) { return NSImage(contentsOfFile: path) }
            }
        }
        return nil
    }

    static func restorePersistedIcon() {
        guard let name = defaults.string(forKey: activeIconKey) else { return }
        if let image = loadImage(named: name) {
            NSApp.applicationIconImage = image
        } else {
            os_log(.error, log: log, "restorePersistedIcon: '%{public}@' no longer in bundle", name)
        }
    }
    #endif

    // MARK: Badge

    static var badge: Int64 {
        #if os(iOS)
        return Int64(UIApplication.shared.applicationIconBadgeNumber)
        #else
        return Int64(NSApp.dockTile.badgeLabel.flatMap { Int($0) } ?? 0)
        #endif
    }

    static func setBadge(_ count: Int64) {
        #if os(iOS)
        // Requires notification authorization (badge) to be visible.
        if #available(iOS 16.0, *) {
            UNUserNotificationCenter.current().setBadgeCount(Int(count)) { error in
                if let error {
                    os_log(.error, log: log, "setBadge failed: %{public}@", error.localizedDescription)
                }
            }
        } else {
            UIApplication.shared.applicationIconBadgeNumber = Int(count)
        }
        #else
        NSApp.dockTile.badgeLabel = count == 0 ? nil : "\(count)"
        #endif
    }

    // MARK: Schedule

    static var schedule: Schedule? {
        guard let icon = defaults.string(forKey: scheduleIconKey) else { return nil }
        let end = defaults.object(forKey: scheduleEndKey) as? Int64 ?? 0
        guard end != 0 else { return nil }
        return Schedule(iconName: icon,
                        startMillis: defaults.object(forKey: scheduleStartKey) as? Int64 ?? 0,
                        endMillis: end)
    }

    static func saveSchedule(_ s: Schedule) {
        defaults.set(s.iconName, forKey: scheduleIconKey)
        defaults.set(s.startMillis, forKey: scheduleStartKey)
        defaults.set(s.endMillis, forKey: scheduleEndKey)
    }

    static func clearSchedule() {
        for key in [scheduleIconKey, scheduleStartKey, scheduleEndKey] {
            defaults.removeObject(forKey: key)
        }
    }

    /// Activates a due schedule or resets an expired one.
    static func reconcileSchedule() {
        guard let s = schedule else { return }
        let now = nowMillis()
        if now >= s.endMillis {
            os_log(.info, log: log, "Schedule expired, resetting to default")
            clearSchedule()
            setIcon(nil) { _ in }
        } else if (s.startMillis == 0 || now >= s.startMillis) && activeIcon != s.iconName {
            os_log(.info, log: log, "Activating scheduled icon '%{public}@'", s.iconName)
            setIcon(s.iconName) { _ in }
        }
    }
}

// MARK: - Threading helpers

/// Runs `body` on the main thread. With Flutter's merged UI/platform thread
/// (the default) Dart already calls in on the main thread, so this is inline.
private func onMain<T: Sendable>(_ body: @MainActor () -> T) -> T {
    if Thread.isMainThread { return MainActor.assumeIsolated(body) }
    return DispatchQueue.main.sync { MainActor.assumeIsolated(body) }
}

private func onMainAsync(_ body: @escaping @MainActor @Sendable () -> Void) {
    if Thread.isMainThread {
        MainActor.assumeIsolated(body)
    } else {
        DispatchQueue.main.async { MainActor.assumeIsolated(body) }
    }
}

private func cString(_ s: String?) -> UnsafeMutablePointer<CChar>? { s.flatMap { strdup($0) } }

private func complete(_ done: DaiCompletion?, _ id: Int64, _ error: String?) {
    done?(id, cString(error))
}

// MARK: - C ABI (dart:ffi)

@_cdecl("dai_supports_alternate_icons")
public func dai_supports_alternate_icons() -> Int32 {
    let supported = onMain { IconEngine.supportsAlternateIcons }
    return supported ? 1 : 0
}

@_cdecl("dai_get_alternate_icon_name")
public func dai_get_alternate_icon_name() -> UnsafeMutablePointer<CChar>? {
    cString(onMain { IconEngine.activeIcon })
}

@_cdecl("dai_set_alternate_icon_name")
public func dai_set_alternate_icon_name(_ iconName: UnsafePointer<CChar>?, _ requestId: Int64,
                                        _ done: DaiCompletion?) {
    let name = iconName.map { String(cString: $0) }
    onMainAsync {
        os_log(.info, log: log, "setAlternateIconName: %{public}@", name ?? "default")
        IconEngine.setIcon(name) { complete(done, requestId, $0) }
    }
}

@_cdecl("dai_schedule_alternate_icon")
public func dai_schedule_alternate_icon(_ iconName: UnsafePointer<CChar>?, _ startMs: Int64,
                                        _ endMs: Int64, _ requestId: Int64,
                                        _ done: DaiCompletion?) {
    guard let iconName else {
        return complete(done, requestId, "INVALID_ARGUMENTS\niconName is required.")
    }
    let name = String(cString: iconName)
    onMainAsync {
        IconEngine.saveSchedule(.init(iconName: name, startMillis: startMs, endMillis: endMs))
        if startMs == 0 || IconEngine.nowMillis() >= startMs {
            IconEngine.setIcon(name, errorCode: "SCHEDULE_FAILED") { complete(done, requestId, $0) }
        } else {
            // Applied by reconcileSchedule() on a later foreground/launch.
            complete(done, requestId, nil)
        }
    }
}

@_cdecl("dai_cancel_scheduled_icon")
public func dai_cancel_scheduled_icon(_ resetToDefault: Int32, _ requestId: Int64,
                                      _ done: DaiCompletion?) {
    onMainAsync {
        IconEngine.clearSchedule()
        if resetToDefault != 0 {
            IconEngine.setIcon(nil, errorCode: "CANCEL_SCHEDULE_FAILED") { complete(done, requestId, $0) }
        } else {
            complete(done, requestId, nil)
        }
    }
}

@_cdecl("dai_get_active_schedule")
public func dai_get_active_schedule(_ startMs: UnsafeMutablePointer<Int64>?,
                                    _ endMs: UnsafeMutablePointer<Int64>?,
                                    _ isActive: UnsafeMutablePointer<Int32>?) -> UnsafeMutablePointer<CChar>? {
    let info: (String, Int64, Int64)? = onMain {
        IconEngine.reconcileSchedule()
        return IconEngine.schedule.map { ($0.iconName, $0.startMillis, $0.endMillis) }
    }
    guard let info else { return nil }
    let (icon, start, end) = info
    let now = IconEngine.nowMillis()
    startMs?.pointee = start
    endMs?.pointee = end
    isActive?.pointee = (start == 0 || now >= start) && now < end ? 1 : 0
    return cString(icon)
}

@_cdecl("dai_set_badge_number")
public func dai_set_badge_number(_ count: Int64) {
    onMainAsync { IconEngine.setBadge(count) }
}

@_cdecl("dai_get_badge_number")
public func dai_get_badge_number() -> Int64 {
    onMain { IconEngine.badge }
}

@_cdecl("dai_free")
public func dai_free(_ ptr: UnsafeMutableRawPointer?) {
    free(ptr)
}

/// References every export so the linker can't dead-strip them when the
/// plugin is linked statically (Swift Package Manager / static pods): Dart
/// only finds them at runtime via dlsym.
private enum DaiExports {
    // Addresses as Int so the table is trivially Sendable; initialised once.
    private static let table: [Int] = [
        address(dai_supports_alternate_icons as @convention(c) () -> Int32),
        address(dai_get_alternate_icon_name as @convention(c) () -> UnsafeMutablePointer<CChar>?),
        address(dai_set_alternate_icon_name as @convention(c) (UnsafePointer<CChar>?, Int64, DaiCompletion?) -> Void),
        address(dai_schedule_alternate_icon as @convention(c) (UnsafePointer<CChar>?, Int64, Int64, Int64, DaiCompletion?) -> Void),
        address(dai_cancel_scheduled_icon as @convention(c) (Int32, Int64, DaiCompletion?) -> Void),
        address(dai_get_active_schedule as @convention(c) (UnsafeMutablePointer<Int64>?, UnsafeMutablePointer<Int64>?, UnsafeMutablePointer<Int32>?) -> UnsafeMutablePointer<CChar>?),
        address(dai_set_badge_number as @convention(c) (Int64) -> Void),
        address(dai_get_badge_number as @convention(c) () -> Int64),
        address(dai_free as @convention(c) (UnsafeMutableRawPointer?) -> Void),
    ]

    private static func address<F>(_ fn: F) -> Int {
        Int(bitPattern: unsafeBitCast(fn, to: UnsafeRawPointer.self))
    }

    static func retain() {
        precondition(!table.contains(0), "dynamic_app_icon_changer: missing FFI export")
    }
}
