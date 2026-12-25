package com.srkstudios.dynamic_app_icon_changer

import android.app.Activity
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding

/**
 * Minimal Flutter plugin shim.
 *
 * All Dart → Android calls go straight to [DynamicIconBridge] over JNI, so
 * there is no MethodChannel. This class only exists so Flutter runs icon-state
 * recovery when an engine attaches (e.g. after an app update), and to tell
 * [ActiveIconAppearance] which activity is showing Flutter.
 */
class DynamicAppIconChangerPlugin : FlutterPlugin, ActivityAware {
    private var activity: Activity? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        DynamicIconBridge.onEngineAttached(binding.applicationContext)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) = Unit

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
        ActiveIconAppearance.attach(binding.activity)
    }

    override fun onDetachedFromActivity() {
        activity?.let(ActiveIconAppearance::detach)
        activity = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        onAttachedToActivity(binding)

    override fun onDetachedFromActivityForConfigChanges() = onDetachedFromActivity()
}
