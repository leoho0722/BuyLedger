package com.leoho.buyledger.buildlogic

import java.io.File
import kotlin.io.path.createTempDirectory
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertContains
import kotlin.test.assertEquals

/** 對照檔與模組對應表的單元測試 */
class ParityFixturesTest {

    /** 兩個模組驗證三個對照檔的對應表 */
    private val assignment = mapOf(
        ":core-model" to ModuleFixtures(verified = parity("decimal-arithmetic")),
        ":domain" to ModuleFixtures(verified = parity("order-summary", "customer-rows")),
    )

    /** 和 [assignment] 完全對應的對照檔路徑 */
    private val files =
        setOf("parity/decimal-arithmetic.json", "parity/order-summary.json", "parity/customer-rows.json")

    /** 沒有 Swift 版本可重錄的對照檔與登記的案例數 */
    private val countsByPath = mapOf(
        "parity/campaign-summary.json" to 9,
        "parity/customer-rows.json" to 9,
        "parity/dashboard-stats.json" to 21,
        "parity/fee-entry-resolution.json" to 9,
        "parity/insights-stats.json" to 20,
        "parity/quote-pricing.json" to 16,
        "parity/repository-scenarios.json" to 49,
    )

    /** 放測試用檔案的暫存目錄 */
    private val root: File = createTempDirectory("fixtures").toFile()

    /** 刪除暫存目錄 [root] */
    @AfterTest
    fun deleteFiles() {
        root.deleteRecursively()
    }

    /** 驗證放在任何一層的對照檔都會列出，其他檔案不會 */
    @Test
    fun fixturePaths_檔案在不同的層級_列出全部的對照檔() {
        // Given
        val createdPaths =
            listOf("stray.json", "parity/order-summary.json", "parity/nested/deep.json", "parity/README.md")
        createdPaths.forEach { path ->
            root.resolve(path).apply { parentFile.mkdirs() }.writeText("{}")
        }

        // When
        val paths = fixturePaths(root)

        // Then
        assertEquals(setOf("stray.json", "parity/order-summary.json", "parity/nested/deep.json"), paths)
    }

    /** 驗證檔案和對應表完全相同時沒有違規 */
    @Test
    fun violations_檔案和對應表相同_沒有違規() {
        assertEquals(emptyList(), ParityFixtures(assignment).violations(files))
    }

    // spectra-scenario: financial-formula-parity / A fixture file without a module
    /** 驗證沒有對應的檔案與找不到的檔案都會列出路徑 */
    @Test
    fun violations_多一個檔案與少一個檔案_列出兩個路徑() {
        // Given
        val changed = files - "parity/customer-rows.json" + "parity/new-subject.json"

        // When
        val violations = ParityFixtures(assignment).violations(changed)

        // Then
        val expected = listOf(
            "parity/customer-rows.json 列在對應表，但沒有這個檔案",
            "parity/new-subject.json 沒有驗證的模組",
        )
        assertEquals(expected, violations)
    }

    // spectra-scenario: financial-formula-parity / A fixture file without a module
    /** 驗證同一個對照檔由兩個模組驗證時指出兩個模組 */
    @Test
    fun violations_由兩個模組驗證_列出兩個模組() {
        // Given
        val repeated = mapOf(
            ":domain" to ModuleFixtures(verified = parity("order-summary")),
            ":data" to ModuleFixtures(verified = parity("order-summary")),
        )

        // When
        val violations = ParityFixtures(repeated).violations(setOf("parity/order-summary.json"))

        // Then
        assertEquals(listOf("parity/order-summary.json 由多個模組驗證：:domain、:data"), violations)
    }

    /** 驗證另外讀取的模組不影響「剛好一個驗證模組」的檢查 */
    @Test
    fun violations_另一個模組讀取已驗證的對照檔_沒有違規() {
        // Given
        val withReader = assignment + (":data" to ModuleFixtures(read = parity("order-summary")))

        // When / Then
        assertEquals(emptyList(), ParityFixtures(withReader).violations(files))
    }

    /** 驗證只有讀取的模組時，對照檔仍算沒有人驗證 */
    @Test
    fun violations_只有讀取的模組_列為沒有驗證的模組() {
        // Given
        val readerOnly = mapOf(":data" to ModuleFixtures(read = parity("order-summary")))

        // When
        val violations = ParityFixtures(readerOnly).violations(setOf("parity/order-summary.json"))

        // Then
        assertEquals(listOf("parity/order-summary.json 沒有驗證的模組"), violations)
    }

    /** 驗證不由模組驗證的案例表不需要驗證的模組 */
    @Test
    fun violations_不由模組驗證的案例表_沒有違規() {
        // Given
        val withCases = files + "platform/exchange-rate-cases.json"

        // When
        val violations = ParityFixtures(assignment, platformCases("exchange-rate-cases")).violations(withCases)

        // Then
        assertEquals(emptyList(), violations)
    }

    /** 驗證不由模組驗證的清單列了不存在的檔案時指出路徑 */
    @Test
    fun violations_不由模組驗證的案例表不存在_列出路徑() {
        // When
        val violations = ParityFixtures(assignment, platformCases("exchange-rate-cases")).violations(files)

        // Then
        assertEquals(listOf("platform/exchange-rate-cases.json 列在對應表，但沒有這個檔案"), violations)
    }

    /** 驗證模組開始驗證後，仍留在不由模組驗證清單的檔案會被指出 */
    @Test
    fun violations_模組驗證的案例表仍在清單_列出路徑() {
        // Given
        val path = "platform/exchange-rate-cases.json"
        val withModule = mapOf(":data" to ModuleFixtures(verified = platformCases("exchange-rate-cases")))

        // When
        val violations = ParityFixtures(withModule, platformCases("exchange-rate-cases")).violations(setOf(path))

        // Then
        assertEquals(listOf("$path 已由模組驗證，要從不由模組驗證的清單移除"), violations)
    }

    /** 驗證專案的對應表登記了顯示格式的案例表，檔案不見時會列出路徑 */
    @Test
    fun violations_專案沒有顯示格式的案例表_列出路徑() {
        // When
        val violations = ParityFixtures.project.violations(emptySet())

        // Then
        assertContains(violations, "platform/formatting-cases.json 列在對應表，但沒有這個檔案")
    }

    /** 驗證其他目錄的檔案也要列在對應表，不會因為不在 `parity/` 就略過 */
    @Test
    fun violations_其他目錄有未登記的檔案_列出路徑() {
        // Given
        val withDataset = files + "dataset/dataset-checksum.json"

        // When
        val violations = ParityFixtures(assignment).violations(withDataset)

        // Then
        assertEquals(listOf("dataset/dataset-checksum.json 沒有驗證的模組"), violations)
    }

    /** 驗證不在第二層的對照檔也會列出，不會因為位置不同就略過 */
    @Test
    fun violations_檔案在最上層與更深的目錄_列出路徑() {
        // Given
        val misplaced = files + "stray.json" + "parity/nested/deep.json"

        // When
        val violations = ParityFixtures(assignment).violations(misplaced)

        // Then
        assertEquals(listOf("parity/nested/deep.json 沒有驗證的模組", "stray.json 沒有驗證的模組"), violations)
    }

    /** 驗證檔案搬到另一個目錄時只說明缺少與多出的檔案，不誤報成同名 */
    @Test
    fun violations_檔案搬到另一個目錄_只列出原本與新的路徑() {
        // Given
        val moved = files - "parity/order-summary.json" + "dataset/order-summary.json"

        // When
        val violations = ParityFixtures(assignment).violations(moved)

        // Then
        val expected = listOf(
            "dataset/order-summary.json 沒有驗證的模組",
            "parity/order-summary.json 列在對應表，但沒有這個檔案",
        )
        assertEquals(expected, violations)
    }

    // spectra-scenario: financial-formula-parity / A case is deleted
    /** 驗證沒有 Swift 版本的主題比登記的少一個案例時，指出主題、預期與實際的筆數 */
    @Test
    fun caseCountViolations_少一個案例_指出主題與兩個筆數() {
        for ((path, count) in countsByPath) {
            // Given
            val json = fixtureWithCases(count - 1)

            // When
            val violations = ParityFixtures.project.caseCountViolations { if (it == path) json else null }

            // Then
            val subject = path.substringAfterLast("/").removeSuffix(".json")
            assertEquals(listOf("$subject 的案例數不符：預期 $count 筆，實際 ${count - 1} 筆"), violations)
        }
    }

    /** 驗證案例數和登記的相同時沒有違規 */
    @Test
    fun caseCountViolations_案例數相同_沒有違規() {
        // When
        val violations = ParityFixtures.project.caseCountViolations { countsByPath[it]?.let(::fixtureWithCases) }

        // Then
        assertEquals(emptyList(), violations)
    }

    /** 驗證沒有填案例數的對照檔不讀取內容 */
    @Test
    fun caseCountViolations_沒有填案例數的對照檔_不檢查() {
        // Given
        val readPaths = mutableListOf<String>()

        // When
        val violations = ParityFixtures(assignment).caseCountViolations { path ->
            readPaths.add(path)
            fixtureWithCases(0)
        }

        // Then
        assertEquals(emptyList(), violations)
        assertEquals(emptyList(), readPaths)
    }

    /** 驗證內容沒有案例清單時列出檔案路徑 */
    @Test
    fun caseCountViolations_沒有案例清單_列出路徑() {
        // Given
        val path = "parity/customer-rows.json"

        // When
        val violations = ParityFixtures.project.caseCountViolations { if (it == path) "{}" else null }

        // Then
        assertEquals(listOf("$path 讀不出案例清單"), violations)
    }

    /** 驗證內容不是有效的 JSON 時列出檔案路徑 */
    @Test
    fun caseCountViolations_內容不是有效的JSON_列出路徑() {
        // Given
        val path = "parity/customer-rows.json"
        val json = "{ \"cases\": [{} {}] }"

        // When
        val violations = ParityFixtures.project.caseCountViolations { if (it == path) json else null }

        // Then
        assertEquals(listOf("$path 不是有效的 JSON"), violations)
    }

    /** 驗證檔案是空的時列出檔案路徑 */
    @Test
    fun caseCountViolations_檔案是空的_列出路徑() {
        // Given
        val path = "parity/customer-rows.json"
        val json = ""

        // When
        val violations = ParityFixtures.project.caseCountViolations { if (it == path) json else null }

        // Then
        assertEquals(listOf("$path 沒有內容"), violations)
    }

    /** 驗證兩個目錄有相同的主題時失敗，產生的程式才不會互相覆蓋 */
    @Test
    fun violations_兩個目錄有相同的主題_列出兩個路徑() {
        // Given
        val duplicated = files + "dataset/order-summary.json"
        val withDataset = assignment +
            (":data" to ModuleFixtures(verified = listOf(FixtureFile("dataset", "order-summary"))))

        // When
        val violations = ParityFixtures(withDataset).violations(duplicated)

        // Then
        val expected = listOf("order-summary.json 在多個目錄同名：dataset/order-summary.json、parity/order-summary.json")
        assertEquals(expected, violations)
    }

    /**
     * 組出只有案例清單的對照檔內容
     *
     * @param count 案例數
     * @return 有 [count] 個空案例的 JSON
     */
    private fun fixtureWithCases(count: Int): String =
        List(count) { "{}" }.joinToString(separator = ",", prefix = "{\"cases\":[", postfix = "]}")
}
