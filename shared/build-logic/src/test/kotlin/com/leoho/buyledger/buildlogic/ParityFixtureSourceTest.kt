package com.leoho.buyledger.buildlogic

import kotlin.test.Test
import kotlin.test.assertContains
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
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

    /** 驗證內嵌的原始碼含主題與原文的位元組數，不含比對的測試 */
    @Test
    fun renderFixture_一個主題_只有內嵌內容() {
        // Given
        val source = ParityFixtureSource("order-summary", "{\"名\":1}\n")

        // When
        val lines = source.renderFixture().lines().map(String::trim)

        // Then
        assertEquals("OrderSummaryFixture.kt", source.fixtureFileName)
        assertContains(lines, "internal val orderSummaryFixture = ParityFixture(")
        assertContains(lines, "subject = \"order-summary\",")
        assertContains(lines, "byteCount = 10,")
        assertContains(lines, "\"{\\\"名\\\":1}\\n\",")
        assertFalse("@Test" in lines)
    }

    /** 驗證產生的測試呼叫主題的實作 */
    @Test
    fun renderTest_一個主題_以主題的實作比對() {
        // Given
        val source = ParityFixtureSource("order-summary", "{}\n")

        // When
        val lines = source.renderTest().lines().map(String::trim)

        // Then
        assertEquals("OrderSummaryParityTest.kt", source.testFileName)
        assertContains(lines, "@Test")
        assertContains(lines, "OrderSummaryParity.verify(orderSummaryFixture)")
    }

    /** 驗證主題含兩個字母的縮寫時，類別名稱的縮寫全部大寫，常數名稱的開頭維持小寫 */
    @Test
    fun renderTest_主題含兩個字母的縮寫_縮寫全部大寫() {
        // Given
        val leading = ParityFixtureSource("ai-summary-failure-cases", "{}\n")
        val middle = ParityFixtureSource("backend-ai-service-cases", "{}\n")

        // When
        val leadingLines = leading.renderTest().lines().map(String::trim)
        val middleLines = middle.renderTest().lines().map(String::trim)

        // Then
        assertEquals("AISummaryFailureCasesParityTest.kt", leading.testFileName)
        assertContains(leadingLines, "AISummaryFailureCasesParity.verify(aiSummaryFailureCasesFixture)")
        assertEquals("BackendAIServiceCasesParityTest.kt", middle.testFileName)
        assertContains(middleLines, "BackendAIServiceCasesParity.verify(backendAIServiceCasesFixture)")
    }

    /** 驗證主題的實作是類別時，產生的測試先建立實例 */
    @Test
    fun renderTest_實作是類別_先建立實例再比對() {
        // Given
        val source = ParityFixtureSource("repository-scenarios", "{}\n", isSubjectClass = true)

        // When
        val lines = source.renderTest().lines().map(String::trim)

        // Then
        assertContains(lines, "RepositoryScenariosParity().verify(repositoryScenariosFixture)")
    }
}
