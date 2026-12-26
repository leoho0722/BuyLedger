package com.leoho.buyledger.shared.presentation.orderlist

import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.NameCollator
import kotlin.test.Test
import kotlin.test.assertContains
import kotlin.test.assertEquals

/** 測試給模型的 AI 摘要提示 */
class OrderListSummaryPromptTest {

    /**
     * 依指定的順序排列類別的排序規則
     *
     * @param names 由前到後的名稱
     * @return 排序規則
     */
    private fun collatorOf(vararg names: String) =
        NameCollator { lhs, rhs -> names.indexOf(lhs).compareTo(names.indexOf(rhs)) }

    /**
     * 沒有類別篩選時的完整提示
     *
     * @param digest 商品明細的部分
     * @return 預期的提示
     */
    private fun promptOfAllCategories(digest: String): String =
        "你是個人代購 App 的分析助理。以下是目前訂單列表的商品明細(涵蓋目前列表所有類別)，" +
            "每行格式為「- [類別] 商品名稱 x數量 @ 單價 幣別」：\n\n" +
            digest +
            "\n\n請用正體中文、以 Markdown 格式總結這些商品明細，內容包含：\n" +
            "- 一個 `##` 層級的標題\n" +
            "- 各品項的品名以及購買的總數量 (如果品名有編號的話，請照編號排序；如果沒有編號的話，請照字母順序排序)\n\n" +
            "請以條列與粗體強調重點，全文控制在約 200–300 字。只根據上面提供的資料作答，不要杜撰未出現的商品、數字或結論。"

    /** 驗證沒有類別篩選與訂單時的完整提示 */
    @Test
    fun summaryPrompt_沒有訂單與類別篩選_完整提示帶空明細() {
        // When
        val prompt = summaryPrompt(emptyList(), emptySet(), listCollator)

        // Then
        assertEquals(promptOfAllCategories("(目前列表沒有任何商品明細)"), prompt)
    }

    /** 驗證指定類別時的完整提示 */
    @Test
    fun summaryPrompt_指定類別_完整提示帶類別與明細() {
        // Given
        val orders = listOf(
            makeListOrder("A", items = listOf(makeListItem("A", quantity = 2)), categories = listOf("書籍")),
        )

        // When
        val prompt = summaryPrompt(orders, setOf("書籍"), listCollator)

        // Then
        val expected = promptOfAllCategories("- [書籍] A x2 @ 10 TWD")
            .replace("(涵蓋目前列表所有類別)", "(已篩選類別：書籍)")
        assertEquals(expected, prompt)
    }

    /** 驗證類別範圍依名稱排序規則排列，以頓號相接 */
    @Test
    fun summaryPrompt_多個類別_依排序規則列出() {
        // When
        val prompt = summaryPrompt(emptyList(), setOf("書籍", "美妝"), collatorOf("美妝", "書籍"))

        // Then
        assertContains(prompt, "(已篩選類別：美妝、書籍)")
    }

    /** 驗證訂單沒有商品時同樣顯示空明細 */
    @Test
    fun summaryPrompt_訂單沒有商品_帶空明細() {
        // When
        val prompt = summaryPrompt(listOf(makeListOrder("A")), emptySet(), listCollator)

        // Then
        assertContains(prompt, "\n\n(目前列表沒有任何商品明細)\n\n")
    }

    /** 驗證類別與品名去掉頭尾空白，沒有類別顯示未分類，空白品名顯示未命名商品，數量、單價與幣別照原值 */
    @Test
    fun summaryPrompt_空白類別品名與多幣別_保留格式() {
        // Given
        val orders = listOf(
            makeListOrder(
                "first",
                currency = CurrencyCode("JPY"),
                items = listOf(
                    makeListItem("  A2\n", quantity = 2, unitPrice = "125"),
                    makeListItem(" \n", quantity = 0, unitPrice = "0"),
                ),
                categories = listOf(" 書籍 ", " \n", "文具"),
            ),
            makeListOrder(
                "second",
                items = listOf(makeListItem(" B1 ", quantity = 3, unitPrice = "-5")),
                categories = listOf(" "),
            ),
        )

        // When
        val prompt = summaryPrompt(orders, emptySet(), listCollator)

        // Then
        val digest = "- [書籍、文具] A2 x2 @ 125 JPY\n" +
            "- [書籍、文具] 未命名商品 x0 @ 0 JPY\n" +
            "- [未分類] B1 x3 @ -5 TWD"
        assertContains(prompt, "\n\n$digest\n\n")
    }

    /** 驗證明細最多列出二百筆，超過時註明省略的筆數 */
    @Test
    fun summaryPrompt_品項數在上限前後_只列二百筆() {
        // Given
        val line = "- [未分類] A x1 @ 10 TWD"
        val cases = listOf(
            199 to List(199) { line }.joinToString("\n"),
            200 to List(200) { line }.joinToString("\n"),
            201 to List(200) { line }.joinToString("\n") + "\n…(其餘 1 個品項未列出)",
        )

        // When
        val prompts = cases.map { (count, _) ->
            val order = makeListOrder("A", items = List(count) { makeListItem("A") })
            summaryPrompt(listOf(order), emptySet(), listCollator)
        }

        // Then
        assertEquals(cases.map { promptOfAllCategories(it.second) }, prompts)
    }

    /** 驗證二百筆的上限跨訂單累計，之後的訂單整個略過並計入省略數 */
    @Test
    fun summaryPrompt_跨訂單超過上限_略過後續品項() {
        // Given
        val orders = listOf(
            makeListOrder("first", items = List(199) { makeListItem("A") }),
            makeListOrder("second", items = List(2) { makeListItem("B", quantity = 2, unitPrice = "20") }),
            makeListOrder("third", items = listOf(makeListItem("A"))),
        )

        // When
        val prompt = summaryPrompt(orders, emptySet(), listCollator)

        // Then
        val digest = List(199) { "- [未分類] A x1 @ 10 TWD" }.joinToString("\n") +
            "\n- [未分類] B x2 @ 20 TWD\n…(其餘 2 個品項未列出)"
        assertEquals(promptOfAllCategories(digest), prompt)
    }
}
