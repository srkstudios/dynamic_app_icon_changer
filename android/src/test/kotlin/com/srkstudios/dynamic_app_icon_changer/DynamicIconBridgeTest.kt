package com.srkstudios.dynamic_app_icon_changer

import android.content.Context
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertTrue
import org.mockito.Mockito

internal class DynamicIconBridgeTest {
    @Test
    fun registerProtectedComponentsRejectsMismatchedArrays() {
        val context = Mockito.mock(Context::class.java)
        val error = assertFailsWith<DynamicIconError> {
            DynamicIconBridge.registerProtectedComponents(
                context, arrayOf("a.B", "c.D"), arrayOf("enabled"),
            )
        }
        assertEquals("INVALID_ARGUMENTS", error.code)
    }

    @Test
    fun dynamicIconErrorCarriesCodeAndMessage() {
        val error = DynamicIconError("ICON_NOT_FOUND", "missing")
        assertEquals("ICON_NOT_FOUND", error.code)
        assertEquals("missing", error.reason)
        assertEquals("ICON_NOT_FOUND: missing", error.message)
    }

    @Test
    fun ownAliasIsAccepted() {
        assertTrue(DynamicIconBridge.isOwnLauncherAlias("com.app.IconBlue", "com.app.MainActivity", "com.app"))
    }

    @Test
    fun foreignLibraryAliasIsRejected() {
        assertFalse(DynamicIconBridge.isOwnLauncherAlias("leakcanary.LauncherAlias", "leakcanary.LeakActivity", "com.app"))
    }

    @Test
    fun plainActivityIsRejected() {
        assertFalse(DynamicIconBridge.isOwnLauncherAlias("com.app.MainActivity", null, "com.app"))
    }

    @Test
    fun packageSharingOnlyAPrefixIsRejected() {
        assertFalse(DynamicIconBridge.isOwnLauncherAlias("com.apple.X", "com.apple.MainActivity", "com.app"))
    }
}
