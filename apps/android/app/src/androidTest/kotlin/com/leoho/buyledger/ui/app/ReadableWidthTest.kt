package com.leoho.buyledger.ui.app

import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.unit.toSize
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.assertCenteredAtMaxWidth
import com.leoho.buyledger.testing.openCampaign
import com.leoho.buyledger.testing.openNewOrder
import com.leoho.buyledger.testing.openOrder
import com.leoho.buyledger.testing.openOrders
import com.leoho.buyledger.ui.components.BLTestTags
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue
import org.junit.Rule

/** 以正式 App 驗證寬的畫面上，訂單與開團的畫面限制內容寬度並置中，以及訂單詳情的區段排列 */
class ReadableWidthTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "ReadableWidthTest")

    /** 驗證視窗比內容的最大寬度還寬時，訂單清單的列限制寬度，而且在畫面中間 */
    @Test
    fun rotate_訂單清單橫向比內容寬_限制寬度並置中() {
        // Given
        val screen = app.launch(SeedProfile.FULL_ORDERS)
        screen.openOrders()
        val rowTag = BLTestTags.order(SeedFixtures.Orders.FULL_LATEST)

        // When
        screen.rotate()
        screen.scrollListToTag(rowTag)
        val row = composeRule.onNodeWithTag(rowTag).fetchSemanticsNode()

        // Then
        screen.assertCenteredAtMaxWidth(row.boundsInWindow)
    }

    /** 驗證視窗比內容的最大寬度還寬時，訂單詳情的商品列限制寬度，而且在畫面中間 */
    @Test
    fun rotate_訂單詳情橫向比內容寬_限制寬度並置中() {
        // Given
        val screen = app.launch(SeedProfile.FULL_ORDERS)
        screen.openOrder(SeedFixtures.Orders.FULL_LATEST)

        // When
        screen.rotate()
        screen.waitForText(FIRST_ITEM)
        val row = composeRule.onNode(hasText(FIRST_ITEM)).performScrollTo()

        // Then
        screen.assertCenteredAtMaxWidth(row.fetchSemanticsNode().boundsInWindow)
    }

    /** 驗證視窗比內容的最大寬度還寬時，開團詳情的列限制寬度，而且在畫面中間 */
    @Test
    fun rotate_開團詳情橫向比內容寬_限制寬度並置中() {
        // Given
        val screen = app.launch(SeedProfile.CAMPAIGNS_WITH_ORDERS)
        screen.openCampaign(SeedFixtures.Campaigns.KOREA_ID)
        val rowLabel = screen.string(R.string.campaigns_detail_label_opening_date)

        // When
        screen.rotate()
        screen.waitForText(rowLabel)
        val row = composeRule.onNode(hasText(rowLabel)).performScrollTo()

        // Then
        screen.assertCenteredAtMaxWidth(row.fetchSemanticsNode().boundsInWindow)
    }

    /** 驗證視窗比內容的最大寬度還寬時，訂單表單的列限制寬度，而且在畫面中間 */
    @Test
    fun rotate_訂單表單橫向比內容寬_限制寬度並置中() {
        // Given
        val screen = app.launch(SeedProfile.FULL_ORDERS)
        screen.openNewOrder()
        val rowLabel = screen.string(R.string.orders_edit_label_order_date)

        // When
        screen.rotate()
        screen.waitForText(rowLabel)
        val row = composeRule.onNode(hasText(rowLabel) and hasClickAction()).performScrollTo()

        // Then
        screen.assertCenteredAtMaxWidth(row.fetchSemanticsNode().boundsInWindow)
    }

    /** 驗證詳情由上而下是訂單編號、來源、獲利摘要、成本拆解、商品與備註 */
    @Test
    fun open_資料完整的訂單詳情_區段順序固定() {
        // Given
        val screen = app.launch(SeedProfile.FULL_ORDERS)

        // When
        screen.openOrder(SeedFixtures.Orders.FULL_LATEST)
        screen.waitForText(screen.string(R.string.orders_detail_label_notes))
        val titles = listOf(
            SeedFixtures.Orders.FULL_LATEST,
            screen.string(R.string.orders_detail_label_order_source).uppercase(screen.locale),
            screen.string(R.string.orders_detail_label_profit),
            screen.string(R.string.orders_detail_label_total_payment),
            screen.string(R.string.orders_detail_label_cost_breakdown),
            screen.string(R.string.orders_detail_label_item_details),
            screen.string(R.string.orders_detail_label_notes),
        )
        val shownOrder = titles.sortedBy { topmostLabel(it).top }

        // Then
        assertEquals(titles, shownOrder)
    }

    /** 驗證有無卡明細的訂單，無卡明細在獲利摘要與成本拆解之間 */
    @Test
    fun open_有無卡明細的訂單詳情_無卡明細在摘要與成本拆解之間() {
        // Given
        val screen = app.launch(SeedProfile.PAYMENT_METHOD_CORRECTION)

        // When
        screen.openOrder(SeedFixtures.Orders.PAYMENT_METHOD_CORRECTION)
        screen.waitForText(screen.string(R.string.orders_detail_label_item_details))
        val titles = listOf(
            screen.string(R.string.orders_detail_label_profit),
            screen.string(R.string.orders_detail_label_total_payment),
            screen.string(R.string.orders_detail_label_cardless_details).uppercase(screen.locale),
            screen.string(R.string.orders_detail_label_cost_breakdown),
            screen.string(R.string.orders_detail_label_item_details),
        )
        val shownOrder = titles.sortedBy { topmostLabel(it).top }

        // Then
        assertEquals(titles, shownOrder)
    }

    /** 驗證字級兩倍時，獲利在毛利率上面，總收款、總成本與費用也由上而下排列 */
    @Test
    fun layout_訂單詳情字級兩倍_獲利摘要改成上下排列() {
        // Given
        val screen = app.launch(SeedProfile.FULL_ORDERS)
        screen.openOrder(SeedFixtures.Orders.FULL_LATEST)

        // When
        screen.setFontScale(2f)
        screen.waitForText(R.string.orders_detail_label_fees)
        val profit = screen.topmostAmount(R.string.orders_detail_label_profit)
        val margin = screen.topmostAmount(R.string.orders_detail_label_gross_margin)
        val payment = screen.topmostAmount(R.string.orders_detail_label_total_payment)
        val cost = screen.topmostAmount(R.string.orders_detail_label_total_cost)
        val fees = screen.topmostAmount(R.string.orders_detail_label_fees)

        // Then
        assertTrue(margin.top >= profit.bottom, "毛利率沒有排在獲利下面：$profit、$margin")
        assertTrue(cost.top >= payment.bottom, "總成本沒有排在總收款下面：$payment、$cost")
        assertTrue(fees.top >= cost.bottom, "費用沒有排在總成本下面：$cost、$fees")
    }

    /**
     * 一段文字最上面那一個的範圍，不受捲動裁切；圓環圖中央也有「總成本」，所以取最上面的
     *
     * @param text 完整的文字
     * @return 文字在畫面裡的範圍 (像素)
     */
    private fun topmostLabel(text: String): Rect = composeRule
        .onAllNodesWithText(text, useUnmergedTree = true)
        .fetchSemanticsNodes()
        .map { Rect(it.positionInRoot, it.size.toSize()) }
        .minBy { it.top }

    /**
     * 摘要裡一組名稱與數值的範圍，不受捲動裁切
     *
     * @receiver 顯示訂單詳情的畫面
     * @param labelId 名稱的字串資源
     * @return 整組在畫面裡的範圍 (像素)
     */
    private fun ScreenDriver.topmostAmount(labelId: Int): Rect = composeRule
        .onAllNodesWithText(string(labelId))
        .fetchSemanticsNodes()
        .map { Rect(it.positionInRoot, it.size.toSize()) }
        .minBy { it.top }

    /** 測試使用的固定內容 */
    private companion object {

        /** `FULL_ORDERS` 最新訂單的第一項商品 */
        const val FIRST_ITEM = "Tamburins 香水 Chamo 50ml"
    }
}
