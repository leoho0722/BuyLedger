package com.leoho.buyledger.ui.designsystem

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.toPixelMap
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.state.ToggleableState
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.captureToImage
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isSelectable
import androidx.compose.ui.test.isToggleable
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.text.TextLayoutResult
import com.leoho.buyledger.R
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.ui.format.currencyName
import com.leoho.buyledger.ui.format.currencySearchName
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing
import org.junit.Rule
import java.util.Locale
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試選擇器顯示的選項、搜尋、單選與複選 */
class BLOptionPickerTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示選擇器的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 顯示幣別使用的語言 */
    private var locale by mutableStateOf(traditionalChinese)

    /** 複選時目前的選擇 */
    private var selectedCategories by mutableStateOf(setOf("食品"))

    /** 依序記下使用者的操作 */
    private val events = mutableListOf<String>()

    /** 驗證幣別的選項在中文顯示名稱，在英文顯示代碼 */
    @Test
    fun optionLabel_幣別選項_中文顯示名稱而且英文顯示代碼() {
        // Given
        val screen = showCurrencies()
        screen.waitForText(PICKER_TITLE)
        val chineseLabels = readOptions(isSelectable())

        // When
        screen.onMain { locale = Locale.ENGLISH }

        // Then
        assertEquals(listOf("新台幣", "日圓", "美元"), chineseLabels)
        assertEquals(listOf("TWD", "JPY", "USD"), readOptions(isSelectable()))
    }

    // spectra-scenario: option-picker / Filter options by search text
    /** 驗證兩種語言都能以代碼或名稱搜尋，不分大小寫 */
    @Test
    fun search_輸入幣別代碼或名稱_只留下符合的列() {
        // Given
        val screen = showCurrencies()
        screen.waitForText(PICKER_TITLE)
        val examples = listOf(
            Triple(traditionalChinese, "TWD", "新台幣"),
            Triple(traditionalChinese, "新台", "新台幣"),
            Triple(traditionalChinese, "usd", "美元"),
            Triple(Locale.ENGLISH, "TWD", "TWD"),
            Triple(Locale.ENGLISH, "new taiwan", "TWD"),
        )

        examples.forEach { (language, query, expectedLabel) ->
            // When
            screen.onMain { locale = language }
            screen.replaceText(SEARCH_LABEL, query)

            // Then
            assertEquals(listOf(expectedLabel), readOptions(isSelectable()), query)
        }
    }

    // spectra-scenario: option-picker / Select an option
    // spectra-scenario: option-picker / Selected option is marked
    /** 驗證單選時標示目前的選擇，點選後回報選項，由呼叫端的狀態關閉 */
    @Test
    fun select_點選另一個選項_回報選項() {
        // Given
        val screen = showCurrencies()
        screen.waitForText(PICKER_TITLE)
        val selectedLabels = readOptions(SemanticsMatcher.expectValue(SemanticsProperties.Selected, true))

        // When
        screen.click("日圓")

        // Then
        assertEquals(listOf("新台幣"), selectedLabels)
        assertEquals(listOf("select JPY"), events)
    }

    // spectra-scenario: option-picker / Clear option composes with the add control
    // spectra-scenario: option-picker / Empty-string selection marks the clear row
    // spectra-scenario: option-picker / Search filters option rows but preserves the clear row
    // spectra-scenario: option-picker / Search yielding no option matches still shows the clear row
    // spectra-scenario: option-picker / Empty state when no options match
    /** 驗證新增與不選擇依序排在選項前面，搜尋時仍然看得到，沒有符合的選項時另外顯示說明 */
    @Test
    fun search_有新增與不選擇時_兩列不受搜尋影響() {
        // Given
        val screen = showCategories(isMultiple = false)
        screen.waitForText(PICKER_TITLE)
        assertTrue(screen.bounds(ADD_LABEL).bottom <= screen.bounds(CLEAR_LABEL).top)
        assertEquals(listOf(CLEAR_LABEL, "飾品", "食品"), readOptions(isSelectable()))
        assertEquals(
            listOf(CLEAR_LABEL),
            readOptions(SemanticsMatcher.expectValue(SemanticsProperties.Selected, true)),
        )

        // When
        screen.replaceText(SEARCH_LABEL, "食")
        val matchedLabels = readOptions(isSelectable())
        screen.replaceText(SEARCH_LABEL, "書")
        val unmatchedLabels = readOptions(isSelectable())

        // Then
        assertEquals(listOf(CLEAR_LABEL, "食品"), matchedLabels)
        assertEquals(listOf(CLEAR_LABEL), unmatchedLabels)
        assertTrue(screen.isShown(ADD_LABEL))
        assertTrue(screen.isShown(EMPTY_TITLE))
    }

    // spectra-scenario: option-picker / Tapping the clear row invokes the clear callback and dismisses
    /** 驗證點選不選擇與新增時各自回報，不算選了選項 */
    @Test
    fun click_點選不選擇與新增_各自回報() {
        // Given
        val screen = showCategories(isMultiple = false)
        screen.waitForText(PICKER_TITLE)

        // When
        screen.click(CLEAR_LABEL)
        screen.click(ADD_LABEL)

        // Then
        assertEquals(listOf("clear", "add"), events)
    }

    // spectra-scenario: option-picker / Toggling rows keeps the sheet open
    // spectra-scenario: option-picker / Deselecting a selected row
    // spectra-scenario: option-picker / Done dismisses with the final selection
    /** 驗證複選時可以勾選與取消，選擇器留在畫面上，按下完成才回報結束 */
    @Test
    fun toggle_複選時勾選與取消_按完成才結束() {
        // Given
        val screen = showCategories(isMultiple = true)
        screen.waitForText(PICKER_TITLE)

        // When
        screen.click("飾品")
        val labelsAfterAdding = readCheckedOptions()
        screen.click("食品")
        val labelsAfterRemoving = readCheckedOptions()
        val isShownBeforeDone = screen.isShown(PICKER_TITLE)
        screen.click(screen.string(R.string.common_action_button_done))

        // Then
        assertEquals(listOf("飾品", "食品"), labelsAfterAdding)
        assertEquals(listOf("飾品"), labelsAfterRemoving)
        assertTrue(isShownBeforeDone)
        assertEquals(listOf("done"), events)
    }

    // spectra-scenario: option-picker / A long option label wraps to multiple lines
    /** 驗證很長的名稱會換行，列跟著變高，不和其他列重疊 */
    @Test
    fun optionLabel_名稱很長_換行而且完整顯示() {
        // Given
        val longName = "限定禮包".repeat(12)

        // When
        val screen = component.show {
            BLOptionPicker(
                title = PICKER_TITLE,
                options = listOf("飾品", longName),
                displayName = { it },
                selection = OptionSelection.Single(selected = longName, onSelect = {}),
                emptyState = OptionEmptyState(EMPTY_TITLE, "請先新增"),
                onDismissRequest = {},
            )
        }
        screen.waitForText(longName)

        // Then
        val shortBounds = screen.bounds("飾品")
        val longBounds = screen.bounds(longName)
        assertTrue(longBounds.height >= shortBounds.height * 2, "名稱沒有換行")
        assertFalse(longBounds.overlaps(shortBounds))
    }

    // spectra-scenario: option-picker / A long clear-row title wraps to multiple lines
    /** 驗證很長的不選擇一列會換行而且完整顯示，勾選圖示對齊第一行 */
    @Test
    fun clearTitle_名稱很長_換行而且勾選圖示對齊第一行() {
        // Given
        val longTitle = "不指定任何限定禮包".repeat(8)
        val screen = component.show {
            BLOptionPicker(
                title = PICKER_TITLE,
                options = listOf("飾品"),
                displayName = { it },
                selection = OptionSelection.Single<String>(selected = null, onSelect = {}),
                emptyState = OptionEmptyState(EMPTY_TITLE, "請先新增"),
                onDismissRequest = {},
                clear = OptionClear(longTitle, isSelected = true, onClick = {}),
            )
        }

        // When
        screen.waitForText(longTitle)
        val markRows = readCheckMarkRows(longTitle)
        val (textTop, firstLineBottom) = readFirstLine(longTitle)

        // Then
        screen.assertNotTruncated(longTitle)
        assertTrue(screen.bounds(longTitle).height >= screen.bounds("飾品").height * 2, "名稱沒有換行")
        assertTrue(markRows.isNotEmpty(), "沒有勾選圖示")
        assertTrue(
            markRows.first() >= textTop && markRows.last() < firstLineBottom,
            "勾選圖示在 $markRows，第一行在 $textTop 到 $firstLineBottom",
        )
    }

    /**
     * 讀取一列最後面的圖示實際畫出的位置
     *
     * @param label 列的名稱
     * @return 有圖示筆畫的像素列，由列的上緣起算
     */
    private fun readCheckMarkRows(label: String): List<Int> {
        val pixels = composeRule.onNode(isSelectable() and hasText(label)).captureToImage().toPixelMap()
        val right = pixels.width - with(composeRule.density) { LKSpacing.spacing20.roundToPx() }
        val columns = right - with(composeRule.density) { LKSize.iconMd.roundToPx() } until right
        val background = pixels[columns.first, 0]
        return (0 until pixels.height).filter { y -> columns.any { pixels[it, y] != background } }
    }

    /**
     * 讀取一列名稱的第一行
     *
     * @param label 列的名稱
     * @return 第一行的上緣與下緣，由列的上緣起算
     */
    private fun readFirstLine(label: String): Pair<Float, Float> {
        val row = composeRule.onNode(isSelectable() and hasText(label)).fetchSemanticsNode()
        // 未合併的樹裡，只有名稱本身帶這段文字
        val text = composeRule.onNode(hasText(label), useUnmergedTree = true).fetchSemanticsNode()
        val layouts = mutableListOf<TextLayoutResult>()
        composeRule.runOnUiThread { text.config[SemanticsActions.GetTextLayoutResult].action?.invoke(layouts) }
        val top = text.positionInRoot.y - row.positionInRoot.y
        return top to top + layouts.single().getLineBottom(0)
    }

    /**
     * 顯示可以搜尋的幣別，目前是新台幣
     *
     * @return 操作畫面的物件
     */
    private fun showCurrencies(): ScreenDriver = component.show {
        BLOptionPicker(
            title = PICKER_TITLE,
            options = listOf("TWD", "JPY", "USD"),
            displayName = { currencyName(it, locale) },
            selection = OptionSelection.Single(selected = "TWD", onSelect = { events += "select $it" }),
            emptyState = OptionEmptyState(EMPTY_TITLE, "請先連線"),
            onDismissRequest = { events += "dismiss" },
            search = OptionSearch(SEARCH_LABEL) { listOf(it, currencySearchName(it, locale)) },
        )
    }

    /**
     * 顯示可以搜尋、新增與不選擇的類別
     *
     * @param isMultiple 是否可以複選；單選時目前沒有選擇
     * @return 操作畫面的物件
     */
    private fun showCategories(isMultiple: Boolean): ScreenDriver = component.show {
        BLOptionPicker(
            title = PICKER_TITLE,
            options = listOf("飾品", "食品"),
            displayName = { it },
            selection = if (isMultiple) {
                OptionSelection.Multiple(
                    selected = selectedCategories,
                    onToggle = {
                        selectedCategories = if (it in selectedCategories) {
                            selectedCategories - it
                        } else {
                            selectedCategories + it
                        }
                    },
                    onDone = { events += "done" },
                )
            } else {
                OptionSelection.Single<String>(selected = null, onSelect = { events += "select $it" })
            },
            emptyState = OptionEmptyState(EMPTY_TITLE, "換個關鍵字再試一次"),
            onDismissRequest = { events += "dismiss" },
            search = OptionSearch(SEARCH_LABEL) { emptyList() },
            clear = OptionClear(CLEAR_LABEL, isSelected = !isMultiple, onClick = { events += "clear" }),
            addition = OptionAddition(ADD_LABEL, onClick = { events += "add" }),
        )
    }

    /**
     * 讀取勾選的選項
     *
     * @return 由上而下的名稱
     */
    private fun readCheckedOptions(): List<String> = readOptions(
        isToggleable() and SemanticsMatcher.expectValue(SemanticsProperties.ToggleableState, ToggleableState.On),
    )

    /**
     * 讀取符合條件的選項
     *
     * @param matcher 選項的條件
     * @return 由上而下的名稱
     */
    private fun readOptions(matcher: SemanticsMatcher): List<String> = composeRule
        .onAllNodes(matcher)
        .fetchSemanticsNodes(atLeastOneRootRequired = false)
        .sortedBy { it.positionInRoot.y }
        .flatMap { node ->
            node.config
                .getOrNull(SemanticsProperties.Text)
                .orEmpty()
                .map { it.text }
        }

    /** 測試共用的名稱 */
    private companion object {

        /** 正體中文 */
        val traditionalChinese: Locale = Locale.forLanguageTag("zh-Hant-TW")

        /** 選擇器的標題 */
        const val PICKER_TITLE = "選擇一個項目"

        /** 搜尋列的提示 */
        const val SEARCH_LABEL = "搜尋名稱"

        /** 不選擇的一列 */
        const val CLEAR_LABEL = "未選擇"

        /** 新增的一列 */
        const val ADD_LABEL = "新增類別"

        /** 沒有選項時的標題 */
        const val EMPTY_TITLE = "沒有符合的項目"
    }
}
