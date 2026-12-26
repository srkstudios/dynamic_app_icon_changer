package com.srkstudios.dynamic_app_icon_changer

import android.content.pm.PackageManager
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNull

internal class IconStateManagerTest {
    private val on = PackageManager.COMPONENT_ENABLED_STATE_ENABLED
    private val off = PackageManager.COMPONENT_ENABLED_STATE_DISABLED
    private val default = PackageManager.COMPONENT_ENABLED_STATE_DEFAULT

    // The manifest default is in the middle, so order cannot pass by luck.
    private val aliases = linkedMapOf("app.Blue" to false, "app.Default" to true, "app.Red" to false)

    @Test
    fun switchingTurnsTheNewAliasOnFirst() {
        assertEquals(
            listOf("app.Red" to on, "app.Blue" to off, "app.Default" to off),
            IconStateManager.planAliasStates(aliases, "app.Red"),
        )
    }

    @Test
    fun resettingRestoresTheManifestDefaultFirst() {
        assertEquals(
            listOf("app.Default" to default, "app.Blue" to default, "app.Red" to default),
            IconStateManager.planAliasStates(aliases, null),
        )
    }

    @Test
    fun unknownTargetNeverDisablesEverything() {
        assertFailsWith<IllegalArgumentException> {
            IconStateManager.planAliasStates(aliases, "app.Removed")
        }
    }

    @Test
    fun savedIconIsKeptWhileItExists() {
        assertEquals("Red", IconStateManager.existingIcon("Red", aliases.keys, "app"))
    }

    @Test
    fun removedIconFallsBackToDefault() {
        assertNull(IconStateManager.existingIcon("Removed", aliases.keys, "app"))
        assertNull(IconStateManager.existingIcon(null, aliases.keys, "app"))
    }
}
