// Shared Windows/Linux implementation of the dynamic_app_icon_changer C ABI.
//
// The schedule/persistence logic is identical on both desktops; only the
// window-icon calls and the prefs location differ. Each platform implements
// DesktopIconPlatform and installs it with dai::InstallPlatform() when the
// Flutter plugin registers.

#ifndef DYNAMIC_APP_ICON_CHANGER_DESKTOP_ICON_CORE_H_
#define DYNAMIC_APP_ICON_CHANGER_DESKTOP_ICON_CORE_H_

#include <filesystem>
#include <memory>
#include <optional>
#include <string>

namespace dai {

class DesktopIconPlatform {
 public:
  virtual ~DesktopIconPlatform() = default;

  // File that persists icon/schedule state for this executable.
  virtual std::filesystem::path PrefsPath() = 0;

  // Applies `icon_name` to the app window. Returns an error encoded as
  // "CODE\nmessage" on failure (e.g. the icon file does not exist).
  virtual std::optional<std::string> ApplyIcon(const std::string& icon_name) = 0;

  // Restores the window's original icon.
  virtual void ResetIcon() = 0;
};

// Installs the platform and re-applies any persisted icon / due schedule.
void InstallPlatform(std::unique_ptr<DesktopIconPlatform> platform);

// Removes the platform (plugin teardown). Subsequent calls become no-ops.
void UninstallPlatform();

// Directory holding Flutter assets: <exe_dir>/data/flutter_assets/assets/icons
std::filesystem::path IconsDirectory(const std::filesystem::path& exe_path);

}  // namespace dai

#endif  // DYNAMIC_APP_ICON_CHANGER_DESKTOP_ICON_CORE_H_
