package com.leoho.buyledger.ui.orders

import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onLast
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextInput
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.testing.SeededAppRule
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試訂單表單的商品明細 */
class OrderEditItemsTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "OrderEditItemsTest")

    // spectra-scenario: gesture-and-target-affordance / Line item deletion is reachable without a swipe
    /** 驗證點一項商品的刪除按鈕後只少那一項，其他商品的名稱、數量與單價不變 */
    @Test
    fun deleteItem_點第二項的刪除按鈕_只少那一項() {
        // Given
        val screen = app.launch(SeedProfile.FULL_ORDERS)
        screen.openOrderForm(ORDER_WITH_TWO_ITEMS)
        val nameLabel = screen.string(R.string.orders_list_label_item_name)
        screen.scrollAndClick(screen.string(R.string.orders_edit_label_add_item))
        // 新商品出現後才能取最後一個名稱欄位
        val unnamedItem = screen.string(R.string.orders_general_label_unnamed_item)
        screen.waitForDescription(screen.string(R.string.orders_edit_delete_row, unnamedItem))
        composeRule
            .onAllNodes(hasSetTextAction() and hasContentDescription(nameLabel))
            .onLast()
            .performScrollTo()
            .performTextInput(ADDED_ITEM)
        composeRule.waitForIdle()

        // When
        val deleteLabel = screen.string(R.string.orders_edit_delete_row, DELETED_ITEM)
        composeRule
            .onNode(hasContentDescription(deleteLabel))
            .performScrollTo()
            .assertIsDisplayed()
            .performClick()
        composeRule.waitForIdle()

        // Then
        assertEquals(listOf(KEPT_ITEM, ADDED_ITEM), fieldTexts(nameLabel))
        assertEquals(listOf("220000", "0"), fieldTexts(screen.string(R.string.orders_edit_label_unit_price)))
        assertEquals(listOf("1", "1"), quantities(screen.string(R.string.orders_edit_label_quantity)))
    }

    /**
     * 全部同名欄位目前的內容
     *
     * @param label 欄位朗讀的名稱
     * @return 依畫面由上而下的內容
     */
    private fun fieldTexts(label: String): List<String> = composeRule
        .onAllNodes(hasSetTextAction() and hasContentDescription(label))
        .fetchSemanticsNodes()
        .map { it.config[SemanticsProperties.EditableText].text }

    /**
     * 每個商品朗讀的數量
     *
     * @param label 數量朗讀的名稱
     * @return 依畫面由上而下的數量
     */
    private fun quantities(label: String): List<String> = composeRule
        .onAllNodes(hasContentDescription(label) and hasQuantity)
        .fetchSemanticsNodes()
        .map { it.config[SemanticsProperties.StateDescription] }

    /** 測試共用的內容 */
    private companion object {

        /** 朗讀目前數量的元素 */
        val hasQuantity = SemanticsMatcher.keyIsDefined(SemanticsProperties.StateDescription)

        /** `FULL_ORDERS` 有兩項商品的訂單 */
        const val ORDER_WITH_TWO_ITEMS = "BL-2604-016"

        /** [ORDER_WITH_TWO_ITEMS] 保留的商品，數量 1、單價 220,000 */
        const val KEPT_ITEM = "Aesop Rōzu Eau de Parfum 50ml"

        /** [ORDER_WITH_TWO_ITEMS] 刪除的商品，數量 2 */
        const val DELETED_ITEM = "Hera Black Cushion #21"

        /** 測試新增的商品，數量 1、單價 0 */
        const val ADDED_ITEM = "帆布袋"
    }
}
