package com.leoho.buyledger.buildlogic

import kotlin.test.Test
import kotlin.test.assertEquals

/** `:presentation` 可以引用的 `:data` 型別的單元測試 */
class PresentationDataAccessTest {

    /** `:presentation` 正式原始碼的套件目錄 */
    private val packageDirectory = "presentation/src/commonMain/kotlin/com/leoho/buyledger/shared/presentation"

    /** `:data` 的套件 */
    private val data = "com.leoho.buyledger.shared.data"

    /** `:data` 的介面與值型別 */
    private val contractSource = """
        package com.leoho.buyledger.shared.data

        public interface CampaignEdits

        public interface LaunchLedger

        public sealed interface PersistenceResult<out T>

        public enum class LookupCatalogKind { CATEGORY }

        public data class LookupCatalogReadResult(val value: Int)

        public annotation class LedgerAssemblyApi

        public class LedgerQueryResult<out T : Any>(val content: T)
    """.trimIndent()

    /** `:data` 讀寫儲存的型別與工廠函式 */
    private val storageSource = """
        package com.leoho.buyledger.shared.data

        public class DatabaseHandle

        public class OrderRepository(private val handle: DatabaseHandle)

        public class PhotoStore(private val directory: String)

        public abstract class DriverFactory internal constructor()

        public fun makeLedgerWriter(handle: DatabaseHandle) = handle
    """.trimIndent()

    /** 判斷型別種類用的 `:data` 正式原始碼 */
    private val dataSources = mapOf(
        "data/src/commonMain/kotlin/Contracts.kt" to contractSource,
        "data/src/commonMain/kotlin/Storage.kt" to storageSource,
    )

    /** 驗證引用介面、值型別、轉換函式與其他模組的型別都沒有違規，測試與其他模組不受限制 */
    @Test
    fun violations_引用介面與值型別_沒有違規() {
        // Given
        val sources = dataSources + mapOf(
            "$packageDirectory/CampaignFormStore.kt" to
                "import $data.CampaignEdits\nimport $data.LedgerQueryResult\nimport $data.PersistenceResult\n" +
                "import $data.LookupCatalogKind\nimport $data.LookupCatalogReadResult\nimport $data.toCampaign",
            "$packageDirectory/SettingsStore.kt" to
                "import com.leoho.buyledger.shared.capabilities.PreferencesRepository",
            "presentation/src/commonTest/kotlin/FormTest.kt" to "import $data.OrderRepository",
            "bridge/src/commonMain/kotlin/DataModule.kt" to "import $data.CampaignRepository",
        )

        // When
        val violations = PresentationDataAccess.violations(sources)

        // Then
        assertEquals(emptyList(), violations)
    }

    /** 驗證註解與字串裡提到儲存型別的寫法不算 */
    @Test
    fun violations_註解與字串提到_沒有違規() {
        // Given
        val sources = dataSources + mapOf(
            "$packageDirectory/FormNotes.kt" to
                "/** 不使用 $data.OrderRepository */\nclass Notes // $data.LedgerWriter\n" +
                "/* import $data.* */\nval text = \"$data.DatabaseHandle\"",
        )

        // When
        val violations = PresentationDataAccess.violations(sources)

        // Then
        assertEquals(emptyList(), violations)
    }

    // spectra-scenario: app-layer-boundaries / Scanning shared store sources
    /** 驗證匯入或寫出完整名稱引用儲存型別、工廠函式、沒有宣告的型別與啟動入口時，逐一指出檔案與行 */
    @Test
    fun violations_引用儲存型別_指出檔案行號與名稱() {
        // Given
        val store = "$packageDirectory/CampaignFormStore.kt"
        val tools = "presentation/src/iosMain/kotlin/Tools.kt"
        val sources = dataSources + mapOf(
            store to "import $data.OrderRepository\nimport $data.PhotoStore as Photos\nimport $data.DriverFactory\n" +
                "import $data.makeLedgerWriter\nimport $data.schema.LedgerDatabase\nimport $data.LaunchLedger",
            tools to "class Tools(val handle: $data.DatabaseHandle)",
        )

        // When
        val violations = PresentationDataAccess.violations(sources)

        // Then
        val expected = listOf(
            message("$store:1", "OrderRepository"),
            message("$store:2", "PhotoStore"),
            message("$store:3", "DriverFactory"),
            message("$store:4", "makeLedgerWriter"),
            message("$store:5", "LedgerDatabase"),
            message("$store:6", "LaunchLedger"),
            message("$tools:1", "DatabaseHandle"),
        )
        assertEquals(expected, violations)
    }

    /** 驗證以萬用字元匯入 `:data` 或它的子套件時一律指出 */
    @Test
    fun violations_萬用字元匯入_指出檔案與行() {
        // Given
        val store = "$packageDirectory/CampaignFormStore.kt"
        val sources = dataSources + mapOf(store to "import $data.*\nimport $data.records.*")

        // When
        val violations = PresentationDataAccess.violations(sources)

        // Then
        val expected = listOf(
            "$store:1 不可用萬用字元匯入 :data，逐一匯入用到的型別",
            "$store:2 不可用萬用字元匯入 :data，逐一匯入用到的型別",
        )
        assertEquals(expected, violations)
    }

    /** 驗證沒有 `:presentation` 的正式原始碼時回報，不當成通過 */
    @Test
    fun violations_沒有正式原始碼_回報() {
        // Given
        val sources = dataSources + mapOf("presentation/src/commonTest/kotlin/FormTest.kt" to "")

        // When
        val violations = PresentationDataAccess.violations(sources)

        // Then
        assertEquals(listOf("沒有找到 :presentation 的正式原始碼，無法檢查它引用的 :data 型別"), violations)
    }

    /**
     * 一則引用儲存型別的違規說明
     *
     * @param location 檔案與行號
     * @param name 型別或工廠函式的名稱
     * @return 預期的說明
     */
    private fun message(location: String, name: String): String =
        "$location 不可使用 $name，改用 LedgerQuerySource 訂閱，或以 CampaignEdits 這類介面修改"
}
