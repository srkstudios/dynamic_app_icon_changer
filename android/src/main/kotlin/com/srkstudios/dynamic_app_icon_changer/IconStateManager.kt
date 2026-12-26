package com.srkstudios.dynamic_app_icon_changer

import android.content.ComponentName
import android.content.Context
import android.content.SharedPreferences
import android.content.pm.ActivityInfo
import android.content.pm.PackageManager
import android.os.Build
import android.util.Log
import org.json.JSONArray
import org.json.JSONObject

internal object IconStateManager {

    private const val TAG = "IconStateManager"
    private const val PREFS_NAME = "com.srkstudios.dynamic_app_icon_changer"
    private const val KEY_ACTIVE_ICON = "active_icon_name"
    private const val KEY_MAIN_ACTIVITY = "main_activity_class"
    private const val KEY_PROTECTED_COMPONENTS = "protected_components"
    private const val KEY_DEFAULT_ALIAS = "default_alias_short_name"

    // Schedule keys
    private const val KEY_SCHEDULE_ICON = "schedule_icon_name"
    private const val KEY_SCHEDULE_START = "schedule_start_millis"
    private const val KEY_SCHEDULE_END = "schedule_end_millis"

    private fun prefs(context: Context): SharedPreferences =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    private fun stateName(state: Int): String = when (state) {
        PackageManager.COMPONENT_ENABLED_STATE_DEFAULT -> "DEFAULT"
        PackageManager.COMPONENT_ENABLED_STATE_ENABLED -> "ENABLED"
        PackageManager.COMPONENT_ENABLED_STATE_DISABLED -> "DISABLED"
        PackageManager.COMPONENT_ENABLED_STATE_DISABLED_USER -> "DISABLED_USER"
        PackageManager.COMPONENT_ENABLED_STATE_DISABLED_UNTIL_USED -> "DISABLED_UNTIL_USED"
        else -> "UNKNOWN($state)"
    }

    fun saveActiveIcon(context: Context, iconName: String?) {
        prefs(context).edit().apply {
            if (iconName == null) remove(KEY_ACTIVE_ICON) else putString(KEY_ACTIVE_ICON, iconName)
            apply()
        }
    }

    fun getActiveIcon(context: Context): String? =
        prefs(context).getString(KEY_ACTIVE_ICON, null)

    fun saveMainActivity(context: Context, className: String) {
        prefs(context).edit()
            .putString(KEY_MAIN_ACTIVITY, className)
            .apply()
    }

    fun getMainActivity(context: Context): String? =
        prefs(context).getString(KEY_MAIN_ACTIVITY, null)

    /** Persist the short name of the manifest-default alias (the one with enabled="true"). */
    fun saveDefaultAlias(context: Context, shortName: String) {
        prefs(context).edit()
            .putString(KEY_DEFAULT_ALIAS, shortName)
            .apply()
    }

    /** Read the persisted default alias short name. */
    fun getDefaultAlias(context: Context): String? =
        prefs(context).getString(KEY_DEFAULT_ALIAS, null)

    /**
     * Ensures the manifest-default alias is enabled.
     *
     * Called on MY_PACKAGE_REPLACED in debuggable builds only, so that
     * `flutter run` / `adb am start` can launch the app via the default alias.
     * The launcher shows both icons until engine-attach recovery runs when the
     * app is opened.
     */
    fun enableDefaultAlias(context: Context) {
        val defaultAlias = getDefaultAlias(context) ?: return
        val pkg = context.packageName
        val pm = context.packageManager
        val component = ComponentName(pkg, "$pkg.$defaultAlias")
        Log.d(TAG, "enableDefaultAlias: enabling $defaultAlias for flutter run / adb compatibility")
        normalizeComponentState(pm, component, PackageManager.COMPONENT_ENABLED_STATE_ENABLED)
    }

    // ── Schedule ──────────────────────────────────────────────────────

    /**
     * Persists a scheduled icon change.
     *
     * @param iconName   The icon alias short name to activate.
     * @param startMillis Start time in epoch millis (0 = immediate).
     * @param endMillis   End time in epoch millis — icon resets to default after this.
     */
    fun saveSchedule(context: Context, iconName: String, startMillis: Long, endMillis: Long) {
        prefs(context).edit()
            .putString(KEY_SCHEDULE_ICON, iconName)
            .putLong(KEY_SCHEDULE_START, startMillis)
            .putLong(KEY_SCHEDULE_END, endMillis)
            .apply()
        Log.i(TAG, "saveSchedule: icon=$iconName, start=$startMillis, end=$endMillis")
    }

    /** Clears any persisted schedule. */
    fun clearSchedule(context: Context) {
        prefs(context).edit()
            .remove(KEY_SCHEDULE_ICON)
            .remove(KEY_SCHEDULE_START)
            .remove(KEY_SCHEDULE_END)
            .apply()
        Log.i(TAG, "clearSchedule: schedule cleared")
    }

    /** Returns (iconName, startMillis, endMillis) or null if no schedule exists. */
    fun getSchedule(context: Context): Triple<String, Long, Long>? {
        val p = prefs(context)
        val iconName = p.getString(KEY_SCHEDULE_ICON, null) ?: return null
        val startMillis = p.getLong(KEY_SCHEDULE_START, 0L)
        val endMillis = p.getLong(KEY_SCHEDULE_END, 0L)
        if (endMillis == 0L) return null
        return Triple(iconName, startMillis, endMillis)
    }

    /**
     * Checks if a schedule has expired and resets the icon to default if so.
     * Also, if a schedule's start time has arrived but the icon hasn't been
     * set yet, this method sets it.
     *
     * @return true if a schedule action was taken (set or reset).
     */
    fun checkAndApplySchedule(context: Context): Boolean {
        val schedule = getSchedule(context) ?: return false
        val (iconName, startMillis, endMillis) = schedule
        val now = System.currentTimeMillis()

        if (now >= endMillis) {
            // Schedule expired — reset to default
            Log.i(TAG, "checkAndApplySchedule: schedule expired, resetting to default")
            clearSchedule(context)
            // Reset icon to default (all aliases to DEFAULT state)
            resetToDefault(context)
            return true
        }

        if (startMillis == 0L || now >= startMillis) {
            // Within the active window — ensure the scheduled icon is set
            val currentIcon = getActiveIcon(context)
            if (currentIcon != iconName) {
                Log.i(TAG, "checkAndApplySchedule: activating scheduled icon '$iconName'")
                applyIcon(context, iconName)
                return true
            }
        }

        return false
    }

    /**
     * Applies a specific icon by enabling its alias and disabling all others.
     * This is used by the schedule system — it does NOT go through the full
     * plugin path (no blacklist check, no relaunch).
     *
     * If an app update removed the icon, the schedule is dropped and the
     * current icon is kept.
     */
    fun applyIcon(context: Context, iconName: String) {
        val aliases = DynamicIconBridge.refreshAliasMetadata(context)
        if (aliases.isEmpty()) {
            Log.w(TAG, "applyIcon: no aliases found, cannot apply")
            return
        }
        if (aliases.none { it.name == "${context.packageName}.$iconName" }) {
            Log.w(TAG, "applyIcon: '$iconName' no longer exists, dropping its schedule")
            DynamicIconBridge.cancelScheduleAlarms(context)
            clearSchedule(context)
            return
        }

        switchAliases(context, aliases, iconName)
        ensureMainActivityEnabled(context)
        saveActiveIcon(context, iconName)
        restoreProtectedComponents(context)
        Log.i(TAG, "applyIcon: applied icon '$iconName'")
        ActiveIconAppearance.refresh(context)
    }

    /** Resets all aliases to DEFAULT state (manifest defaults). */
    fun resetToDefault(context: Context) {
        val aliases = DynamicIconBridge.refreshAliasMetadata(context)

        switchAliases(context, aliases, null)
        ensureMainActivityEnabled(context)
        saveActiveIcon(context, null)
        restoreProtectedComponents(context)
        Log.i(TAG, "resetToDefault: all ${aliases.size} aliases reset to DEFAULT")
        ActiveIconAppearance.refresh(context)
    }

    // ── Protected Components ──────────────────────────────────────────

    /**
     * Persists the list of protected components as a JSON string.
     *
     * Each entry in [components] is a map with keys `className` (String) and
     * `desiredState` (String: "enabled", "disabled", or "defaultState").
     */
    fun saveProtectedComponents(context: Context, components: List<Map<String, Any>>) {
        val jsonArray = JSONArray()
        for (component in components) {
            val obj = JSONObject()
            obj.put("className", component["className"] as String)
            obj.put("desiredState", component["desiredState"] as String)
            jsonArray.put(obj)
        }
        prefs(context).edit()
            .putString(KEY_PROTECTED_COMPONENTS, jsonArray.toString())
            .apply()
        Log.i(TAG, "saveProtectedComponents: saved ${components.size} protected components")
    }

    /**
     * Returns the persisted list of protected components, or an empty list
     * if none have been registered.
     */
    fun getProtectedComponents(context: Context): List<Pair<String, String>> {
        val json = prefs(context).getString(KEY_PROTECTED_COMPONENTS, null)
            ?: return emptyList()

        return try {
            val array = JSONArray(json)
            (0 until array.length()).map { i ->
                val obj = array.getJSONObject(i)
                Pair(obj.getString("className"), obj.getString("desiredState"))
            }
        } catch (e: Exception) {
            Log.e(TAG, "Failed to parse protected components JSON", e)
            emptyList()
        }
    }

    /**
     * Restores every registered protected component to its desired enabled
     * state. Safe to call even if no components are registered (no-op).
     */
    fun restoreProtectedComponents(context: Context) {
        val components = getProtectedComponents(context)
        if (components.isEmpty()) return

        Log.d(TAG, "restoreProtectedComponents: restoring ${components.size} components")
        val pm = context.packageManager
        val pkg = context.packageName

        for ((className, desiredState) in components) {
            try {
                val component = ComponentName(pkg, className)
                val pmState = when (desiredState) {
                    "enabled" -> PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                    "disabled" -> PackageManager.COMPONENT_ENABLED_STATE_DISABLED
                    "defaultState" -> PackageManager.COMPONENT_ENABLED_STATE_DEFAULT
                    else -> {
                        Log.w(TAG, "Unknown desiredState '$desiredState' for $className, skipping")
                        continue
                    }
                }
                normalizeComponentState(pm, component, pmState)
            } catch (e: Exception) {
                Log.e(TAG, "Failed to restore protected component $className", e)
            }
        }
        Log.i(TAG, "restoreProtectedComponents: completed for ${components.size} components")
    }

    // ── Component State Helpers ───────────────────────────────────────

    /**
     * The state each alias needs so that only [target] shows, or the manifest
     * default when [target] is `null`. [aliases] maps full class names to their
     * manifest `enabled` value.
     *
     * The alias being turned on comes first, so a switch that is interrupted
     * never leaves the app without a launcher icon.
     */
    internal fun planAliasStates(aliases: Map<String, Boolean>, target: String?): List<Pair<String, Int>> {
        // Disabling everything would remove the app from the launcher.
        require(target == null || target in aliases) { "Unknown alias: $target" }
        return aliases.entries
            .sortedByDescending { (name, enabled) -> if (target == null) enabled else name == target }
            .map { (name, _) ->
                name to when (target) {
                    null -> PackageManager.COMPONENT_ENABLED_STATE_DEFAULT
                    name -> PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                    else -> PackageManager.COMPONENT_ENABLED_STATE_DISABLED
                }
            }
    }

    /** Shows only [iconName], or the manifest default when `null`. */
    fun switchAliases(context: Context, aliases: List<ActivityInfo>, iconName: String?) {
        val pm = context.packageManager
        val pkg = context.packageName
        val changes = planAliasStates(aliases.associate { it.name to it.enabled }, iconName?.let { "$pkg.$it" })
            .map { (name, state) -> ComponentName(pkg, name) to state }
            .filter { (component, state) -> pm.getComponentEnabledSetting(component) != state }
        if (changes.isEmpty()) return

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            Log.i(TAG, "switchAliases: " + changes.joinToString { (component, state) ->
                "${component.shortClassName} -> ${stateName(state)}"
            })
            // Applies every change in one call.
            pm.setComponentEnabledSettings(changes.map { (component, state) ->
                PackageManager.ComponentEnabledSetting(component, state, PackageManager.DONT_KILL_APP)
            })
        } else {
            for ((component, state) in changes) normalizeComponentState(pm, component, state)
        }
    }

    fun normalizeComponentState(
        pm: PackageManager,
        componentName: ComponentName,
        desiredState: Int
    ) {
        val current = pm.getComponentEnabledSetting(componentName)
        if (current != desiredState) {
            Log.i(TAG, "normalizeComponentState: ${componentName.shortClassName} " +
                    "${stateName(current)} -> ${stateName(desiredState)}")
            pm.setComponentEnabledSetting(
                componentName,
                desiredState,
                PackageManager.DONT_KILL_APP
            )
        }
    }

    fun ensureMainActivityEnabled(context: Context) {
        val mainClass = getMainActivity(context) ?: return
        Log.d(TAG, "ensureMainActivityEnabled: ensuring $mainClass is enabled")
        val pm = context.packageManager
        val component = ComponentName(context.packageName, mainClass)
        normalizeComponentState(pm, component, PackageManager.COMPONENT_ENABLED_STATE_ENABLED)
    }

    /** [saved] if the app still declares that alias, otherwise `null` (the default icon). */
    internal fun existingIcon(saved: String?, aliasNames: Collection<String>, pkg: String): String? =
        saved?.takeIf { "$pkg.$it" in aliasNames }

    fun recover(context: Context) {
        // Read from the installed manifest: after an app update, the saved names
        // still describe the previous version.
        val aliases = DynamicIconBridge.refreshAliasMetadata(context)
        if (aliases.isEmpty()) {
            Log.d(TAG, "recover: no aliases found, nothing to recover")
            return
        }

        val savedIcon = getActiveIcon(context)
        val activeIcon = existingIcon(savedIcon, aliases.map { it.name }, context.packageName)
        Log.d(TAG, "recover: activeIcon=${activeIcon ?: "default"}, aliasCount=${aliases.size}")
        if (activeIcon != savedIcon) {
            Log.w(TAG, "recover: saved icon '$savedIcon' no longer exists, resetting to default")
            saveActiveIcon(context, null)
        }

        switchAliases(context, aliases, activeIcon)
        ensureMainActivityEnabled(context)

        // Also restore protected components during recovery
        restoreProtectedComponents(context)

        // Check if a schedule needs action (expired or needs activation)
        checkAndApplySchedule(context)

        Log.i(TAG, "recover: recovery completed for ${aliases.size} aliases")
    }
}
