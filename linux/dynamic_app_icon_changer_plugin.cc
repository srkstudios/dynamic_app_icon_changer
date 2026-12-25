#include "include/dynamic_app_icon_changer/dynamic_app_icon_changer_plugin.h"

#include <flutter_linux/flutter_linux.h>
#include <gtk/gtk.h>
#include <limits.h>
#include <unistd.h>

#include <functional>
#include <memory>
#include <string>

#include "desktop_icon_core.h"

// Dart talks to this plugin through dart:ffi (see
// src/dynamic_app_icon_changer_ffi.h). The GObject plugin only exists so we
// can reach the GtkWindow and re-apply persisted state at startup.

struct _DynamicAppIconChangerPlugin {
  GObject parent_instance;
};

G_DEFINE_TYPE(DynamicAppIconChangerPlugin, dynamic_app_icon_changer_plugin,
              g_object_get_type())

namespace {

std::filesystem::path ExecutablePath() {
  char path[PATH_MAX];
  ssize_t len = readlink("/proc/self/exe", path, sizeof(path) - 1);
  if (len == -1) return {};
  path[len] = '\0';
  return std::filesystem::path(path);
}

// Runs `fn` on the GTK main loop (inline when already there).
void RunOnMain(std::function<void()> fn) {
  if (g_main_context_is_owner(g_main_context_default())) {
    fn();
    return;
  }
  auto* heap = new std::function<void()>(std::move(fn));
  g_main_context_invoke_full(
      nullptr, G_PRIORITY_DEFAULT,
      [](gpointer data) -> gboolean {
        (*static_cast<std::function<void()>*>(data))();
        return G_SOURCE_REMOVE;
      },
      heap, [](gpointer data) { delete static_cast<std::function<void()>*>(data); });
}

class LinuxIconPlatform : public dai::DesktopIconPlatform {
 public:
  explicit LinuxIconPlatform(FlPluginRegistrar* registrar)
      : registrar_(FL_PLUGIN_REGISTRAR(g_object_ref(registrar))) {}

  ~LinuxIconPlatform() override { g_object_unref(registrar_); }

  std::filesystem::path PrefsPath() override {
    // Same layout as 0.0.4, so persisted state carries over.
    const auto exe = ExecutablePath();
    const std::string app_id =
        exe.stem().string() + "_" + std::to_string(std::hash<std::string>{}(exe.string()));
    auto dir = std::filesystem::path(g_get_user_config_dir()) / "dynamic_app_icon_changer" / app_id;
    std::error_code ec;
    std::filesystem::create_directories(dir, ec);
    return dir / "prefs.ini";
  }

  std::optional<std::string> ApplyIcon(const std::string& icon_name) override {
    const auto base = dai::IconsDirectory(ExecutablePath()) / icon_name;
    GdkPixbuf* pixbuf = nullptr;
    for (const char* ext : {"", ".png", ".svg", ".ico"}) {
      const std::string path = base.string() + ext;
      if (!std::filesystem::is_regular_file(path)) continue;
      pixbuf = gdk_pixbuf_new_from_file(path.c_str(), nullptr);
      if (pixbuf) break;
    }
    if (!pixbuf) {
      return "ICON_NOT_FOUND\nNo image named '" + icon_name +
             "' (.png/.svg/.ico) was found under assets/icons/.";
    }
    FlPluginRegistrar* registrar = registrar_;
    RunOnMain([registrar, pixbuf] {
      if (GtkWindow* window = Window(registrar)) gtk_window_set_icon(window, pixbuf);
      g_object_unref(pixbuf);
    });
    return std::nullopt;
  }

  void ResetIcon() override {
    FlPluginRegistrar* registrar = registrar_;
    RunOnMain([registrar] {
      if (GtkWindow* window = Window(registrar)) gtk_window_set_icon(window, nullptr);
    });
  }

 private:
  static GtkWindow* Window(FlPluginRegistrar* registrar) {
    FlView* view = fl_plugin_registrar_get_view(registrar);
    if (!view) return nullptr;
    GtkWidget* toplevel = gtk_widget_get_toplevel(GTK_WIDGET(view));
    return GTK_IS_WINDOW(toplevel) ? GTK_WINDOW(toplevel) : nullptr;
  }

  FlPluginRegistrar* registrar_;
};

}  // namespace

static void dynamic_app_icon_changer_plugin_dispose(GObject* object) {
  dai::UninstallPlatform();
  G_OBJECT_CLASS(dynamic_app_icon_changer_plugin_parent_class)->dispose(object);
}

static void dynamic_app_icon_changer_plugin_class_init(DynamicAppIconChangerPluginClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = dynamic_app_icon_changer_plugin_dispose;
}

static void dynamic_app_icon_changer_plugin_init(DynamicAppIconChangerPlugin* self) {}

void dynamic_app_icon_changer_plugin_register_with_registrar(FlPluginRegistrar* registrar) {
  // Installing the platform also re-applies any persisted icon / due schedule.
  dai::InstallPlatform(std::make_unique<LinuxIconPlatform>(registrar));
  // Tie the plugin's lifetime to the registrar so dispose() uninstalls it.
  g_object_set_data_full(G_OBJECT(registrar), "dynamic_app_icon_changer_plugin",
                         g_object_new(dynamic_app_icon_changer_plugin_get_type(), nullptr),
                         g_object_unref);
}
