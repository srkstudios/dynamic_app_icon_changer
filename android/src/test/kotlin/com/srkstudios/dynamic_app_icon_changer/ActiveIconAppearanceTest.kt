package com.srkstudios.dynamic_app_icon_changer

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

internal class ActiveIconAppearanceTest {
    private val default = "com.app.DefaultIcon"
    private val blue = "com.app.IconBlue"

    @Test
    fun savedIconWinsWhenSeveralAreEnabled() {
        assertEquals(blue, ActiveIconAppearance.pickActiveAlias(listOf(default, blue), blue))
    }

    @Test
    fun firstEnabledAliasIsUsedWithoutASavedMatch() {
        assertEquals(default, ActiveIconAppearance.pickActiveAlias(listOf(default, blue), null))
        assertEquals(default, ActiveIconAppearance.pickActiveAlias(listOf(default), blue))
    }

    @Test
    fun noEnabledAliasGivesNone() {
        assertNull(ActiveIconAppearance.pickActiveAlias(emptyList(), blue))
    }

    @Test
    fun splashIsLeftAloneWhenNoAliasDeclaresATheme() {
        assertNull(ActiveIconAppearance.chooseSplashTheme(mapOf(default to 0, blue to 0), blue))
        assertNull(ActiveIconAppearance.chooseSplashTheme(emptyMap(), null))
    }

    @Test
    fun activeAliasThemeIsUsed() {
        assertEquals(7, ActiveIconAppearance.chooseSplashTheme(mapOf(default to 0, blue to 7), blue))
    }

    @Test
    fun splashIsResetWhenTheActiveAliasHasNoTheme() {
        val themes = mapOf(default to 0, blue to 7)
        assertEquals(0, ActiveIconAppearance.chooseSplashTheme(themes, default))
        assertEquals(0, ActiveIconAppearance.chooseSplashTheme(themes, null))
    }
}
