package com.leoho.buyledger.buildlogic

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

/** 模組分層表的單元測試 */
class ModuleLayersTest {

    // spectra-scenario: kmp-shared-module / A module depends on a higher layer / shared module table
    // spectra-scenario: kmp-shared-module / Inspecting module dependencies
    /** 驗證每個模組允許的依賴和分層規則的列表完全相同，表外的組合都不允許 */
    @Test
    fun violations_所有模組的組合_只允許列出的依賴() {
        // Given
        val belowData = setOf(":core-model", ":domain", ":capabilities")
        val belowBridge = belowData + ":data" + ":migration" + ":presentation" + ":network"
        val allowedDependencies = mapOf(
            ":core-model" to emptySet(),
            ":domain" to setOf(":core-model"),
            ":capabilities" to setOf(":core-model"),
            ":interop-probe" to setOf(":core-model"),
            ":data" to belowData,
            ":migration" to belowData + ":data",
            ":presentation" to belowData + ":data",
            ":network" to belowData + ":data",
            ":debug-support" to belowData + ":data",
            ":bridge" to belowBridge + ":interop-probe" + ":debug-support",
        )
        val modules = allowedDependencies.keys

        // When
        val actual = modules.associateWith { module ->
            modules.filterTo(mutableSetOf()) { target ->
                ModuleLayers.violations(mapOf(module to setOf(target))).isEmpty()
            }
        }

        // Then
        assertEquals<Map<String, Set<String>>>(allowedDependencies, actual)
    }

    // spectra-scenario: kmp-shared-module / A module depends on a higher layer
    /** 驗證依賴較高層或同一層時指出兩個模組 */
    @Test
    fun violations_依賴較高層或同一層_列出違規的依賴() {
        // Given
        val dependencies = mapOf(
            ":domain" to setOf(":data", ":capabilities"),
            ":presentation" to setOf(":migration"),
        )

        // When
        val violations = ModuleLayers.violations(dependencies)

        // Then
        val expected = listOf(
            ":domain 不可依賴 :capabilities",
            ":domain 不可依賴 :data",
            ":presentation 不可依賴 :migration",
        )
        assertEquals(expected, violations)
    }

    /** 驗證只給 Debug 使用的模組只有組裝根可以依賴 */
    @Test
    fun violations_組裝根以外的模組依賴只給Debug使用的模組_列為違規() {
        // Given
        val dependencies = mapOf(
            ":data" to setOf(":interop-probe"),
            ":presentation" to setOf(":debug-support"),
        )

        // When / Then
        assertEquals(
            listOf(":data 不可依賴 :interop-probe", ":presentation 不可依賴 :debug-support"),
            ModuleLayers.violations(dependencies),
        )
    }

    /** 驗證沒有寫進分層表的模組列為違規，不會無聲通過 */
    @Test
    fun violations_不在表內的模組_列為違規() {
        assertEquals(
            listOf(":bridge 不可依賴 :unknown", ":unknown 不在模組分層表"),
            ModuleLayers.violations(mapOf(":bridge" to setOf(":unknown"), ":unknown" to emptySet())),
        )
    }

    /** 驗證能用到 `:data` 宣告的只有它自己與分層表允許依賴它的模組 */
    @Test
    fun canUse_帳本資料層_只有自己與較高層() {
        // Given
        val modules = listOf(
            ":core-model", ":domain", ":capabilities", ":interop-probe", ":data", ":migration", ":presentation",
            ":network", ":debug-support", ":bridge",
        )

        // When
        val users = modules.filter { ModuleLayers.canUse(it, ":data") }

        // Then
        val expected = listOf(":data", ":migration", ":presentation", ":network", ":debug-support", ":bridge")
        assertEquals(expected, users)
    }

    // spectra-scenario: kmp-shared-module / A module depends on a higher layer / shared module table
    /** 驗證單一平台的模組只有列出的三個，其餘都編譯兩種平台 */
    @Test
    fun platforms_每個模組_和列出的平台相同() {
        // Given
        val singlePlatformModules = mapOf(
            ":interop-probe" to setOf(ModulePlatform.IOS),
            ":migration" to setOf(ModulePlatform.IOS),
            ":network" to setOf(ModulePlatform.ANDROID),
        )
        val sharedModules = listOf(
            ":core-model",
            ":domain",
            ":capabilities",
            ":data",
            ":presentation",
            ":debug-support",
            ":bridge",
        )
        val everyPlatform = setOf(ModulePlatform.IOS, ModulePlatform.ANDROID)

        // When
        val actual = (singlePlatformModules.keys + sharedModules).associateWith(ModuleLayers::platforms)

        // Then
        assertEquals(singlePlatformModules + sharedModules.associateWith { everyPlatform }, actual)
    }

    /** 驗證沒有寫進分層表的模組不能套用外掛，不會自行猜測平台 */
    @Test
    fun platforms_不在表內的模組_直接失敗() {
        assertFailsWith<IllegalArgumentException> { ModuleLayers.platforms(":unknown") }
    }
}
