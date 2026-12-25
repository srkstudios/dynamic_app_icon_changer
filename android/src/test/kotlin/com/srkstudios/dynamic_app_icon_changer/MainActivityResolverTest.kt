package com.srkstudios.dynamic_app_icon_changer

import com.srkstudios.dynamic_app_icon_changer.MainActivityResolver.Candidate
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertTrue

internal class MainActivityResolverTest {
    private val pkg = "com.example.app"

    private fun choose(vararg candidates: Candidate, override: String? = null) =
        MainActivityResolver.choose(candidates.toList(), override, pkg)

    @Test
    fun overrideWins() {
        val chosen = choose(Candidate("$pkg.MainActivity", true), override = "other.pkg.Home")
        assertEquals("other.pkg.Home", chosen)
    }

    @Test
    fun overrideWithLeadingDotIsResolvedAgainstPackage() {
        assertEquals("$pkg.Home", choose(override = ".Home"))
    }

    @Test
    fun singleNormalThemeActivityIsChosen() {
        val chosen = choose(Candidate("$pkg.MainActivity", false), Candidate("$pkg.Home", true))
        assertEquals("$pkg.Home", chosen)
    }

    @Test
    fun fallsBackToMainActivityByName() {
        val chosen = choose(Candidate("$pkg.Other", false), Candidate("$pkg.MainActivity", false))
        assertEquals("$pkg.MainActivity", chosen)
    }

    @Test
    fun ambiguousCaseThrowsAndNamesTheMetaDataKey() {
        val error = assertFailsWith<IllegalStateException> {
            choose(Candidate("$pkg.First", true), Candidate("$pkg.Second", true))
        }
        assertTrue(error.message!!.contains(MainActivityResolver.META_DATA_KEY))
    }
}
