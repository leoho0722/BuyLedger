package com.leoho.buyledger.buildlogic

import kotlin.test.Test
import kotlin.test.assertEquals

/** 可以 opt in `@LedgerAssemblyApi` 的模組表的單元測試 */
class AssemblyApiUsersTest {

    /** 以 `@OptIn` 取得建立入口的原始碼範例 */
    private val optIn = "@OptIn(LedgerAssemblyApi::class)\nfun assemble() = Unit"

    /** 驗證組裝根與測試的 opt in、匯入、宣告標註與把要求傳給呼叫端都沒有違規 */
    @Test
    fun violations_組裝根測試與傳遞要求_沒有違規() {
        // Given
        val sources = mapOf(
            "bridge/src/commonMain/kotlin/DataModule.kt" to optIn,
            "bridge/src/iosMain/kotlin/IosPlatformModule.kt" to "@file:OptIn(LedgerAssemblyApi::class)",
            "data/src/commonMain/kotlin/LedgerAssemblyApi.kt" to "public annotation class LedgerAssemblyApi",
            "data/src/commonMain/kotlin/DatabaseHandle.kt" to "class DatabaseHandle @LedgerAssemblyApi constructor()",
            "presentation/src/iosMain/kotlin/StoreRuntime.ios.kt" to
                "import com.leoho.buyledger.shared.data.LedgerAssemblyApi\n@LedgerAssemblyApi\nfun make() = Unit",
            "data/src/commonTest/kotlin/DatabaseHandleTest.kt" to optIn,
            "presentation/src/androidHostTest/kotlin/StoreRuntimeTest.kt" to optIn,
        )

        // When
        val violations = AssemblyApiUsers.violations(sources)

        // Then
        assertEquals(emptyList(), violations)
    }

    /** 驗證註解與字串裡提到 opt in 的寫法不算 */
    @Test
    fun violations_註解與字串提到_沒有違規() {
        // Given
        val sources = mapOf(
            "network/src/androidMain/kotlin/Notes.kt" to
                "// @OptIn(LedgerAssemblyApi::class)\n/* @file:OptIn(LedgerAssemblyApi::class) */\n" +
                "/** 不要寫 `@OptIn(LedgerAssemblyApi::class)` */\nval note = \"@OptIn(LedgerAssemblyApi::class)\"",
            "build.gradle.kts" to "// 測試的 LedgerAssemblyApi 由外掛 opt in\n/* LedgerAssemblyApi */",
        )

        // When
        val violations = AssemblyApiUsers.violations(sources)

        // Then
        assertEquals(emptyList(), violations)
    }

    /** 驗證其他模組以任何寫法 opt in 時逐一指出檔案與行 */
    @Test
    fun violations_其他模組optIn_指出檔案與行() {
        // Given
        val qualified = "com.leoho.buyledger.shared.data.LedgerAssemblyApi"
        val sources = mapOf(
            "presentation/src/commonMain/kotlin/Store.kt" to "package p\n\n$optIn",
            "network/src/androidMain/kotlin/Reset.kt" to
                "@file:OptIn(\n    LedgerLifecycleApi::class,\n    $qualified::class,\n)",
            "data/src/commonMain/kotlin/Alias.kt" to "import $qualified as Api",
            "data/src/commonMain/kotlin/TypeAlias.kt" to "private typealias Api = $qualified",
            "domain/build.gradle.kts" to "languageSettings.optIn(\"$qualified\")",
            "build-logic/src/main/kotlin/shared.gradle.kts" to "\noptIn.add(\"LedgerAssemblyApi\")",
        )

        // When
        val violations = AssemblyApiUsers.violations(sources)

        // Then
        val expected = listOf(
            message(":build-logic", "build-logic/src/main/kotlin/shared.gradle.kts:2"),
            message(":data", "data/src/commonMain/kotlin/Alias.kt:1"),
            message(":data", "data/src/commonMain/kotlin/TypeAlias.kt:1"),
            message(":domain", "domain/build.gradle.kts:1"),
            message(":network", "network/src/androidMain/kotlin/Reset.kt:3"),
            message(":presentation", "presentation/src/commonMain/kotlin/Store.kt:3"),
        )
        assertEquals(expected, violations)
    }

    /** 驗證沒有任何正式原始碼時回報，不當成通過 */
    @Test
    fun violations_沒有正式原始碼_回報() {
        // Given
        val sources = mapOf("build.gradle.kts" to "", "data/src/commonTest/kotlin/DatabaseHandleTest.kt" to optIn)

        // When
        val violations = AssemblyApiUsers.violations(sources)

        // Then
        assertEquals(listOf("沒有找到任何正式原始碼，無法檢查誰 opt in @LedgerAssemblyApi"), violations)
    }

    /**
     * 一則違規說明
     *
     * @param module 模組路徑
     * @param location 檔案與行號
     * @return 預期的說明
     */
    private fun message(module: String, location: String): String =
        "$module 不可 opt in @LedgerAssemblyApi ($location)，只有 :bridge 可以"
}
