package com.leoho.buyledger.guards

import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** 不檢查的目錄：日期、名單與時段的寫法依語言不同，由格式化直接產生 */
private const val FORMAT_DIRECTORY = "format"

/** 中文不會顯示在畫面上的檔案，與理由 */
private val allowedFiles = mapOf("AiSummaryOpenRequest.kt" to "只在除錯時使用的 toString")

/** 最外層的宣告，第一組是名稱 */
private val topLevelDeclaration = Regex(
    """^(?:[a-z]+ )*(?:val|var|fun|class|object|interface) (?:<[^>]+> )?(?:[\w<>?, ]+\.)?(\w+)""",
    RegexOption.MULTILINE,
)

/** 預覽與預覽資料的名稱 */
private val previewName = Regex("""^(?:preview|sample)|Preview$""")

/** 給開發者看的訊息：紀錄與程式錯誤 */
private val developerMessage = Regex("""\b(?:Log\s*\.\s*\w+|logWarning|require|check)\s*\(""")

/** 確認畫面的文字都來自字串資源；直接寫在程式裡的中文不會隨語言改變，字串資源的比對也看不到 */
class WrittenTextScanTest {

    // spectra-scenario: app-localization / English mode has no shipped static Chinese residue
    /** 驗證畫面的程式裡沒有直接寫出的中文 */
    @Test
    fun writtenTexts_全部畫面_沒有寫死的中文() {
        // Given
        // 單元測試的工作目錄是模組的目錄
        val root = File(SOURCE_ROOT, "ui")
        val sources = root.walkTopDown()
            .filter { it.extension == "kt" && it.name !in allowedFiles }
            .filterNot { it.startsWith(File(root, FORMAT_DIRECTORY)) }
            .associate { it.name to it.readText() }

        // When
        val texts = sources.flatMap { (file, source) -> writtenTexts(source).map { "$file：$it" } }

        // Then
        assertTrue(sources.isNotEmpty(), "沒有掃到任何畫面")
        assertEquals("", texts.joinToString("\n"))
    }

    /** 驗證宣告裡的中文都會列出，註解、預覽資料與給開發者看的訊息不算 */
    @Test
    fun writtenTexts_各種位置的中文_只列出畫面會顯示的() {
        // Given
        val source = $$"""
            /** 顯示 "標題" 的畫面 */
            @Composable
            internal fun TitleScreen(name: String) {
                // 顯示 "標題"
                Text("標題")
                Text(text = if (name == "https://example.com") "網址" else name)
                Text("${name.ifEmpty { "無" }}")
                Text("名稱：$name")
                Log.w(TAG, "沒有名稱")
                require(name.isNotEmpty()) { "沒有名稱" }
            }

            private val previewTitle = Title("範例")

            private fun sampleTitle() = Title("範例")

            @Composable
            internal fun TitleScreenPreview() {
                TitleScreen("範例")
            }

            private val Title.label: String
                get() = "標籤"
        """.trimIndent()

        // When
        val texts = writtenTexts(source)

        // Then
        assertEquals(listOf("標題", "網址", "無", "名稱：", "標籤"), texts)
    }

    /**
     * 找出直接寫在程式裡、畫面會顯示的中文
     *
     * @param source 一個檔案的內容
     * @return 依順序的中文字串，不含引號與樣板
     */
    private fun writtenTexts(source: String): List<String> {
        val declarations = topLevelDeclaration.findAll(source).toList()
        return stringsOf(source)
            .filter { it.text.any { char -> Character.isIdeographic(char.code) } }
            .filterNot { string ->
                val name = declarations.lastOrNull { it.range.first < string.start }?.groupValues?.get(1)
                name != null && previewName.containsMatchIn(name)
            }
            .filterNot { string ->
                val lineStart = source.lastIndexOf('\n', string.start) + 1
                developerMessage.containsMatchIn(source.substring(lineStart, string.start))
            }
            .map { it.text }
    }
}
