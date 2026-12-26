#ifndef FLUTTER_PLUGIN_DYNAMIC_APP_ICON_CHANGER_PLUGIN_H_
#define FLUTTER_PLUGIN_DYNAMIC_APP_ICON_CHANGER_PLUGIN_H_

#include <flutter/plugin_registrar_windows.h>

namespace dynamic_app_icon_changer {

// Registers the Windows window-icon backend with the shared desktop core.
//
// Dart talks to this plugin through dart:ffi (see src/dynamic_app_icon_changer_ffi.h);
// the Flutter plugin registration only exists to obtain the window handle.
class DynamicAppIconChangerPlugin : public flutter::Plugin {
 public:
  static void RegisterWithRegistrar(flutter::PluginRegistrarWindows* registrar);

  DynamicAppIconChangerPlugin() = default;
  ~DynamicAppIconChangerPlugin() override;

  DynamicAppIconChangerPlugin(const DynamicAppIconChangerPlugin&) = delete;
  DynamicAppIconChangerPlugin& operator=(const DynamicAppIconChangerPlugin&) = delete;
};

}  // namespace dynamic_app_icon_changer

#endif  // FLUTTER_PLUGIN_DYNAMIC_APP_ICON_CHANGER_PLUGIN_H_
