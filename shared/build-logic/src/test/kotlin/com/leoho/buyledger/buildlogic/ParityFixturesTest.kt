package com.leoho.buyledger.buildlogic

import kotlin.test.Test
import kotlin.test.assertEquals

/** 對照檔與模組對應表的單元測試 */
class ParityFixturesTest {

    private val assignment = mapOf(
        ":core-model" to listOf("decimal-arithmetic"),
        ":domain" to listOf("order-summary", "customer-rows"),
    )

    /** 驗證檔案和對應表完全相同時沒有違規 */
    @Test
    fun violations_檔案和對應表相同_沒有違規() {
        // Given
        val files = setOf("decimal-arithmetic.json", "order-summary.json", "customer-rows.json")

        // When / Then
        assertEquals(emptyList(), ParityFixtures.violations(files, assignment))
    }

    // spectra-scenario: financial-formula-parity / A fixture file without a module
    /** 驗證沒有對應的檔案與找不到的檔案都會列出檔名 */
    @Test
    fun violations_多一個檔案與少一個檔案_列出兩個檔名() {
        // Given
        val files = setOf("decimal-arithmetic.json", "order-summary.json", "new-subject.json")

        // When
        val violations = ParityFixtures.violations(files, assignment)

        // Then
        val expected = listOf(
            "customer-rows.json 列在對應表，但沒有這個檔案",
            "new-subject.json 沒有對應的模組",
        )
        assertEquals(expected, violations)
    }

    // spectra-scenario: financial-formula-parity / A fixture file without a module
    /** 驗證同一個主題列在兩個模組時指出兩個模組 */
    @Test
    fun violations_主題對應到兩個模組_列出兩個模組() {
        // Given
        val repeated = mapOf(":domain" to listOf("order-summary"), ":data" to listOf("order-summary"))

        // When
        val violations = ParityFixtures.violations(setOf("order-summary.json"), repeated)

        // Then
        assertEquals(listOf("order-summary.json 對應到多個模組：:domain、:data"), violations)
    }
}
