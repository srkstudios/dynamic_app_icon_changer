package com.srkstudios.dynamic_app_icon_changer

import android.app.Activity
import android.app.ActivityManager
import android.app.Application
import android.content.ComponentName
import android.content.Context
import android.content.pm.ActivityInfo
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.os.Build
import android.os.Bundle
import android.util.Log
import androidx.annotation.RequiresApi
import java.lang.ref.WeakReference

/** Keeps the Recents icon and the splash screen in step with the active launcher alias. */
internal object ActiveIconAppearance {
    private const val TAG = "DynamicAppIconChanger"
    private const val SPLASH_THEME_KEY = "com.srkstudios.dynamic_app_icon_changer.SPLASH_THEME"
    private const val ICON_SIZE = 192

    private var attached: WeakReference<Activity>? = null
    private var registeredOn: Application? = null
    private val iconCache = HashMap<String, Bitmap>()

    private val callbacks = object : Application.ActivityLifecycleCallbacks {
        // Flutter's Title widget replaces the task description, which drops the icon.
        override fun onActivityPaused(activity: Activity) {
            if (activity === attached?.get()) applyRecentsIcon(activity)
        }

        override fun onActivityCreated(activity: Activity, savedInstanceState: Bundle?) = Unit
        override fun onActivityStarted(activity: Activity) = Unit
        override fun onActivityResumed(activity: Activity) = Unit
        override fun onActivityStopped(activity: Activity) = Unit
        override fun onActivitySaveInstanceState(activity: Activity, outState: Bundle) = Unit
        override fun onActivityDestroyed(activity: Activity) = Unit
    }

    fun attach(activity: Activity) = safely("attach") {
        attached = WeakReference(activity)
        if (registeredOn == null) {
            activity.application.registerActivityLifecycleCallbacks(callbacks)
            registeredOn = activity.application
        }
    }

    fun detach(activity: Activity) = safely("detach") {
        if (attached?.get() === activity) {
            attached = null
            registeredOn?.unregisterActivityLifecycleCallbacks(callbacks)
            registeredOn = null
        }
    }

    /** Call after every icon change. Does nothing without an activity. */
    fun refresh(context: Context) = safely("refresh") {
        val activity = attached?.get() ?: return@safely
        activity.runOnUiThread {
            applyRecentsIcon(activity)
            applySplashTheme(activity)
        }
    }

    fun applySplashTheme(activity: Activity) = safely("applySplashTheme") {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) setSplashTheme(activity)
    }

    /** [preferred] if it is enabled, otherwise the first enabled alias. */
    internal fun pickActiveAlias(enabled: List<String>, preferred: String?): String? =
        if (preferred != null && preferred in enabled) preferred else enabled.firstOrNull()

    /**
     * [themes] maps every own alias to its splash theme, or `0` for none.
     * Returns `null` to leave the splash theme alone, or `0` to reset it.
     */
    internal fun chooseSplashTheme(themes: Map<String, Int>, active: String?): Int? =
        if (themes.values.all { it == 0 }) null else themes[active] ?: 0

    @RequiresApi(Build.VERSION_CODES.S)
    private fun setSplashTheme(activity: Activity) {
        val aliases = DynamicIconBridge.getLauncherAliases(
            activity.packageManager, activity.packageName, PackageManager.GET_META_DATA,
        )
        val themes = aliases.associate { it.name to (it.metaData?.getInt(SPLASH_THEME_KEY) ?: 0) }
        val theme = chooseSplashTheme(themes, activeAlias(activity, aliases)?.name) ?: return
        activity.splashScreen.setSplashScreenTheme(theme)
    }

    private fun activeAlias(context: Context, aliases: List<ActivityInfo>): ActivityInfo? {
        val pm = context.packageManager
        val pkg = context.packageName
        val enabled = aliases.filter {
            when (pm.getComponentEnabledSetting(ComponentName(pkg, it.name))) {
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED -> true
                PackageManager.COMPONENT_ENABLED_STATE_DEFAULT -> it.enabled
                else -> false
            }
        }
        val preferred = IconStateManager.getActiveIcon(context)?.let { "$pkg.$it" }
        val name = pickActiveAlias(enabled.map { it.name }, preferred)
        return enabled.firstOrNull { it.name == name }
    }

    // The launcher ignores resource icons here, so only the Bitmap constructor works.
    @Suppress("DEPRECATION")
    private fun applyRecentsIcon(activity: Activity) = safely("applyRecentsIcon") {
        val pm = activity.packageManager
        val aliases = DynamicIconBridge.getLauncherAliases(pm, activity.packageName)
        val alias = activeAlias(activity, aliases) ?: return@safely
        val icon = iconCache.getOrPut(alias.name) {
            val bitmap = Bitmap.createBitmap(ICON_SIZE, ICON_SIZE, Bitmap.Config.ARGB_8888)
            val drawable = alias.loadIcon(pm)
            drawable.setBounds(0, 0, ICON_SIZE, ICON_SIZE)
            drawable.draw(Canvas(bitmap))
            bitmap
        }

        val activityManager = activity.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        val current = activityManager.appTasks.map { it.taskInfo }.firstOrNull {
            val taskId = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) it.taskId else it.persistentId
            taskId == activity.taskId
        }?.taskDescription
        // The constructor throws on a translucent color.
        val color = current?.primaryColor?.takeIf { it ushr 24 == 0xFF } ?: 0
        activity.setTaskDescription(ActivityManager.TaskDescription(current?.label, icon, color))
    }

    private inline fun safely(step: String, block: () -> Unit) {
        try {
            block()
        } catch (e: Exception) {
            Log.w(TAG, "$step: ${e.message}")
        }
    }
}
