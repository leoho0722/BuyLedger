package com.leoho.buyledger.guards

import java.io.File
import kotlin.io.path.createTempDirectory
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

/** 守住「畫面的顏色、尺寸與元件只來自 LeoKit 或 App 設計系統」 */
class AndroidVisualTokenScanTest {

    /** 目前的例外 */
    private val allowances = listOf(
        VisualTokenAllowance("Text", reason = "LeoKit 沒有文字元件；顏色與字級由畫面取自 LKTheme"),
        VisualTokenAllowance("Icon", reason = "LeoKit 只有圖示 (LKIcons)，沒有顯示圖示的元件"),
        VisualTokenAllowance("HorizontalDivider", reason = "LeoKit 沒有分隔線；粗細與顏色由畫面取自 LeoKit"),
        VisualTokenAllowance("Scaffold", reason = "LeoKit 沒有放置頂端列、底部列與內容的骨架"),
        VisualTokenAllowance(
            "ExperimentalMaterial3Api",
            reason = "LKSheet 的參數是 Material 3 的實驗性型別",
            path = "navigation/OverlaySceneStrategy.kt",
        ),
        VisualTokenAllowance(
            "SheetState",
            reason = "LKSheet 的參數型別",
            path = "navigation/OverlaySceneStrategy.kt",
        ),
        VisualTokenAllowance(
            "rememberModalBottomSheetState",
            reason = "建立 LKSheet 需要的狀態",
            path = "navigation/OverlaySceneStrategy.kt",
        ),
        VisualTokenAllowance(
            reason = "LeoKit 沒有分類色、主視覺漸層與熱度圖的深淺，App 自己的色碼只寫在這個檔案",
            path = "designsystem/LedgerPalette.kt",
        ),
        VisualTokenAllowance(
            reason = "LeoKit 沒有圖表的尺寸，只寫在這個檔案",
            path = "designsystem/chart/ChartDefaults.kt",
        ),
        VisualTokenAllowance(
            "Color.Black",
            reason = "圖示的路徑要有顏色才會畫出來，實際的顏色由 Icon 的 tint 決定",
            path = "designsystem/BLIcons.kt",
        ),
    )

    /** 放測試用檔案的暫存目錄 */
    private val root: File = createTempDirectory("visual-tokens").toFile()

    /** 刪除暫存目錄 [root] */
    @AfterTest
    fun deleteFiles() {
        root.deleteRecursively()
    }

    // spectra-scenario: leokit-adoption / A hard-coded padding
    // spectra-scenario: leokit-adoption / A Material component on a screen
    /** 驗證全部畫面沒有寫死的數值與允許清單以外的 Material 元件，失敗時列出檔案與行號 */
    @Test
    fun scanVisualTokens_全部畫面_只有允許清單的例外() {
        // When
        // 單元測試的工作目錄是模組的目錄
        val violations = scanVisualTokens(File(SCREENS_DIRECTORY)).outside(allowances)

        // Then
        assertEquals("", violations.joinToString("\n"), "改用 LeoKit 的 token 與元件，或 App 設計系統")
    }

    // spectra-scenario: leokit-adoption / An exception that nothing uses
    /** 驗證允許清單的每一項都還有畫面使用，失敗時列出用不到的例外 */
    @Test
    fun allowances_全部畫面_每一項都有使用() {
        // Given
        val uses = scanVisualTokens(File(SCREENS_DIRECTORY))

        // When
        val unused = allowances.unusedIn(uses)

        // Then
        assertEquals(emptyList(), unused)
    }

    // spectra-scenario: leokit-adoption / An exception that nothing uses
    /** 驗證畫面不再使用一個元件之後，只列出它的例外 */
    @Test
    fun unusedIn_有一項沒有畫面使用_只列出那一項() {
        // Given
        val allowed = listOf("Text", "Button").map { VisualTokenAllowance(it, reason = "測試") }
        val uses = listOf(VisualTokenUse("orders/OrderRow.kt", line = 3, name = "Text"))

        // When
        val unused = allowed.unusedIn(uses)

        // Then
        assertEquals(listOf<String?>("Button"), unused.map { it.name })
    }

    // spectra-scenario: leokit-adoption / A hard-coded padding
    /** 驗證畫面寫死內距時指出檔案與行號 */
    @Test
    fun scanVisualTokens_寫死的內距_指出檔案與行號() {
        // Given
        root.resolve("orders").mkdirs()
        root.resolve("orders/OrderRow.kt").writeText(
            """
            import androidx.compose.ui.unit.dp

            fun row() = Modifier.padding(13.dp)
            """.trimIndent(),
        )

        // When
        val violations = scanVisualTokens(root).outside(allowances)

        // Then
        assertEquals(listOf("orders/OrderRow.kt:3 13.dp"), violations.map { it.toString() })
    }

    // spectra-scenario: leokit-adoption / A color outside the palette file
    /** 驗證 App 設計系統只有色票檔可以寫色碼，其他元件指出檔案與行號 */
    @Test
    fun scanVisualTokens_設計系統的元件寫色碼_只指出色票以外的檔案() {
        // Given
        root.resolve("designsystem").mkdirs()
        listOf("BLBadge.kt", "LedgerPalette.kt").forEach { name ->
            root.resolve("designsystem/$name").writeText("package test\n\nval accent = Color(0xFF0088FF)\n")
        }

        // When
        val violations = scanVisualTokens(root).outside(allowances)

        // Then
        assertEquals(listOf("designsystem/BLBadge.kt:3 Color(0xFF0088FF)"), violations.map { it.toString() })
    }

    // spectra-scenario: leokit-adoption / A Material component on a screen
    /** 驗證畫面與共用的元件直接使用 Material 3 的按鈕時指出檔案與行號，只有 App 設計系統可以使用 */
    @Test
    fun scanVisualTokens_直接使用Material元件_只指出設計系統以外的檔案() {
        // Given
        val source = "package test\n\nimport androidx.compose.material3.Button\n"
        listOf("components/OrderRow.kt", "designsystem/chart/BarChart.kt", "orders/OrderScreen.kt").forEach { path ->
            root.resolve(path).apply { parentFile?.mkdirs() }.writeText(source)
        }

        // When
        val violations = scanVisualTokens(root).outside(allowances)

        // Then
        val expected = listOf("components/OrderRow.kt:3 Button", "orders/OrderScreen.kt:3 Button")
        assertEquals(expected, violations.map { it.toString() })
    }

    // spectra-scenario: leokit-adoption / An allowed exception
    /** 驗證允許清單的例外只適用同一個名稱與指定的檔案 */
    @Test
    fun outside_允許清單的例外_只略過同一個檔案的同一個名稱() {
        // Given
        val allowed = listOf(VisualTokenAllowance("13.dp", reason = "測試", path = "orders/OrderRow.kt"))
        val uses = listOf(
            VisualTokenUse("orders/OrderRow.kt", line = 3, name = "13.dp"),
            VisualTokenUse("orders/OrderRow.kt", line = 4, name = "14.dp"),
            VisualTokenUse("orders/OrderScreen.kt", line = 5, name = "13.dp"),
        )

        // When
        val violations = uses.outside(allowed)

        // Then
        assertEquals(uses.drop(1), violations)
    }

    // spectra-scenario: leokit-adoption / An allowed exception
    /** 驗證沒有指定名稱的例外允許整個檔案，其他檔案仍然受檢查 */
    @Test
    fun outside_沒有指定名稱的例外_略過整個檔案() {
        // Given
        val allowed = listOf(VisualTokenAllowance(reason = "測試", path = "designsystem/LedgerPalette.kt"))
        val uses = listOf(
            VisualTokenUse("designsystem/LedgerPalette.kt", line = 3, name = "Color(0xFF112233)"),
            VisualTokenUse("designsystem/LedgerPalette.kt", line = 4, name = "13.dp"),
            VisualTokenUse("designsystem/BLButton.kt", line = 5, name = "Color(0xFF112233)"),
        )

        // When
        val violations = uses.outside(allowed)

        // Then
        assertEquals(uses.drop(2), violations)
    }

    /** 驗證例外沒有寫理由，或名稱與檔案都沒有指定時不能建立 */
    @Test
    fun allowance_缺少理由或範圍_不能建立() {
        assertFailsWith<IllegalArgumentException> { VisualTokenAllowance("13.dp", reason = " ") }
        assertFailsWith<IllegalArgumentException> { VisualTokenAllowance(reason = "測試") }
    }

    /** 驗證每一種寫死數值、顏色與引用 Material 元件的寫法都會找到，包含寫在字串樣板裡的 */
    @Test
    fun visualTokenUses_各種寫死的寫法_全部找到() {
        // Given
        val namesByLine = mapOf(
            "Modifier.padding(horizontal = 13.dp, vertical = 1.5f.dp)" to listOf("13.dp", "1.5f.dp"),
            "val size = (base + 1).dp" to listOf(").dp"),
            "val inset = padding.dp" to listOf("padding.dp"),
            "val inset = Dp(13f)" to listOf("Dp(13f)"),
            "Text(title, fontSize = 17.sp)" to listOf("17.sp"),
            "TextStyle(letterSpacing = 0.1.em)" to listOf("0.1.em"),
            "Text(\"\${size ?: \"無\"} \${13.dp}\")" to listOf("13.dp"),
            "Modifier.background(Color(0xFF112233))" to listOf("Color(0xFF112233)"),
            "Modifier.background(Color.Red)" to listOf("Color.Red"),
            "Modifier.background(Color.hsl(1f, 1f, 1f))" to listOf("Color.hsl"),
            "Modifier.width(\n    size.value\n        .toInt()\n        .dp,\n)" to listOf(").dp"),
            "Modifier.width(\n    base\n        .dp,\n)" to listOf("base.dp"),
            "Color\n    .hsl(\n        1f,\n    ).copy(alpha = 0.5f)" to listOf("Color.hsl"),
            "Modifier.background(colorResource(R.color.accent))" to listOf("colorResource"),
            "Modifier.padding(dimensionResource(R.dimen.inset))" to listOf("dimensionResource"),
            "import androidx.compose.material3.*" to listOf("*"),
            "import androidx.compose.material3.Button as MaterialButton" to listOf("Button"),
            "import androidx.compose.material.icons.Icons" to listOf("icons.Icons"),
            "androidx.compose.material3.Button(onClick = {}) {}" to listOf("Button"),
        )

        // When
        val found = namesByLine.mapValues { (line, _) -> visualTokenUses("orders/OrderRow.kt", line).map { it.name } }

        // Then
        assertEquals(namesByLine, found)
    }

    /** 驗證 token、沒有顏色的常數、字級倍率，以及註解與字串裡的文字都不會誤判 */
    @Test
    fun visualTokenUses_可以使用的寫法_不會誤判() {
        // Given
        val source = """
            import androidx.compose.ui.graphics.Color
            import androidx.compose.ui.unit.Dp
            import androidx.compose.ui.unit.dp
            // Modifier.padding(13.dp)
            /* Color(0xFF112233)
               androidx.compose.material3.Button */
            val inset: Dp = LKSpacing.spacing16 + LKSize.avatarMd
            val shown = Modifier.weight(1f).background(LKTheme.colors.bgCanvas)
            val tint = if (isPlain) Color.Unspecified else Color.Transparent
            val scale = LocalDensity.current.fontScale >= 1.5f
            val height = with(density) { heightPixels.toDp() }
            val text = "13.dp // " + 'a' + "\"Color.Red"
            val colors = CardColors(containerColor = LKTheme.colors.bgElevated)
        """.trimIndent()

        // When
        val uses = visualTokenUses("orders/OrderRow.kt", source)

        // Then
        assertEquals(emptyList(), uses)
    }

    /** 驗證跨行的註解與字串不影響後面的行號 */
    @Test
    fun visualTokenUses_前面有跨行的註解_行號不變() {
        // Given
        val source = "/**\n * 說明\n */\nval text = \"\"\"\n13.dp \${name}\n\"\"\"\nval inset = 13.dp\n"

        // When
        val uses = visualTokenUses("orders/OrderRow.kt", source)

        // Then
        assertEquals(listOf(VisualTokenUse("orders/OrderRow.kt", line = 7, name = "13.dp")), uses)
    }

    /** 驗證拆成多行的寫法回報開始的那一行，緊接在匯入後面的程式不會被當成匯入 */
    @Test
    fun visualTokenUses_數值拆成多行_回報開始的行號() {
        // Given
        val source = "import androidx.compose.ui.unit.dp\nval inset = base\n    .dp\nval gap = 13.dp"

        // When
        val uses = visualTokenUses("orders/OrderRow.kt", source)

        // Then
        val expected = listOf(
            VisualTokenUse("orders/OrderRow.kt", line = 2, name = "base.dp"),
            VisualTokenUse("orders/OrderRow.kt", line = 4, name = "13.dp"),
        )
        assertEquals(expected, uses)
    }

    /** 驗證目錄裡沒有原始碼時失敗，不會當成沒有違規 */
    @Test
    fun scanVisualTokens_目錄沒有原始碼_失敗() {
        assertFailsWith<IllegalStateException> { scanVisualTokens(root) }
    }

    /** 掃描用到的常數 */
    private companion object {

        /** 畫面原始碼的目錄 */
        const val SCREENS_DIRECTORY = "src/main/kotlin/com/leoho/buyledger/ui"
    }
}
