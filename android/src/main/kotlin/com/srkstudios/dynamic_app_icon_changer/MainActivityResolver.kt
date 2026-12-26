package com.srkstudios.dynamic_app_icon_changer

import android.content.Context
import android.content.pm.PackageManager

internal object MainActivityResolver {
    const val META_DATA_KEY = "com.srkstudios.dynamic_app_icon_changer.MAIN_ACTIVITY"
    private const val NORMAL_THEME_KEY = "io.flutter.embedding.android.NormalTheme"

    data class Candidate(val name: String, val hasNormalTheme: Boolean)

    @Suppress("DEPRECATION")
    fun resolve(context: Context): String {
        val pm = context.packageManager
        val pkg = context.packageName
        val override = pm.getApplicationInfo(pkg, PackageManager.GET_META_DATA)
            .metaData?.getString(META_DATA_KEY)
        val flags = PackageManager.GET_ACTIVITIES or PackageManager.GET_META_DATA or
            PackageManager.MATCH_DISABLED_COMPONENTS
        val candidates = pm.getPackageInfo(pkg, flags).activities.orEmpty()
            .filter { it.targetActivity == null && it.name != IconEntryActivity::class.java.name }
            .map { Candidate(it.name, it.metaData?.containsKey(NORMAL_THEME_KEY) == true) }
        return choose(candidates, override, pkg)
    }

    fun choose(candidates: List<Candidate>, override: String?, pkg: String): String {
        if (!override.isNullOrEmpty()) {
            return if (override.startsWith(".")) pkg + override else override
        }
        val match = candidates.singleOrNull { it.hasNormalTheme }
            ?: candidates.singleOrNull { it.name.substringAfterLast('.') == "MainActivity" }
        return checkNotNull(match) {
            "Cannot find the main activity. Add <meta-data android:name=\"$META_DATA_KEY\" " +
                "android:value=\"your.package.MainActivity\"/> inside <application> " +
                "in AndroidManifest.xml."
        }.name
    }
}
