package com.leoho.buyledger.buildlogic

import kotlin.test.Test
import kotlin.test.assertEquals

/** 可以使用 `@LedgerLifecycleApi` 的模組表的單元測試 */
class LifecycleApiUsersTest {

    /** 以 `@OptIn` 使用帳本操作的原始碼範例 */
    private val optIn = "@OptIn(LedgerLifecycleApi::class)\nfun clear() = Unit"

    /** 驗證負責的模組、宣告標註的模組與各模組的測試都可以使用 */
    @Test
    fun violations_負責的模組與測試_沒有違規() {
        // Given
        val sources = mapOf(
            "migration/src/iosMain/kotlin/LedgerReset.kt" to "@file:OptIn(LedgerLifecycleApi::class)",
            "debug-support/src/commonMain/kotlin/LedgerSeeder.kt" to optIn,
            "data/src/commonMain/kotlin/DatabaseHandle.kt" to "@LedgerLifecycleApi\nfun create() = Unit",
            "data/src/commonMain/kotlin/LaunchLedger.kt" to "@file:OptIn(LedgerLifecycleApi::class)",
            "data/src/commonTest/kotlin/DatabaseHandleTest.kt" to optIn,
            "bridge/src/iosTest/kotlin/SharedEntryPointsTest.kt" to optIn,
            "bridge/src/commonMain/kotlin/DataModule.kt" to "fun dataModule() = Unit",
        )

        // When / Then
        assertEquals(emptyList(), LifecycleApiUsers.violations(sources))
    }

    /** 驗證其他模組的正式原始碼、建置設定，以及 `:data` 內部的隱藏使用都會被指出 */
    @Test
    fun violations_其他模組使用_指出模組與檔案() {
        // Given
        val sources = mapOf(
            "presentation/src/commonMain/kotlin/Store.kt" to optIn,
            "bridge/src/iosMain/kotlin/Reset.kt" to "import com.leoho.buyledger.shared.data.LedgerLifecycleApi as Api",
            "bridge/build.gradle.kts" to "optIn.add(\"com.leoho.buyledger.shared.data.LedgerLifecycleApi\")",
            "data/src/commonMain/kotlin/Hidden.kt" to "@OptIn(ExperimentalUuidApi::class, LedgerLifecycleApi::class)",
            "data/src/iosMain/kotlin/LaunchLedger.kt" to optIn,
            "data/src/commonMain/kotlin/Renamed.kt" to
                "import com.leoho.buyledger.shared.data.LedgerLifecycleApi as Api",
            "data/build.gradle.kts" to "languageSettings.optIn(\"com.leoho.buyledger.shared.data.LedgerLifecycleApi\")",
            "build.gradle.kts" to "optIn(\"com.leoho.buyledger.shared.data.LedgerLifecycleApi\")",
        )

        // When
        val violations = LifecycleApiUsers.violations(sources)

        // Then
        val users = "只有 :migration、:debug-support"
        val expected = listOf(
            ":bridge 不可使用 @LedgerLifecycleApi (bridge/build.gradle.kts)，$users 可以",
            ":bridge 不可使用 @LedgerLifecycleApi (bridge/src/iosMain/kotlin/Reset.kt)，$users 可以",
            ": 不可使用 @LedgerLifecycleApi (build.gradle.kts)，$users 可以",
            ":data 不可使用 @LedgerLifecycleApi (data/build.gradle.kts)，$users 可以",
            ":data 不可使用 @LedgerLifecycleApi (data/src/commonMain/kotlin/Hidden.kt)，$users 可以",
            ":data 不可使用 @LedgerLifecycleApi (data/src/commonMain/kotlin/Renamed.kt)，$users 可以",
            ":data 不可使用 @LedgerLifecycleApi (data/src/iosMain/kotlin/LaunchLedger.kt)，$users 可以",
            ":presentation 不可使用 @LedgerLifecycleApi (presentation/src/commonMain/kotlin/Store.kt)，$users 可以",
        )
        assertEquals(expected, violations)
    }
}
