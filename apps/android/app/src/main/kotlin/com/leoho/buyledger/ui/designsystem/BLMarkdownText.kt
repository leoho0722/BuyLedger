package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKSpacing

/** 一到三級標題：前面最多三個空格，井號後面要有空格 */
private val headingLine = Regex("""^ {0,3}(#{1,3})[ \t]+(\S.*?)(?:[ \t]+#+)?[ \t]*$""")

/** 項目清單的一項 */
private val bulletLine = Regex("""^([ \t]*)[-*+][ \t]+(.+)$""")

/** 編號清單的一項；編號照原文顯示 */
private val numberedLine = Regex("""^([ \t]*)(\d{1,9}[.)])[ \t]+(.+)$""")

/** 前後都是兩個星號、內側沒有空白的粗體 */
private val boldText = Regex("""\*\*(?=\S)(.+?)(?<=\S)\*\*""")

/** 縮排到這個寬度的項目屬於上一項的下一層 */
private const val NESTED_INDENT = 2

/** 一個 tab 算成的空格數 */
private const val TAB_WIDTH = 4

/**
 * 顯示 AI 產生的 Markdown：標題、項目與編號清單、粗體與段落，標題會朗讀成標題
 *
 * 清單最多顯示兩層，更深的項目併入第二層。其他語法照原文顯示；連結不能點選，因為內容由模型產生，網址不可信
 *
 * @param markdown Markdown 原文；還沒收完整的語法先照原文顯示
 * @param modifier 套用在全部內容外層的 modifier
 */
@Composable
fun BLMarkdownText(markdown: String, modifier: Modifier = Modifier) {
    val blocks = remember(markdown) { parseMarkdown(markdown) }
    Column(modifier, verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing8)) {
        blocks.forEach { block ->
            when (block) {
                is MarkdownBlock.Heading -> Text(
                    text = block.text.toAnnotatedString(),
                    modifier = Modifier.padding(top = LKSpacing.spacing8).semantics { heading() },
                    color = LKTheme.colors.textPrimary,
                    style = headingStyle(block.level),
                )

                is MarkdownBlock.Paragraph -> Text(
                    text = block.text.toAnnotatedString(),
                    color = LKTheme.colors.textPrimary,
                    style = LKTheme.typography.body,
                )

                is MarkdownBlock.ListItem -> MarkdownListItem(block)
            }
        }
    }
}

/**
 * 清單的一項，朗讀成一個元素；項目符號不朗讀，編號會朗讀
 *
 * @param item 要顯示的項目
 */
@Composable
private fun MarkdownListItem(item: MarkdownBlock.ListItem) {
    val marker = item.number ?: if (item.isNested) "◦" else "•"
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(start = if (item.isNested) LKSpacing.spacing24 else LKSpacing.spacing8)
            .semantics(mergeDescendants = true) {},
        horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
    ) {
        Text(
            text = marker,
            modifier = Modifier
                .alignByBaseline()
                .widthIn(min = LKSpacing.spacing12)
                .then(if (item.number == null) Modifier.clearAndSetSemantics {} else Modifier),
            color = LKTheme.colors.textSecondary,
            style = LKTheme.typography.body,
        )
        Text(
            text = item.text.toAnnotatedString(),
            modifier = Modifier.weight(1f).alignByBaseline(),
            color = LKTheme.colors.textPrimary,
            style = LKTheme.typography.body,
        )
    }
}

/**
 * 標題的文字樣式
 *
 * @param level 1 到 3，數字越小字越大
 * @return LeoKit 的文字樣式
 */
@Composable
private fun headingStyle(level: Int): TextStyle = when (level) {
    1 -> LKTheme.typography.title3
    2 -> LKTheme.typography.headline
    else -> LKTheme.typography.bodyStrong
}

/** Markdown 的一個區塊 */
internal sealed interface MarkdownBlock {

    /**
     * 標題
     *
     * @property level 1 到 3
     * @property text 標題的文字
     */
    data class Heading(val level: Int, val text: MarkdownText) : MarkdownBlock

    /**
     * 段落；原文的換行保留
     *
     * @property text 段落的文字
     */
    data class Paragraph(val text: MarkdownText) : MarkdownBlock

    /**
     * 清單的一項
     *
     * @property number 編號，例如「1.」；項目清單為 `null`
     * @property isNested 是否在另一項的下一層
     * @property text 項目的文字
     */
    data class ListItem(
        val number: String?,
        val isNested: Boolean,
        val text: MarkdownText,
    ) : MarkdownBlock
}

/**
 * 一段文字，依是否粗體分成幾個部分
 *
 * @property spans 依順序連接就是整段文字
 */
internal data class MarkdownText(val spans: List<MarkdownSpan>)

/**
 * 樣式相同的一小段文字
 *
 * @property text 文字，不含粗體的記號
 * @property isBold 是否粗體
 */
internal data class MarkdownSpan(val text: String, val isBold: Boolean)

/**
 * 把 Markdown 分成標題、段落與清單項目
 *
 * @param markdown Markdown 原文
 * @return 依原文順序的區塊；沒有內容時是空的
 */
internal fun parseMarkdown(markdown: String): List<MarkdownBlock> {
    val blocks = mutableListOf<MarkdownBlock>()
    // 還可以接續下一行的段落或項目
    val openLines = mutableListOf<String>()
    var makeOpenBlock: (MarkdownText) -> MarkdownBlock = MarkdownBlock::Paragraph
    var isListOpen = false

    /** 結束目前的段落或項目 */
    fun finishBlock() {
        if (openLines.isEmpty()) return
        blocks += makeOpenBlock(parseInline(openLines.joinToString("\n")))
        openLines.clear()
    }

    /**
     * 開始一個可以接續的段落或項目
     *
     * @param line 第一行的內容
     * @param makeBlock 由全部的文字建立區塊
     */
    fun startBlock(line: String, makeBlock: (MarkdownText) -> MarkdownBlock) {
        finishBlock()
        openLines += line
        makeOpenBlock = makeBlock
    }

    markdown.lineSequence().forEach { line ->
        val heading = headingLine.matchEntire(line)
        val item = parseListItem(line, isInList = isListOpen)
        when {
            line.isBlank() -> finishBlock()

            heading != null -> {
                finishBlock()
                isListOpen = false
                val (marks, title) = heading.destructured
                blocks += MarkdownBlock.Heading(level = marks.length, text = parseInline(title))
            }

            item != null -> {
                isListOpen = true
                startBlock(item.content) { MarkdownBlock.ListItem(item.number, item.isNested, it) }
            }

            // 縮排的一行接在上一項後面
            isListOpen && openLines.isNotEmpty() && indentOf(line) >= NESTED_INDENT -> openLines += line.trim()

            !isListOpen && openLines.isNotEmpty() -> openLines += line.trim()

            else -> {
                isListOpen = false
                startBlock(line.trim(), MarkdownBlock::Paragraph)
            }
        }
    }
    finishBlock()
    return blocks
}

/**
 * 清單一項的第一行
 *
 * @property number 編號；項目清單為 `null`
 * @property isNested 是否在另一項的下一層
 * @property content 記號後面的文字
 */
private class ListItemLine(
    val number: String?,
    val isNested: Boolean,
    val content: String,
)

/**
 * 讀取清單的一項
 *
 * @param line 原文的一行
 * @param isInList 前面是否已經有清單；沒有時縮排不算下一層
 * @return 一項的內容；不是清單時為 `null`
 */
private fun parseListItem(line: String, isInList: Boolean): ListItemLine? {
    val isNested = isInList && indentOf(line) >= NESTED_INDENT
    val bullet = bulletLine.matchEntire(line)
    if (bullet != null) return ListItemLine(number = null, isNested, content = bullet.groupValues[2].trim())
    val numbered = numberedLine.matchEntire(line) ?: return null
    return ListItemLine(number = numbered.groupValues[2], isNested, content = numbered.groupValues[3].trim())
}

/**
 * 一行前面的縮排
 *
 * @param line 原文的一行
 * @return 相當於幾個空格
 */
private fun indentOf(line: String): Int =
    line.takeWhile { it == ' ' || it == '\t' }.fold(0) { width, char -> width + if (char == '\t') TAB_WIDTH else 1 }

/**
 * 分出一段文字裡的粗體；沒有成對的星號照原文保留
 *
 * @param text 不含區塊記號的文字
 * @return 依順序的一般與粗體文字
 */
private fun parseInline(text: String): MarkdownText {
    val spans = mutableListOf<MarkdownSpan>()
    var start = 0
    boldText.findAll(text).forEach { match ->
        if (match.range.first > start) spans += MarkdownSpan(text.substring(start, match.range.first), isBold = false)
        spans += MarkdownSpan(match.groupValues[1], isBold = true)
        start = match.range.last + 1
    }
    if (start < text.length) spans += MarkdownSpan(text.substring(start), isBold = false)
    return MarkdownText(spans)
}

/**
 * 換成可以顯示的文字
 *
 * @receiver 分好粗體的文字
 * @return 加上粗體樣式的文字
 */
private fun MarkdownText.toAnnotatedString(): AnnotatedString = buildAnnotatedString {
    spans.forEach { span ->
        if (span.isBold) {
            withStyle(SpanStyle(fontWeight = FontWeight.Bold)) { append(span.text) }
        } else {
            append(span.text)
        }
    }
}

/** 標題、清單、粗體與段落的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun BLMarkdownTextPreview() {
    val markdown = """
        ## 商品明細總結

        這段期間以**美妝**與服飾為主。

        - **熱門品項**：粉底液 12 件
          - 色號以自然色最多
        - 平均單價約 JPY 3,200

        ### 建議

        1. 補充熱門色號的庫存
        2. 合併同一家店的訂單
    """.trimIndent()
    LKTheme { BLMarkdownText(markdown, Modifier.padding(LKSpacing.spacing16)) }
}
