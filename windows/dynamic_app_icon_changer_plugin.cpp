#include "dynamic_app_icon_changer_plugin.h"

#include <windows.h>
#include <shlobj.h>

#include <functional>
#include <memory>
#include <optional>
#include <string>

#include "desktop_icon_core.h"

namespace dynamic_app_icon_changer {
namespace {

std::filesystem::path ExecutablePath() {
  wchar_t path[MAX_PATH];
  GetModuleFileNameW(nullptr, path, MAX_PATH);
  return std::filesystem::path(path);
}

class WindowsIconPlatform : public dai::DesktopIconPlatform {
 public:
  explicit WindowsIconPlatform(flutter::PluginRegistrarWindows* registrar)
      : registrar_(registrar) {
    // Plugins register before the view is attached to the app's window, so an
    // icon restored at startup is applied on that window's first message.
    delegate_id_ = registrar_->RegisterTopLevelWindowProcDelegate(
        [this](HWND hwnd, UINT, WPARAM, LPARAM) -> std::optional<LRESULT> {
          if (!top_level_) {
            top_level_ = hwnd;
            if (loaded_icon_) ShowIcon(hwnd);
          }
          return std::nullopt;
        });
  }

  ~WindowsIconPlatform() override {
    registrar_->UnregisterTopLevelWindowProcDelegate(delegate_id_);
    if (loaded_icon_) DestroyIcon(loaded_icon_);
  }

  std::filesystem::path PrefsPath() override {
    // Namespaced per executable so apps using this plugin don't share state.
    // Same layout as 0.0.4, so persisted state carries over.
    const auto exe = ExecutablePath();
    const std::wstring app_id = exe.stem().wstring() + L"_" +
                                std::to_wstring(std::hash<std::wstring>{}(exe.wstring()));
    wchar_t app_data[MAX_PATH];
    if (SUCCEEDED(SHGetFolderPathW(nullptr, CSIDL_APPDATA, nullptr, 0, app_data))) {
      auto dir = std::filesystem::path(app_data) / L"dynamic_app_icon_changer" / app_id;
      std::error_code ec;
      std::filesystem::create_directories(dir, ec);
      return dir / L"prefs.ini";
    }
    return std::filesystem::path(L"dic_prefs.ini");
  }

  std::optional<std::string> ApplyIcon(const std::string& icon_name) override {
    // LoadImage(IMAGE_ICON) only supports .ico files. Accept the bare name
    // (extension included by the caller) or append ".ico".
    const auto base = dai::IconsDirectory(ExecutablePath()) / std::filesystem::u8path(icon_name);
    HICON icon = LoadIcoFile(base);
    if (!icon) icon = LoadIcoFile(std::filesystem::path(base.wstring() + L".ico"));
    if (!icon) {
      return "ICON_NOT_FOUND\nNo .ico named '" + icon_name +
             "' was found. Add it to your Flutter assets under assets/icons/.";
    }

    HICON previous = loaded_icon_;
    loaded_icon_ = icon;
    if (HWND hwnd = Window()) ShowIcon(hwnd);
    if (previous) DestroyIcon(previous);
    return std::nullopt;
  }

  void ResetIcon() override {
    HWND hwnd = Window();
    if (hwnd && original_icons_saved_) {
      SendMessage(hwnd, WM_SETICON, ICON_BIG, reinterpret_cast<LPARAM>(original_big_));
      SendMessage(hwnd, WM_SETICON, ICON_SMALL, reinterpret_cast<LPARAM>(original_small_));
    }
    if (loaded_icon_) {
      DestroyIcon(loaded_icon_);
      loaded_icon_ = nullptr;
    }
  }

 private:
  static HICON LoadIcoFile(const std::filesystem::path& path) {
    return static_cast<HICON>(LoadImageW(nullptr, path.c_str(), IMAGE_ICON, 0, 0,
                                         LR_LOADFROMFILE | LR_DEFAULTSIZE));
  }

  // The app's window, or null during early startup and in headless engines.
  HWND Window() {
    if (top_level_) return top_level_;
    flutter::FlutterView* view = registrar_->GetView();
    if (!view) return nullptr;
    HWND root = GetAncestor(view->GetNativeWindow(), GA_ROOT);
    return root != view->GetNativeWindow() ? root : nullptr;
  }

  void ShowIcon(HWND hwnd) {
    SaveOriginalIcons(hwnd);
    SendMessage(hwnd, WM_SETICON, ICON_BIG, reinterpret_cast<LPARAM>(loaded_icon_));
    SendMessage(hwnd, WM_SETICON, ICON_SMALL, reinterpret_cast<LPARAM>(loaded_icon_));
  }

  void SaveOriginalIcons(HWND hwnd) {
    if (original_icons_saved_) return;
    original_big_ = reinterpret_cast<HICON>(SendMessage(hwnd, WM_GETICON, ICON_BIG, 0));
    original_small_ = reinterpret_cast<HICON>(SendMessage(hwnd, WM_GETICON, ICON_SMALL, 0));
    original_icons_saved_ = true;
  }

  flutter::PluginRegistrarWindows* registrar_;
  int delegate_id_ = 0;
  HWND top_level_ = nullptr;
  HICON original_big_ = nullptr;
  HICON original_small_ = nullptr;
  HICON loaded_icon_ = nullptr;
  bool original_icons_saved_ = false;
};

}  // namespace

void DynamicAppIconChangerPlugin::RegisterWithRegistrar(
    flutter::PluginRegistrarWindows* registrar) {
  dai::InstallPlatform(std::make_unique<WindowsIconPlatform>(registrar));
  registrar->AddPlugin(std::make_unique<DynamicAppIconChangerPlugin>());
}

DynamicAppIconChangerPlugin::~DynamicAppIconChangerPlugin() { dai::UninstallPlatform(); }

}  // namespace dynamic_app_icon_changer
