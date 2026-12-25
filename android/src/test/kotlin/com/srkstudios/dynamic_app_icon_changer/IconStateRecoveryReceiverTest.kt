package com.srkstudios.dynamic_app_icon_changer

import android.content.Intent
import android.content.pm.ApplicationInfo
import kotlin.test.Test
import kotlin.test.assertFalse
import kotlin.test.assertTrue

internal class IconStateRecoveryReceiverTest {
    private val debuggable = ApplicationInfo.FLAG_DEBUGGABLE

    private fun shouldEnable(action: String, flags: Int) =
        IconStateRecoveryReceiver.shouldEnableDefaultAlias(action, flags)

    @Test
    fun debuggableAppEnablesDefaultAliasOnPackageReplaced() {
        assertTrue(shouldEnable(Intent.ACTION_MY_PACKAGE_REPLACED, debuggable))
    }

    @Test
    fun releaseAppDoesNotEnableDefaultAliasOnPackageReplaced() {
        assertFalse(shouldEnable(Intent.ACTION_MY_PACKAGE_REPLACED, 0))
    }

    @Test
    fun bootDoesNotEnableDefaultAlias() {
        assertFalse(shouldEnable(Intent.ACTION_BOOT_COMPLETED, debuggable))
    }
}
