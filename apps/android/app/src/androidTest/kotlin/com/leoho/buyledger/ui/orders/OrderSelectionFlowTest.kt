package com.leoho.buyledger.ui.orders

import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertIsOff
import androidx.compose.ui.test.assertIsOn
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isPopup
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.debugsupport.LedgerWriteTarget
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.testing.LedgerFaults
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.ScriptedWriteFault
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.openOrders
import com.leoho.buyledger.ui.components.BLTestTags
import com.leoho.buyledger.ui.components.titleId
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試訂單清單的多選與批次改狀態 */
class OrderSelectionFlowTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "OrderSelectionFlowTest")

    /** 驗證進入多選後有全選與完成，還沒選取時不能更改狀態 */
    @Test
    fun enter_進入多選_顯示全選批次狀態與完成() {
        // Given
        val screen = app.launch(SeedProfile.MERGE_CANDIDATES)
        screen.openOrders()
        screen.waitForOrderCount(3)

        // When
        screen.enterOrderSelection()

        // Then
        assertTrue(screen.isShown(screen.string(R.string.orders_list_label_select_all)))
        assertTrue(screen.isShown(screen.string(R.string.common_action_button_done)))
        changeStatusButton(screen).assertIsNotEnabled()
        assertFalse(screen.isDescribed(screen.string(R.string.orders_edit_label_add_order)), "多選時還可以新增訂單")
    }

    /** 驗證選取一筆後那一列是勾選狀態，標題顯示筆數，也可以更改狀態 */
    @Test
    fun select_選取一筆_批次操作與已選筆數都看得到() {
        // Given
        val screen = launchSelecting(SeedProfile.FULL_ORDERS, orderCount = 8)

        // When
        screen.tapOrder(SeedFixtures.Orders.FULL_LATEST)

        // Then
        screen.waitForText(screen.selectedCountText(1))
        orderRow(SeedFixtures.Orders.FULL_LATEST).assertIsOn()
        changeStatusButton(screen).assertIsEnabled()
    }

    // spectra-scenario: order-batch-status-update / Enter multi-select and toggle selection
    /** 驗證選取兩筆後兩列都是勾選狀態，筆數只在標題顯示一次，而且沒有開啟詳情 */
    @Test
    fun select_選取兩筆_已選筆數只顯示一次() {
        // Given
        val screen = launchSelecting(SeedProfile.FULL_ORDERS, orderCount = 8)
        val orderIds = listOf(SeedFixtures.Orders.FULL_LATEST, SECOND_ORDER)

        // When
        orderIds.forEach(screen::tapOrder)

        // Then
        val countText = screen.selectedCountText(2)
        screen.waitForText(countText)
        orderIds.forEach { orderRow(it).assertIsOn() }
        assertEquals(1, screen.texts.count { it == countText }, "畫面上的文字：${screen.texts}")
        assertFalse(screen.isDescribed(screen.string(R.string.action_back)))
    }

    /** 驗證旋轉之後仍在多選，選取的訂單與筆數都不變 */
    @Test
    fun rotate_已經選取一筆_選取與筆數保留() {
        // Given
        val orderId = SeedFixtures.Orders.MERGE_PRIMARY
        val screen = launchSelecting(SeedProfile.MERGE_CANDIDATES, orderCount = 3)
        screen.tapOrder(orderId)
        screen.waitForText(screen.selectedCountText(1))

        // When
        screen.rotate()

        // Then
        screen.waitForText(screen.selectedCountText(1))
        screen.scrollListToTag(BLTestTags.order(orderId))
        orderRow(orderId).assertIsOn()
    }

    // spectra-scenario: order-batch-status-update / Select all then clear
    /** 驗證全選之後按鈕變成清除，清除之後沒有選取任何訂單，仍在多選 */
    @Test
    fun selectAll_全選後清除_沒有選取任何訂單() {
        // Given
        val orderId = SeedFixtures.Orders.MERGE_PRIMARY
        val screen = launchSelecting(SeedProfile.MERGE_CANDIDATES, orderCount = 3)
        screen.click(screen.string(R.string.orders_list_label_select_all))
        screen.waitForText(screen.selectedCountText(3))
        orderRow(orderId).assertIsOn()

        // When
        screen.click(screen.string(R.string.common_action_button_clear))

        // Then
        screen.waitForText(R.string.orders_edit_label_select_orders)
        orderRow(orderId).assertIsOff()
        changeStatusButton(screen).assertIsNotEnabled()
    }

    // spectra-scenario: order-batch-status-update / Apply target status to multiple orders
    /** 驗證批次更改狀態後離開多選，全部訂單都是新的狀態 */
    @Test
    fun changeStatus_三筆改成已下單_離開多選而且都是新狀態() {
        // Given
        val screen = launchSelecting(SeedProfile.MERGE_CANDIDATES, orderCount = 3)
        screen.click(screen.string(R.string.orders_list_label_select_all))
        screen.waitForText(screen.selectedCountText(3))

        // When
        changeStatus(screen, OrderStatus.PURCHASED)

        // Then
        screen.waitForOrderList { list -> list.rows.all { it.status == OrderStatus.PURCHASED } }
        screen.waitForOrderCount(3)
        assertEquals(emptySet(), screen.orderListState.selectedOrderIds)
    }

    // spectra-scenario: order-batch-status-update / Failed batch changes nothing
    /** 驗證批次更改狀態寫入失敗時說明原因，訂單的狀態都沒有改變 */
    @Test
    fun changeStatus_寫入失敗_說明原因而且狀態不變() {
        // Given
        val faults = LedgerFaults(write = ScriptedWriteFault(LedgerWriteTarget.ORDER_STATUS_UPDATE))
        val screen = launchSelecting(SeedProfile.MERGE_CANDIDATES, orderCount = 3, faults)
        val statuses = screen.orderListState.rows.map { it.status }
        screen.click(screen.string(R.string.orders_list_label_select_all))
        screen.waitForText(screen.selectedCountText(3))

        // When
        changeStatus(screen, OrderStatus.DELIVERED)

        // Then
        screen.waitForText(R.string.orders_general_message_batch_status_update_failed)
        screen.click(screen.string(R.string.orders_merge_label_ok))
        screen.waitUntilGone(screen.string(R.string.orders_general_message_batch_status_update_failed))
        assertEquals(statuses, screen.orderListState.rows.map { it.status })
    }

    // spectra-scenario: android-app / Going back while orders are selected
    /** 驗證選取兩筆後以系統的返回操作離開多選，仍在清單，訂單沒有改變 */
    @Test
    fun goBack_已經選取兩筆_離開多選而且停在清單() {
        // Given
        val screen = launchSelecting(SeedProfile.MERGE_CANDIDATES, orderCount = 3)
        val rows = screen.orderListState.rows
        SeedFixtures.Orders.MERGE_CANDIDATES.forEach(screen::tapOrder)
        screen.waitForText(screen.selectedCountText(2))

        // When
        screen.goBack()

        // Then
        screen.waitForOrderCount(3)
        assertFalse(screen.orderListState.isSelecting)
        assertEquals(emptySet(), screen.orderListState.selectedOrderIds)
        assertEquals(rows, screen.orderListState.rows)
    }

    /**
     * 開啟 App 並進入多選
     *
     * @param profile 種子的組合
     * @param orderCount 清單會列出的筆數
     * @param faults 帳本的讀取與寫入要發生的失敗
     * @return 操作畫面的物件
     */
    private fun launchSelecting(
        profile: SeedProfile,
        orderCount: Int,
        faults: LedgerFaults = LedgerFaults(),
    ): ScreenDriver {
        val screen = app.launch(profile, faults = faults)
        screen.openOrders()
        screen.waitForOrderCount(orderCount)
        screen.enterOrderSelection()
        return screen
    }

    /**
     * 把選取的訂單改成另一個狀態
     *
     * @param screen 已經選取訂單的畫面
     * @param status 新的狀態
     */
    private fun changeStatus(screen: ScreenDriver, status: OrderStatus) {
        screen.clickDescription(screen.string(R.string.orders_general_label_change_status))
        // 清單上的訂單也有狀態的名稱
        composeRule
            .onNode(hasText(screen.string(status.titleId)) and hasClickAction() and hasAnyAncestor(isPopup()))
            .performClick()
    }

    /**
     * 標題列的更改狀態
     *
     * @param screen 讀取字串的畫面
     * @return 唯一的按鈕
     */
    private fun changeStatusButton(screen: ScreenDriver): SemanticsNodeInteraction = composeRule.onNode(
        hasContentDescription(screen.string(R.string.orders_general_label_change_status)) and hasClickAction(),
    )

    /**
     * 找出一筆訂單的列
     *
     * @param orderId 訂單編號
     * @return 整列
     */
    private fun orderRow(orderId: String): SemanticsNodeInteraction =
        composeRule.onNodeWithTag(BLTestTags.order(orderId))

    /** 測試共用的訂單 */
    private companion object {

        /** `FULL_ORDERS` 第二新的訂單 */
        const val SECOND_ORDER = "BL-2604-017"
    }
}
