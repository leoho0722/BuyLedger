package com.leoho.buyledger.ui.designsystem

import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試 Markdown 的分段與粗體 */
class BLMarkdownTextTest {

    /** 驗證常見的摘要依原文順序分成標題、段落與清單項目，粗體的記號不顯示 */
    @Test
    fun parseMarkdown_標題段落與清單_依原文順序分段() {
        // Given
        val markdown = "## 商品明細總結\n\n本批訂單以 3C 配件為主：\n\n- **熱門品項**：藍牙耳機\n1. 補貨\n2) 併單"

        // When
        val blocks = parseMarkdown(markdown)

        // Then
        val expected = listOf(
            MarkdownBlock.Heading(level = 2, plain("商品明細總結")),
            MarkdownBlock.Paragraph(plain("本批訂單以 3C 配件為主：")),
            item(MarkdownText(listOf(bold("熱門品項"), regular("：藍牙耳機")))),
            item(plain("補貨"), number = "1."),
            item(plain("併單"), number = "2)"),
        )
        assertEquals(expected, blocks)
    }

    /** 驗證一到三級標題保留層級，更深的標題與沒有空格的井號照原文顯示 */
    @Test
    fun parseMarkdown_標題層級_三級以內是標題而其他照原文() {
        // Given
        val expected = mapOf(
            "# 總結" to MarkdownBlock.Heading(level = 1, plain("總結")),
            "### 建議 ###" to MarkdownBlock.Heading(level = 3, plain("建議")),
            "#### 細節" to MarkdownBlock.Paragraph(plain("#### 細節")),
            "#標籤" to MarkdownBlock.Paragraph(plain("#標籤")),
        )

        // When
        val results = expected.keys.associateWith { parseMarkdown(it).single() }

        // Then
        assertEquals<Map<String, MarkdownBlock>>(expected, results)
    }

    /** 驗證縮排的項目屬於下一層，沒有上一項時縮排不算 */
    @Test
    fun parseMarkdown_縮排的項目_有上一項時才是下一層() {
        // When
        val nested = parseMarkdown("- 粉底液\n  - 自然色\n\t- 象牙色\n- 口紅")
        val alone = parseMarkdown("  - 粉底液")

        // Then
        val expected = listOf(
            item(plain("粉底液")),
            item(plain("自然色"), isNested = true),
            item(plain("象牙色"), isNested = true),
            item(plain("口紅")),
        )
        assertEquals<List<MarkdownBlock>>(expected, nested)
        assertEquals<List<MarkdownBlock>>(listOf(item(plain("粉底液"))), alone)
    }

    /** 驗證相鄰的行接在同一段並保留換行，清單後沒有縮排的一行是新的段落 */
    @Test
    fun parseMarkdown_相鄰的行_接續段落與項目() {
        // When
        val blocks = parseMarkdown("第一行\n第二行\n\n- 粉底液\n  限量色號\n以上是重點")

        // Then
        val expected = listOf(
            MarkdownBlock.Paragraph(plain("第一行\n第二行")),
            item(plain("粉底液\n限量色號")),
            MarkdownBlock.Paragraph(plain("以上是重點")),
        )
        assertEquals(expected, blocks)
    }

    /** 驗證沒有成對的粗體、連結與表格照原文顯示，不遺失文字 */
    @Test
    fun parseMarkdown_沒有支援的語法_照原文顯示() {
        // Given
        val lines = listOf("**還沒收完", "2 ** 3 ** 4", "[官網](https://example.com)", "| 品項 | 數量 |", "---")

        // When
        val blocks = lines.map { parseMarkdown(it).single() }

        // Then
        assertEquals<List<MarkdownBlock>>(lines.map { MarkdownBlock.Paragraph(plain(it)) }, blocks)
    }

    /** 驗證分段收到的文字每一步都能顯示，收完之後才有粗體 */
    @Test
    fun parseMarkdown_逐段收到的項目_收完後才是粗體() {
        // When
        val partial = parseMarkdown("- **熱門").single()
        val complete = parseMarkdown("- **熱門**").single()

        // Then
        assertEquals<MarkdownBlock>(item(plain("**熱門")), partial)
        assertEquals<MarkdownBlock>(item(MarkdownText(listOf(bold("熱門")))), complete)
    }

    /** 驗證沒有內容或只有空白時沒有區塊 */
    @Test
    fun parseMarkdown_沒有內容_沒有區塊() {
        // When
        val results = listOf("", "\n \n").map(::parseMarkdown)

        // Then
        assertEquals(List(2) { emptyList() }, results)
    }

    /**
     * 清單的一項
     *
     * @param text 項目的文字
     * @param number 編號；項目清單為 `null`
     * @param isNested 是否在下一層
     * @return 清單的一項
     */
    private fun item(
        text: MarkdownText,
        number: String? = null,
        isNested: Boolean = false,
    ): MarkdownBlock.ListItem = MarkdownBlock.ListItem(number, isNested, text)

    /**
     * 沒有粗體的整段文字
     *
     * @param text 文字
     * @return 只有一個部分的文字
     */
    private fun plain(text: String): MarkdownText = MarkdownText(listOf(regular(text)))

    /**
     * 一般的一小段文字
     *
     * @param text 文字
     * @return 不是粗體的部分
     */
    private fun regular(text: String): MarkdownSpan = MarkdownSpan(text, isBold = false)

    /**
     * 粗體的一小段文字
     *
     * @param text 文字
     * @return 粗體的部分
     */
    private fun bold(text: String): MarkdownSpan = MarkdownSpan(text, isBold = true)
}
