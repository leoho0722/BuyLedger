package com.leoho.buyledger.ui.designsystem

import androidx.compose.material3.Text
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertHasNoClickAction
import androidx.compose.ui.test.assertHeightIsAtLeast
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertIsOff
import androidx.compose.ui.test.assertIsOn
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasStateDescription
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isSelectable
import androidx.compose.ui.test.isSelected
import androidx.compose.ui.test.isToggleable
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.unit.dp
import com.leoho.buyledger.R
import com.leoho.buyledger.ui.overlay.LocalPresentationTracker
import com.leoho.buyledger.ui.overlay.PresentationTracker
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試表單各種列的操作、朗讀的內容與觸控的高度 */
class BLFormRowsTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示各種列的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 依序記下使用者的操作 */
    private val events = mutableListOf<String>()

    /** 驗證名稱與值朗讀成一個元素，可以操作的列都至少 48dp 高 */
    @Test
    fun rows_各種列_朗讀成一個元素而且夠高() {
        // Given／When
        val screen = component.show {
            BLFormSection {
                BLValueRow("訂單編號", "A-1024")
                BLNavigationRow("匯率", onClick = { events += "navigate" }, value = "JPY")
                BLSelectionRow("付款方式", value = null, placeholder = "未選擇", onClick = { events += "select" })
            }
        }

        // Then
        listOf("訂單編號" to "A-1024", "匯率" to "JPY", "付款方式" to "未選擇").forEach { (label, value) ->
            val row = composeRule.onNode(hasText(label)).assertHeightIsAtLeast(48.dp).fetchSemanticsNode()
            assertEquals(listOf(label, value), row.config[SemanticsProperties.Text].map { it.text })
        }
        screen.click("匯率")
        screen.click("付款方式")
        assertEquals(listOf("navigate", "select"), events)
    }

    // spectra-scenario: assistive-announcement-hygiene / Row disclosure indicator is not announced
    /** 驗證列尾的揭露圖示不朗讀，每一列只朗讀名稱與值 */
    @Test
    fun semantics_列尾有揭露圖示_不朗讀圖示() {
        // Given／When
        component.show {
            BLFormSection {
                BLNavigationRow("匯率", onClick = {}, value = "JPY", icon = BLIcons.CurrencyExchange)
                BLSelectionRow("付款方式", value = null, placeholder = "未選擇", onClick = {})
                BLMenuRow(LANGUAGE_LABEL, listOf("正體中文"), "正體中文", displayName = { it }, onSelect = {})
                BLExpandableRow(isExpanded = false, onToggle = {}, header = { Text("可勾選 3 筆") }) {}
            }
        }

        // Then
        composeRule
            .onAllNodes(SemanticsMatcher.keyIsDefined(SemanticsProperties.ContentDescription))
            .assertCountEquals(0)
        val rows = composeRule
            .onAllNodes(hasClickAction())
            .fetchSemanticsNodes()
            .sortedBy { it.positionInRoot.y }
            .map { node -> node.config[SemanticsProperties.Text].map { it.text } }
        assertEquals(
            listOf(
                listOf("匯率", "JPY"),
                listOf("付款方式", "未選擇"),
                listOf(LANGUAGE_LABEL, "正體中文"),
                listOf("可勾選 3 筆"),
            ),
            rows,
        )
    }

    /** 驗證開關的列朗讀名稱與狀態，停用時不能切換 */
    @Test
    fun toggle_點選整列_切換而且朗讀狀態() {
        // Given
        var isOn by mutableStateOf(false)
        var isEnabled by mutableStateOf(true)
        val screen = component.show {
            BLToggleRow("已經對帳", isOn = isOn, onChange = { isOn = it }, enabled = isEnabled)
        }
        val row = composeRule.onNode(isToggleable() and hasText("已經對帳"))
        row.assertIsOff().assertHeightIsAtLeast(48.dp)

        // When
        screen.click("已經對帳")

        // Then
        row.assertIsOn()
        screen.onMain { isEnabled = false }
        row.assertIsNotEnabled()
    }

    /** 驗證選單標示目前的值，選另一個值才回報，顯示期間登記為顯示中 */
    @Test
    fun menu_選擇目前的值與另一個值_只回報改變() {
        // Given
        val tracker = PresentationTracker()
        var language by mutableStateOf("正體中文")
        val screen = component.show {
            CompositionLocalProvider(LocalPresentationTracker provides tracker) {
                BLMenuRow(
                    label = LANGUAGE_LABEL,
                    options = listOf("正體中文", "English"),
                    selected = language,
                    displayName = { it },
                    onSelect = {
                        events += it
                        language = it
                    },
                )
            }
        }

        // When
        screen.click(LANGUAGE_LABEL)
        composeRule.onNode(isSelected()).assertIsDisplayed()
        val isPresenting = screen.onMain { tracker.isPresenting }
        clickOption("正體中文")
        val eventsAfterSameOption = events.toList()
        screen.click(LANGUAGE_LABEL)
        clickOption("English")

        // Then
        assertTrue(isPresenting)
        assertEquals(emptyList(), eventsAfterSameOption)
        assertEquals(listOf("English"), events)
        composeRule.onNode(hasText(LANGUAGE_LABEL) and hasText("English")).assertIsDisplayed()
        assertFalse(screen.onMain { tracker.isPresenting })
    }

    /** 驗證目前的值和選項只有 Unicode 寫法不同時，選單標示那個選項，再選一次不回報 */
    @Test
    fun menu_目前的值是另一種寫法_標示選項而且再選不回報() {
        // Given
        val screen = component.show {
            BLMenuRow(
                label = LANGUAGE_LABEL,
                options = listOf("現金", COMPOSED_NAME),
                selected = DECOMPOSED_NAME,
                displayName = { it },
                onSelect = { events += it },
            )
        }

        // When
        screen.click(LANGUAGE_LABEL)
        composeRule.onNode(isSelected() and hasText(COMPOSED_NAME)).assertIsDisplayed()
        clickOption(COMPOSED_NAME)

        // Then
        assertEquals(emptyList(), events)
    }

    /** 驗證沒有選項時選單不能開啟，仍然顯示目前的值 */
    @Test
    fun menu_沒有選項_不能點選() {
        // Given／When
        component.show {
            BLMenuRow(LANGUAGE_LABEL, options = emptyList(), selected = "—", displayName = { it }, onSelect = {})
        }

        // Then
        composeRule.onNode(hasText(LANGUAGE_LABEL) and hasText("—")).assertIsNotEnabled()
    }

    /** 驗證正在取得內容的列保留名稱與值，以狀態朗讀「載入中」，而且不能點選 */
    @Test
    fun value_正在取得_保留名稱與值而且朗讀載入中() {
        // Given／When
        val screen = component.show { BLValueRow("模型", "Claude Sonnet 5.6", isLoading = true) }

        // Then
        val loading = screen.string(R.string.common_action_label_loading)
        composeRule
            .onNode(hasText("模型") and hasText("Claude Sonnet 5.6") and hasStateDescription(loading))
            .assertIsDisplayed()
            .assertHasNoClickAction()
        assertFalse(screen.isShown(loading), "載入中不應該另外朗讀")
    }

    /** 驗證展開的列朗讀展開或收合，內容只在展開時出現 */
    @Test
    fun expandable_點選標題_展開內容而且朗讀狀態() {
        // Given
        var isExpanded by mutableStateOf(false)
        val screen = component.show {
            BLExpandableRow(isExpanded, onToggle = { isExpanded = !isExpanded }, header = { Text("可勾選 3 筆") }) {
                Text("林書宇")
            }
        }
        val collapsed = screen.string(R.string.orders_filter_label_group_collapsed)
        composeRule.onNode(hasText("可勾選 3 筆") and hasStateDescription(collapsed)).assertIsDisplayed()
        assertFalse(screen.isShown("林書宇"))

        // When
        screen.click("可勾選 3 筆")

        // Then
        val expanded = screen.string(R.string.orders_filter_label_group_expanded)
        composeRule.onNode(hasText("可勾選 3 筆") and hasStateDescription(expanded)).assertIsDisplayed()
        screen.waitForText("林書宇")
    }

    /** 驗證數字列的名稱只由欄位朗讀一次，單位以狀態朗讀 */
    @Test
    fun number_有單位_名稱與單位由欄位朗讀() {
        // Given／When
        val screen = component.show {
            BLNumberRow("手續費", value = "3.5", onValueChange = {}, fractionDigits = 0..2, unit = "%")
        }

        // Then
        composeRule.onNode(hasContentDescription("手續費") and hasStateDescription("%")).assertIsDisplayed()
        assertFalse(screen.isShown("手續費"), "名稱不應該另外朗讀")
        assertEquals("3.5", screen.fieldText("手續費"))
    }

    /** 驗證字級兩倍時名稱與值上下排列，兩者都完整顯示 */
    @Test
    fun layout_字級兩倍_名稱與值上下排列() {
        // Given／When
        val screen = component.show(fontScale = 2f) {
            BLFormSection { BLNavigationRow("預設付款方式", onClick = {}, value = "銀行匯款與無卡存款") }
        }

        // Then
        composeRule.onNodeWithText("預設付款方式").assertIsDisplayed()
        assertTrue(screen.bounds("預設付款方式").bottom <= screen.bounds("銀行匯款與無卡存款").top)
    }

    /** 驗證訊息可以重試，錯誤的訊息出現時會朗讀 */
    @Test
    fun message_有按鈕的錯誤_朗讀訊息而且可以重試() {
        // Given
        val screen = component.show {
            BLFormMessage("付款方式讀取失敗", actionLabel = "重試", onAction = { events += "retry" })
        }

        // When
        screen.click("重試")

        // Then
        assertEquals(listOf("retry"), events)
        val message = composeRule.onNodeWithText("付款方式讀取失敗").fetchSemanticsNode()
        assertTrue(SemanticsProperties.LiveRegion in message.config)
    }

    /**
     * 點選選單的一個選項；目前的值也顯示在列上，所以只看選項
     *
     * @param label 選項的名稱
     */
    private fun clickOption(label: String) {
        composeRule.onNode(isSelectable() and hasText(label)).performClick()
        composeRule.waitForIdle()
    }

    /** 測試共用的名稱 */
    private companion object {

        /** 有選單的列 */
        const val LANGUAGE_LABEL = "語言"

        /** 「が」是一個字元的名稱 */
        const val COMPOSED_NAME = "\u304Cま口"

        /** 和 [COMPOSED_NAME] 相同，「が」寫成「か」加濁點 */
        const val DECOMPOSED_NAME = "\u304B\u3099ま口"
    }
}
