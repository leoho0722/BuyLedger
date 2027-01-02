package com.leoho.buyledger.ui.components

import androidx.compose.foundation.clickable
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.SemanticsConfiguration
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.DeviceConfigurationOverride
import androidx.compose.ui.test.Locales
import androidx.compose.ui.test.assertHasClickAction
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.text.intl.LocaleList
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.ui.designsystem.ComponentRule
import com.leoho.buyledger.ui.format.formatRevenueAndProfit
import com.leoho.buyledger.ui.format.formatTwd
import io.github.leoho0722.leokit.tokens.LKSize
import org.junit.Rule
import java.time.ZoneOffset
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試訂單列朗讀的內容、沒有商品名稱時的文字、右欄的兩種內容、上下間距與字級放大後的排列 */
class BLOrderRowTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示訂單列的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 商品類別的名稱 */
    private var categories by mutableStateOf(listOf("服飾", "美妝"))

    /** 右欄的內容 */
    private var trailing by mutableStateOf<OrderRowTrailing>(statusAndProfit)

    // spectra-scenario: assistive-element-grouping / Order row is one traversal stop
    // spectra-scenario: assistive-element-grouping / Customer name is announced once
    // spectra-scenario: order-row-summary / Status variant
    /** 驗證整列是一個可以點選的元素，名稱只朗讀一次，金額以狀態朗讀 */
    @Test
    fun semantics_狀態與獲利_整列朗讀成一個元素() {
        // Given／When
        val screen = showRow()

        // Then
        composeRule.onNodeWithTag(ROW_TAG).assertHasClickAction()
        val locale = screen.locale
        val row = readRow()
        val spokenTexts = listOf(
            "林書宇",
            "羊毛大衣 x1",
            "服飾、美妝",
            screen.string(OrderStatus.ARRIVED.titleId),
        )
        assertEquals(spokenTexts, row[SemanticsProperties.Text].map { it.text })
        assertFalse(SemanticsProperties.ContentDescription in row, "頭像不應該再朗讀一次名稱")
        assertEquals(formatRevenueAndProfit("2500", "480", locale), row[SemanticsProperties.StateDescription])
    }

    /** 驗證英文時沒有商品名稱的列顯示英文的預設名稱，沒有正體中文的 */
    @Test
    fun itemSummary_英文而且沒有商品名稱_顯示英文的預設名稱() {
        // Given／When
        val screen = showUnnamedRow("en")

        // Then
        val texts = screen.texts
        assertTrue(ENGLISH_UNNAMED_ITEM in texts, "畫面上的文字：$texts")
        assertFalse(CHINESE_UNNAMED_ITEM in texts, "英文的畫面有正體中文：$texts")
    }

    /** 驗證正體中文時沒有商品名稱的列顯示正體中文的預設名稱 */
    @Test
    fun itemSummary_正體中文而且沒有商品名稱_顯示正體中文的預設名稱() {
        // Given／When
        val screen = showUnnamedRow("zh-Hant-TW")

        // Then
        val texts = screen.texts
        assertTrue(CHINESE_UNNAMED_ITEM in texts, "畫面上的文字：$texts")
        assertFalse(ENGLISH_UNNAMED_ITEM in texts, "正體中文的畫面有英文：$texts")
    }

    // spectra-scenario: order-row-summary / Charged-amount variant
    /** 驗證改成客戶實付時，右欄只有實付金額與名稱，左欄不變 */
    @Test
    fun trailing_客戶實付_不顯示狀態與獲利() {
        // Given
        val screen = showRow()

        // When
        screen.onMain { trailing = OrderRowTrailing.ChargedAmount("980") }

        // Then
        val texts = screen.texts
        assertTrue(screen.string(R.string.orders_edit_label_customer_payment) in texts)
        assertTrue("羊毛大衣 x1" in texts)
        assertFalse(screen.string(OrderStatus.ARRIVED.titleId) in texts)
        val locale = screen.locale
        assertEquals(formatTwd("980", locale), readRow()[SemanticsProperties.StateDescription])
    }

    // spectra-scenario: order-row-summary / Category absent
    // spectra-scenario: order-row-summary / Category absent / category rendering by value
    /** 驗證類別是空的或只有空白時，不顯示類別也不留下空的徽章 */
    @Test
    fun categories_空的或只有空白_不顯示類別() {
        // Given
        val screen = showRow()
        val textCount = readRow()[SemanticsProperties.Text].size

        listOf(emptyList<String>(), listOf("   ")).forEach { names ->
            // When
            screen.onMain { categories = names }

            // Then
            assertEquals(textCount - 1, readRow()[SemanticsProperties.Text].size)
        }
    }

    // spectra-scenario: order-row-summary / Symmetric spacing around the category tag
    // spectra-scenario: order-row-summary / Symmetric spacing around the category tag / spacing values
    /** 驗證內容到上下分隔線的距離和內容行距同樣是 8 dp，分類上下的距離相同 */
    @Test
    fun layout_最後一行是分類_內容行距與到分隔線的距離相同() {
        // Given／When
        // 兩行商品讓左欄比右欄高，列的高度由左欄決定
        val screen = showRow(itemSummary = "羊毛大衣 x1\n圍巾 x2")

        // Then
        val spacing = 8 * screen.activity.resources.displayMetrics.density
        val row = composeRule.onNodeWithTag(ROW_TAG).fetchSemanticsNode().boundsInRoot
        val name = screen.bounds("林書宇")
        val summary = screen.bounds("羊毛大衣 x1\n圍巾 x2")
        val category = screen.bounds("服飾、美妝")
        assertEquals(spacing, name.top - row.top, 1f, "上方分隔線到名稱")
        assertEquals(spacing, summary.top - name.bottom, 1f, "名稱到商品")
        // 徽章的文字上下內距相同，所以文字到上下兩邊的距離相同時，徽章上下的間距也相同
        assertEquals(category.top - summary.bottom, row.bottom - category.bottom, 1f, "分類上下")
    }

    /** 驗證沒有日期與分類、右欄只有實付金額時，列高仍至少 48 dp */
    @Test
    fun layout_內容最少的列_高度至少48dp() {
        // Given
        val screen = showRow()

        // When
        screen.onMain {
            categories = emptyList()
            trailing = OrderRowTrailing.ChargedAmount("980")
        }

        // Then
        val minimum = LKSize.tapMinAndroid.value * screen.activity.resources.displayMetrics.density
        val height = composeRule
            .onNodeWithTag(ROW_TAG)
            .fetchSemanticsNode()
            .boundsInRoot.height
        assertTrue(height >= minimum, "列高 $height 小於 $minimum")
    }

    // spectra-scenario: dynamic-type-adaptation / Order row stacks its trailing column
    /** 驗證字級兩倍時狀態與金額移到商品下方，和名稱靠同一側對齊 */
    @Test
    fun layout_字級兩倍_狀態與金額在商品下方() {
        // Given／When
        val screen = showRow(fontScale = 2f)

        // Then
        val status = screen.bounds(screen.string(OrderStatus.ARRIVED.titleId))
        val summary = screen.bounds("羊毛大衣 x1")
        assertTrue(status.top >= summary.bottom, "狀態要在商品下方")
        assertEquals(summary.left, screen.bounds("林書宇").left)
    }

    /**
     * 顯示一列可以點選的訂單
     *
     * @param fontScale 字級的倍率
     * @param itemSummary 商品摘要
     * @return 操作畫面的物件
     */
    private fun showRow(fontScale: Float = 1f, itemSummary: String = "羊毛大衣 x1"): ScreenDriver =
        component.show(fontScale) { SampleRow(itemSummary) }

    /**
     * 以指定的語言顯示一列沒有商品名稱的訂單
     *
     * @param languageTag 語言代碼
     * @return 操作畫面的物件
     */
    private fun showUnnamedRow(languageTag: String): ScreenDriver = component.show {
        val languages = DeviceConfigurationOverride.Locales(LocaleList(languageTag))
        DeviceConfigurationOverride(languages) { SampleRow(itemSummary = null) }
    }

    /**
     * 一列可以點選的訂單
     *
     * @param itemSummary 商品摘要；沒有商品名稱時為 `null`
     */
    @Composable
    private fun SampleRow(itemSummary: String?) {
        BLOrderRow(
            customerName = "林書宇",
            orderedAtEpochMillis = 0,
            itemSummary = itemSummary,
            categories = categories,
            trailing = trailing,
            timeZone = ZoneOffset.UTC,
            modifier = Modifier.testTag(ROW_TAG).clickable {},
            isShowingDate = false,
        )
    }

    /**
     * 讀取整列朗讀的內容
     *
     * @return 合併後的語意
     */
    private fun readRow(): SemanticsConfiguration = composeRule.onNodeWithTag(ROW_TAG).fetchSemanticsNode().config

    /** 測試共用的內容 */
    private companion object {

        /** 辨識訂單列的標籤 */
        const val ROW_TAG = "row"

        /** 沒有商品名稱時的英文 */
        const val ENGLISH_UNNAMED_ITEM = "Unnamed Item"

        /** 沒有商品名稱時的正體中文 */
        const val CHINESE_UNNAMED_ITEM = "未命名商品"

        /** 已到貨的訂單 */
        val statusAndProfit = OrderRowTrailing.StatusAndProfit(OrderStatus.ARRIVED, revenue = "2500", profit = "480")
    }
}
