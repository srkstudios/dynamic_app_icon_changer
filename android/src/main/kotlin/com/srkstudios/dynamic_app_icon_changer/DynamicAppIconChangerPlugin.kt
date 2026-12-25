package com.srkstudios.dynamic_app_icon_changer

import io.flutter.embedding.engine.plugins.FlutterPlugin

/**
 * Minimal Flutter plugin shim.
 *
 * All Dart → Android calls go straight to [DynamicIconBridge] over JNI, so
 * there is no MethodChannel. This class only exists so Flutter runs icon-state
 * recovery when an engine attaches (e.g. after an app update).
 */
class DynamicAppIconChangerPlugin : FlutterPlugin {
    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        DynamicIconBridge.onEngineAttached(binding.applicationContext)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) = Unit
}
