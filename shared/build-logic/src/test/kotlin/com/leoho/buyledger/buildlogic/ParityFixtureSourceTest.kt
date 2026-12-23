package com.leoho.buyledger.buildlogic

import kotlin.test.Test
import kotlin.test.assertContains
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertTrue

/** 對照檔轉成測試原始碼的單元測試 */
class ParityFixtureSourceTest {

    // spectra-scenario: financial-formula-parity / A fixture file larger than one string constant
    /** 驗證超過上限的內容切成多段，每段不超過上限，接起來和原文相同 */
    @Test
    fun chunks_內容超過上限_切成多段而且接起來和原文相同() {
        // Given
        val json = "{\n" + "  \"名稱\" : \"0123456789\",\n".repeat(4_000) + "}\n"

        // When
        val chunks = ParityFixtureSource("order-summary", json).chunks()

        // Then
        assertEquals(json, chunks.joinToString(""))
        assertEquals(4, chunks.size)
        assertTrue(chunks.all { it.toByteArray().size <= 30_000 })
    }

    /** 驗證單行超過上限時指出檔名 */
    @Test
    fun chunks_單行超過上限_失敗並指出檔名() {
        // Given
        val source = ParityFixtureSource("order-summary", "x".repeat(30_001))

        // When
        val failure = assertFailsWith<IllegalArgumentException> { source.chunks() }

        // Then
        assertContains(failure.message.orEmpty(), "order-summary.json")
    }

    /** 驗證字串常數的特殊字元都有跳脫，JSON 自己的跳脫也原樣保留 */
    @Test
    fun escaped_含特殊字元_寫成Kotlin的跳脫() {
        assertEquals("\\\"a\\\\u3000\\\" : \\\$b\\n", ParityFixtureSource.escaped("\"a\\u3000\" : \$b\n"))
    }

    /** 驗證產生的原始碼含主題、原文的位元組數，並呼叫主題的實作 */
    @Test
    fun render_一個主題_產生測試與內嵌內容() {
        // Given
        val source = ParityFixtureSource("order-summary", "{\"名\":1}\n")

        // When
        val lines = source.render().lines().map(String::trim)

        // Then
        assertEquals("OrderSummaryParityTest.kt", source.fileName)
        assertContains(lines, "OrderSummaryParity.verify(orderSummaryFixture)")
        assertContains(lines, "subject = \"order-summary\",")
        assertContains(lines, "byteCount = 10,")
        assertContains(lines, "\"{\\\"名\\\":1}\\n\",")
    }
}
