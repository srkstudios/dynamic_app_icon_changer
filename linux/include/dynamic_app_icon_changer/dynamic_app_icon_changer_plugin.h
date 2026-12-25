#ifndef FLUTTER_PLUGIN_DYNAMIC_APP_ICON_CHANGER_PLUGIN_H_
#define FLUTTER_PLUGIN_DYNAMIC_APP_ICON_CHANGER_PLUGIN_H_

#include <flutter_linux/flutter_linux.h>

G_BEGIN_DECLS

#ifdef FLUTTER_PLUGIN_IMPL
#define FLUTTER_PLUGIN_EXPORT __attribute__((visibility("default")))
#else
#define FLUTTER_PLUGIN_EXPORT
#endif

typedef struct _DynamicAppIconChangerPlugin DynamicAppIconChangerPlugin;
typedef struct {
  GObjectClass parent_class;
} DynamicAppIconChangerPluginClass;

FLUTTER_PLUGIN_EXPORT GType dynamic_app_icon_changer_plugin_get_type();

FLUTTER_PLUGIN_EXPORT void dynamic_app_icon_changer_plugin_register_with_registrar(
    FlPluginRegistrar* registrar);

G_END_DECLS

#endif  // FLUTTER_PLUGIN_DYNAMIC_APP_ICON_CHANGER_PLUGIN_H_
