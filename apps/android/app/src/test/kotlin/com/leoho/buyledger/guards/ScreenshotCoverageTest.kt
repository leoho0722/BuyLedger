package com.leoho.buyledger.guards

import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** 組裝其他畫面，自己沒有內容可以截圖的檔案 */
private val containerScreens = setOf("AppScreen.kt", "BLScreen.kt", "RootScreen.kt")

/** 顯示對話框的 Preview，截圖工具只會畫出空白 */
private val dialogPreviews = setOf("QuoteScreenShareUnavailablePreview", "SettingsScreenAlertPreview")

/** Preview 函式的宣告，第一組是名稱 */
private val previewDeclaration = Regex("""\bfun (\w+Preview)\(""")

/** 截圖測試的函式，從標註到下一個宣告之前；沒有標註 `@PreviewTest` 的函式不會截圖 */
private val screenshotFunction = Regex("""@PreviewTest\b[\s\S]*?\bfun\b[\s\S]*?(?=\n[@\w]|\z)""")

/** 確認每個畫面都有截圖測試；新增的畫面或 Preview 沒有參考圖時，CI 的截圖比對不會發現 */
class ScreenshotCoverageTest {

    /** 驗證每個畫面檔都有 Preview，而且對話框以外的 Preview 都用在截圖測試 */
    @Test
    fun uncoveredPreviews_全部畫面_沒有缺漏() {
        // Given
        // 單元測試的工作目錄是模組的目錄
        val screens = File(SOURCE_ROOT, "ui")
            .walkTopDown()
            .filter { it.name.endsWith("Screen.kt") && it.name !in containerScreens }
            .associate { it.name to it.readText() }
        val screenshots = File("src/screenshotTest")
            .walkTopDown()
            .filter { it.extension == "kt" }
            .joinToString("\n") { it.readText() }

        // When
        val problems = uncoveredPreviews(screens, screenshots)

        // Then
        assertTrue(screens.isNotEmpty(), "沒有掃到任何畫面")
        assertEquals("", problems.joinToString("\n"))
    }

    /** 驗證沒有 Preview 的畫面與沒有截圖的 Preview 都會列出；名稱較長的另一個 Preview、沒有標註或標註寫在註解裡的函式都不算 */
    @Test
    fun uncoveredPreviews_缺少Preview或截圖_逐項列出() {
        // Given
        val screens = mapOf(
            "FeesScreen.kt" to "internal fun FeesScreenPreview() {}",
            "FXScreen.kt" to "internal fun FXScreenPreview() {}\ninternal fun FXScreenFailedPreview() {}",
            "MediaScreen.kt" to "internal fun MediaScreenPreview() {}",
            "MoreScreen.kt" to "fun MoreScreen() {}",
            "QuoteScreen.kt" to "internal fun QuoteScreenPreview() {}",
            "StoresScreen.kt" to "internal fun StoresScreenPreview() {}",
        )
        val screenshots = """
            |@PreviewTest
            |private fun FXScreenFailedScreenshot() {
            |    FXScreenFailedPreview()
            |}
            |
            |private fun QuoteScreenScreenshot() {
            |    QuoteScreenPreview()
            |}
            |
            |// @PreviewTest
            |private fun FeesScreenScreenshot() {
            |    FeesScreenPreview()
            |}
            |
            |@PreviewTest
            |private fun StoresScreenScreenshot() = StoresScreenPreview()
            |
            |private fun MediaScreenScreenshot() {
            |    MediaScreenPreview()
            |}
        """.trimMargin()

        // When
        val problems = uncoveredPreviews(screens, screenshots)

        // Then
        val expected = listOf(
            "FeesScreen.kt：FeesScreenPreview 沒有截圖測試",
            "FXScreen.kt：FXScreenPreview 沒有截圖測試",
            "MediaScreen.kt：MediaScreenPreview 沒有截圖測試",
            "MoreScreen.kt：沒有 Preview",
            "QuoteScreen.kt：QuoteScreenPreview 沒有截圖測試",
        )
        assertEquals(expected, problems)
    }

    /**
     * 找出沒有截圖測試的畫面
     *
     * @param screens 畫面的檔名與內容
     * @param screenshots 全部截圖測試的內容
     * @return 每個問題一行，沒有問題時是空的
     */
    private fun uncoveredPreviews(screens: Map<String, String>, screenshots: String): List<String> {
        val captured = screenshotFunction.findAll(codeOf(screenshots)).joinToString("\n") { it.value }
        return screens.flatMap { (file, source) ->
            val previews = previewDeclaration.findAll(source).map { it.groupValues[1] }.toList()
            val uncovered = (previews - dialogPreviews).filterNot { Regex("""\b$it\(""").containsMatchIn(captured) }
            if (previews.isEmpty()) listOf("$file：沒有 Preview") else uncovered.map { "$file：$it 沒有截圖測試" }
        }
    }
}
