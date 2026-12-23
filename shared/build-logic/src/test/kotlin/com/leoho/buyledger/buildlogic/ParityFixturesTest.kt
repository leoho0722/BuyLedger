package com.leoho.buyledger.buildlogic

import kotlin.test.Test
import kotlin.test.assertEquals

/** 對照檔與模組對應表的單元測試 */
class ParityFixturesTest {

    private val assignment = mapOf(
        ":core-model" to ModuleFixtures(verified = parity("decimal-arithmetic")),
        ":domain" to ModuleFixtures(verified = parity("order-summary", "customer-rows")),
    )

    private val files = setOf("parity/decimal-arithmetic.json", "parity/order-summary.json", "parity/customer-rows.json")

    /** 驗證檔案和對應表完全相同時沒有違規 */
    @Test
    fun violations_檔案和對應表相同_沒有違規() {
        assertEquals(emptyList(), ParityFixtures.violations(files, assignment))
    }

    // spectra-scenario: financial-formula-parity / A fixture file without a module
    /** 驗證沒有對應的檔案與找不到的檔案都會列出路徑 */
    @Test
    fun violations_多一個檔案與少一個檔案_列出兩個路徑() {
        // Given
        val changed = files - "parity/customer-rows.json" + "parity/new-subject.json"

        // When
        val violations = ParityFixtures.violations(changed, assignment)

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
        val violations = ParityFixtures.violations(setOf("parity/order-summary.json"), repeated)

        // Then
        assertEquals(listOf("parity/order-summary.json 由多個模組驗證：:domain、:data"), violations)
    }

    /** 驗證另外讀取的模組不影響「剛好一個驗證模組」的檢查 */
    @Test
    fun violations_另一個模組讀取已驗證的對照檔_沒有違規() {
        // Given
        val withReader = assignment + (":data" to ModuleFixtures(read = parity("order-summary")))

        // When / Then
        assertEquals(emptyList(), ParityFixtures.violations(files, withReader))
    }

    /** 驗證只有讀取的模組時，對照檔仍算沒有人驗證 */
    @Test
    fun violations_只有讀取的模組_列為沒有驗證的模組() {
        // Given
        val readerOnly = mapOf(":data" to ModuleFixtures(read = parity("order-summary")))

        // When
        val violations = ParityFixtures.violations(setOf("parity/order-summary.json"), readerOnly)

        // Then
        assertEquals(listOf("parity/order-summary.json 沒有驗證的模組"), violations)
    }

    /** 驗證其他目錄的檔案也要列在對應表，不會因為不在 `parity/` 就略過 */
    @Test
    fun violations_其他目錄有未登記的檔案_列出路徑() {
        // Given
        val withDataset = files + "dataset/dataset-checksum.json"

        // When
        val violations = ParityFixtures.violations(withDataset, assignment)

        // Then
        assertEquals(listOf("dataset/dataset-checksum.json 沒有驗證的模組"), violations)
    }
}
