#include "desktop_icon_core.h"

#include <chrono>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <map>
#include <mutex>

#include "dynamic_app_icon_changer_ffi.h"

namespace dai {
namespace {

constexpr const char* kActiveIconKey = "active_icon_name";
constexpr const char* kScheduleIconKey = "schedule_icon_name";
constexpr const char* kScheduleStartKey = "schedule_start_millis";
constexpr const char* kScheduleEndKey = "schedule_end_millis";

std::mutex g_mutex;
std::unique_ptr<DesktopIconPlatform> g_platform;

using Prefs = std::map<std::string, std::string>;

int64_t NowMillis() {
  return std::chrono::duration_cast<std::chrono::milliseconds>(
             std::chrono::system_clock::now().time_since_epoch())
      .count();
}

int64_t ParseMillis(const std::string& value) {
  try {
    return std::stoll(value);
  } catch (...) {
    return 0;
  }
}

// Simple key=value file, compatible with the 0.0.4 MethodChannel versions.
Prefs ReadPrefs() {
  Prefs prefs;
  std::ifstream in(g_platform->PrefsPath());
  std::string line;
  while (std::getline(in, line)) {
    auto pos = line.find('=');
    if (pos != std::string::npos) prefs[line.substr(0, pos)] = line.substr(pos + 1);
  }
  return prefs;
}

void WritePrefs(const Prefs& prefs) {
  std::ofstream out(g_platform->PrefsPath(), std::ios::trunc);
  for (const auto& [k, v] : prefs) out << k << "=" << v << "\n";
}

std::optional<std::string> Get(const Prefs& prefs, const char* key) {
  auto it = prefs.find(key);
  if (it == prefs.end() || it->second.empty()) return std::nullopt;
  return it->second;
}

void ClearSchedule(Prefs& prefs) {
  prefs.erase(kScheduleIconKey);
  prefs.erase(kScheduleStartKey);
  prefs.erase(kScheduleEndKey);
}

char* Dup(const std::string& s) {
  char* out = static_cast<char*>(std::malloc(s.size() + 1));
  if (out) std::memcpy(out, s.c_str(), s.size() + 1);
  return out;
}

void Complete(DaiCompletion done, int64_t id, const std::optional<std::string>& error) {
  if (done) done(id, error ? Dup(*error) : nullptr);
}

// Activates a due schedule or clears an expired one. Returns true if prefs
// changed. Must be called with g_mutex held and a platform installed.
bool ReconcileSchedule(Prefs& prefs) {
  auto icon = Get(prefs, kScheduleIconKey);
  auto end_str = Get(prefs, kScheduleEndKey);
  if (!icon || !end_str) return false;

  const int64_t end = ParseMillis(*end_str);
  const int64_t start = ParseMillis(Get(prefs, kScheduleStartKey).value_or("0"));
  const int64_t now = NowMillis();

  if (now >= end) {
    ClearSchedule(prefs);
    prefs.erase(kActiveIconKey);
    g_platform->ResetIcon();
    return true;
  }
  if ((start == 0 || now >= start) && Get(prefs, kActiveIconKey) != icon) {
    if (!g_platform->ApplyIcon(*icon)) {
      prefs[kActiveIconKey] = *icon;
      return true;
    }
  }
  return false;
}

}  // namespace

void InstallPlatform(std::unique_ptr<DesktopIconPlatform> platform) {
  std::lock_guard<std::mutex> lock(g_mutex);
  g_platform = std::move(platform);
  auto prefs = ReadPrefs();
  if (ReconcileSchedule(prefs)) WritePrefs(prefs);
  // Window icons do not survive restarts: re-apply the recorded icon.
  if (auto active = Get(prefs, kActiveIconKey)) g_platform->ApplyIcon(*active);
}

void UninstallPlatform() {
  std::lock_guard<std::mutex> lock(g_mutex);
  g_platform.reset();
}

std::filesystem::path IconsDirectory(const std::filesystem::path& exe_path) {
  return exe_path.parent_path() / "data" / "flutter_assets" / "assets" / "icons";
}

}  // namespace dai

// ── C ABI ────────────────────────────────────────────────────────────────

using dai::g_mutex;
using dai::g_platform;

extern "C" {

DAI_EXPORT int32_t dai_supports_alternate_icons(void) { return 1; }

DAI_EXPORT char* dai_get_alternate_icon_name(void) {
  std::lock_guard<std::mutex> lock(g_mutex);
  if (!g_platform) return nullptr;
  auto active = dai::Get(dai::ReadPrefs(), dai::kActiveIconKey);
  return active ? dai::Dup(*active) : nullptr;
}

DAI_EXPORT void dai_set_alternate_icon_name(const char* icon_name, int64_t request_id,
                                            DaiCompletion done) {
  std::optional<std::string> error;
  {
    std::lock_guard<std::mutex> lock(g_mutex);
    if (!g_platform) {
      error = "UNAVAILABLE\nThe plugin is not attached to a window yet.";
    } else {
      auto prefs = dai::ReadPrefs();
      if (icon_name) {
        error = g_platform->ApplyIcon(icon_name);
        if (!error) prefs[dai::kActiveIconKey] = icon_name;
      } else {
        g_platform->ResetIcon();
        prefs.erase(dai::kActiveIconKey);
      }
      if (!error) dai::WritePrefs(prefs);
    }
  }
  dai::Complete(done, request_id, error);
}

DAI_EXPORT void dai_schedule_alternate_icon(const char* icon_name, int64_t start_ms,
                                            int64_t end_ms, int64_t request_id,
                                            DaiCompletion done) {
  std::optional<std::string> error;
  {
    std::lock_guard<std::mutex> lock(g_mutex);
    if (!g_platform) {
      error = "UNAVAILABLE\nThe plugin is not attached to a window yet.";
    } else if (!icon_name) {
      error = "INVALID_ARGUMENTS\niconName is required.";
    } else {
      auto prefs = dai::ReadPrefs();
      if (start_ms == 0 || dai::NowMillis() >= start_ms) {
        error = g_platform->ApplyIcon(icon_name);
        if (!error) prefs[dai::kActiveIconKey] = icon_name;
      }
      if (!error) {
        prefs[dai::kScheduleIconKey] = icon_name;
        prefs[dai::kScheduleStartKey] = std::to_string(start_ms);
        prefs[dai::kScheduleEndKey] = std::to_string(end_ms);
        dai::WritePrefs(prefs);
      }
    }
  }
  dai::Complete(done, request_id, error);
}

DAI_EXPORT void dai_cancel_scheduled_icon(int32_t reset_to_default, int64_t request_id,
                                          DaiCompletion done) {
  {
    std::lock_guard<std::mutex> lock(g_mutex);
    if (g_platform) {
      auto prefs = dai::ReadPrefs();
      dai::ClearSchedule(prefs);
      if (reset_to_default) {
        g_platform->ResetIcon();
        prefs.erase(dai::kActiveIconKey);
      }
      dai::WritePrefs(prefs);
    }
  }
  dai::Complete(done, request_id, std::nullopt);
}

DAI_EXPORT char* dai_get_active_schedule(int64_t* start_ms, int64_t* end_ms,
                                         int32_t* is_active) {
  std::lock_guard<std::mutex> lock(g_mutex);
  if (!g_platform) return nullptr;
  auto prefs = dai::ReadPrefs();
  if (dai::ReconcileSchedule(prefs)) dai::WritePrefs(prefs);

  auto icon = dai::Get(prefs, dai::kScheduleIconKey);
  auto end_str = dai::Get(prefs, dai::kScheduleEndKey);
  if (!icon || !end_str) return nullptr;

  const int64_t end = dai::ParseMillis(*end_str);
  const int64_t start = dai::ParseMillis(dai::Get(prefs, dai::kScheduleStartKey).value_or("0"));
  const int64_t now = dai::NowMillis();
  if (start_ms) *start_ms = start;
  if (end_ms) *end_ms = end;
  if (is_active) *is_active = (start == 0 || now >= start) && now < end ? 1 : 0;
  return dai::Dup(*icon);
}

// Desktop windows have no badge concept.
DAI_EXPORT void dai_set_badge_number(int64_t) {}
DAI_EXPORT int64_t dai_get_badge_number(void) { return 0; }

DAI_EXPORT void dai_free(void* ptr) { std::free(ptr); }

}  // extern "C"
