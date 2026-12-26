package com.srkstudios.dynamic_app_icon_changer

import android.app.Activity
import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.util.Log

/**
 * The target of the launcher aliases. Android closes a task when the alias that
 * started it is disabled, so this opens the main activity under its own name.
 */
class IconEntryActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        try {
            val mainActivity = MainActivityResolver.resolve(this)
            // Covers icons changed by a schedule while the app was closed.
            ActiveIconAppearance.applySplashTheme(this)
            if (!bringToFront(mainActivity)) startMainActivity(mainActivity)
        } finally {
            finish()
        }
    }

    /** Brings the running task forward, keeping all its screens. */
    private fun bringToFront(mainActivity: String): Boolean {
        if (intent.action != Intent.ACTION_MAIN) return false
        return try {
            val activityManager = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
            val task = activityManager.appTasks.firstOrNull {
                it.taskInfo.baseActivity?.className == mainActivity
            }
            task?.moveToFront()
            task != null
        } catch (e: Exception) {
            Log.w("DynamicAppIconChanger", "bringToFront: ${e.message}")
            false
        }
    }

    private fun startMainActivity(mainActivity: String) {
        // Copy the intent so extras (used by `flutter run`) are kept.
        val forward = Intent(intent)
        forward.setClassName(this, mainActivity)
        forward.selector = null
        forward.flags = Intent.FLAG_ACTIVITY_NEW_TASK
        startActivity(forward)
    }
}
