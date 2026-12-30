package com.leoho.buyledger.ui.orders

import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.debugsupport.LedgerQueryTarget
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.testing.LedgerFaults
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.ScriptedQueryFault
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.TestGate
import com.leoho.buyledger.testing.openOrders
import com.leoho.buyledger.testing.openTab
import com.leoho.buyledger.ui.navigation.AppTab
import org.junit.Rule
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試訂單讀取失敗、重試與讀取途中切換分頁時，清單與其他使用訂單的分頁顯示的內容 */
class OrderListLoadStateTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "OrderListLoadStateTest")

    /** 訂單的讀取回覆之前等待的關卡 */
    private val gate = TestGate()

    /** 放行還在等待的讀取，行程才能結束 */
    @AfterTest
    fun tearDown() {
        gate.release()
    }

    // spectra-scenario: honest-state-feedback / Order list failure is not shown as an empty result
    // spectra-scenario: honest-state-feedback / Repeated failure does not loop
    /** 驗證每次讀取都失敗時不顯示成沒有訂單，按重試後回到載入中，再次失敗仍可以重試，而且不會自己再讀一次 */
    @Test
    fun retry_每次讀取都失敗_回到載入中後仍顯示失敗與重試鍵() {
        // Given
        val screen = launch(SeedProfile.EMPTY)
        val failure = screen.string(R.string.orders_general_message_orders_load_failed)
        screen.openOrders()
        screen.waitForText(failure)
        assertFalse(screen.isShown(screen.string(R.string.orders_list_label_no_matching_orders)))
        gate.hold()

        // When
        screen.click(screen.string(R.string.common_action_button_retry))

        // Then
        screen.waitForText(R.string.orders_list_label_load_orders)
        assertFalse(screen.isShown(failure), "載入中還顯示失敗")
        gate.release()
        screen.waitForText(failure)
        // 之後再有讀取時會停在關卡
        gate.hold()
        assertTrue(screen.staysHidden(screen.string(R.string.orders_list_label_no_matching_orders)))
        assertTrue(screen.isShown(screen.string(R.string.common_action_button_retry)))
        assertEquals(0, gate.waitingCount, "失敗之後又自己讀了一次")
    }

    /** 驗證只有第一次讀取失敗時，重試之後列出帳本裡的訂單 */
    @Test
    fun retry_只有第一次失敗_列出訂單() {
        // Given
        gate.hold()
        val screen = launch(SeedProfile.MINIMAL_ORDERS, failureCount = 1)
        screen.openOrders()
        screen.waitForText(R.string.orders_list_label_load_orders)
        gate.release()
        screen.waitForText(R.string.orders_general_message_orders_load_failed)

        // When
        screen.click(screen.string(R.string.common_action_button_retry))

        // Then
        screen.waitForOrderCount(3)
        assertFalse(screen.isShown(screen.string(R.string.orders_general_message_orders_load_failed)))
    }

    // spectra-scenario: honest-state-feedback / Switching tabs after a load failure does not start a reload loop
    /** 驗證每次讀取都失敗時，切換到訂單、總覽與分析都停在失敗與重試鍵，不會一直重新載入 */
    @Test
    fun selectTab_每次讀取都失敗_三頁都停在失敗與重試鍵() {
        // Given
        gate.hold()
        val screen = launch(SeedProfile.EMPTY)
        screen.waitForText(R.string.dashboard_overview_title_overview)
        screen.waitForDescription(screen.string(R.string.common_action_label_loading))
        gate.release()
        screen.waitForText(R.string.orders_general_message_orders_load_failed)

        // When／Then
        assertStaysFailed(screen, AppTab.ORDERS)
        screen.openTab(AppTab.MORE)
        listOf(AppTab.ORDERS, AppTab.DASHBOARD, AppTab.INSIGHTS).forEach { assertStaysFailed(screen, it) }
    }

    // spectra-scenario: honest-state-feedback / Leaving a screen during a shared load keeps the load result
    /** 驗證分析開始的讀取還沒結束就回到訂單時，清單由載入中變成失敗，不會停在載入中 */
    @Test
    fun selectTab_讀取途中離開分析_清單由載入中變成失敗() {
        // Given
        val screen = launch(SeedProfile.EMPTY)
        val failure = screen.string(R.string.orders_general_message_orders_load_failed)
        screen.openOrders()
        screen.waitForText(failure)
        gate.hold()
        screen.openTab(AppTab.INSIGHTS)
        screen.waitForDescription(screen.string(R.string.common_action_label_loading))
        screen.waitUntil { gate.waitingCount == 1 }

        // When
        screen.openOrders()
        screen.waitForText(R.string.orders_list_label_load_orders)
        val isFailureShownWhileLoading = screen.isShown(failure)
        gate.release()

        // Then
        screen.waitForText(failure)
        assertFalse(isFailureShownWhileLoading, "載入中還顯示失敗")
        assertTrue(screen.staysHidden(screen.string(R.string.orders_list_label_load_orders)), "失敗之後又回到載入中")
        assertTrue(screen.isShown(failure))
        assertTrue(screen.isShown(screen.string(R.string.common_action_button_retry)))
    }

    /**
     * 切換到一個分頁，確認重新讀取失敗之後停在失敗畫面，沒有自己再讀一次
     *
     * @param screen 開著正式 App 的畫面，訂單每次讀取都失敗，而且已經失敗過一次
     * @param tab 使用訂單的分頁，不是目前的分頁
     */
    private fun assertStaysFailed(screen: ScreenDriver, tab: AppTab) {
        val name = screen.string(tab.titleId)
        val loading = screen.string(R.string.common_action_label_loading)
        val failure = screen.string(R.string.orders_general_message_orders_load_failed)
        gate.hold()
        screen.openTab(tab)
        screen.waitForDescription(loading)
        gate.release()
        screen.waitForText(failure)
        // 之後再有讀取時會停在關卡，畫面也會停在載入中
        gate.hold()
        assertTrue(screen.staysHidden(screen.string(R.string.orders_list_label_load_orders)), "$name：回到載入中")
        assertFalse(screen.isDescribed(loading), "$name：回到載入中")
        assertTrue(screen.isShown(failure), "$name：沒有停在失敗")
        assertTrue(screen.isShown(screen.string(R.string.common_action_button_retry)), "$name：沒有重試鍵")
        assertEquals(0, gate.waitingCount, "$name：失敗之後又自己讀了一次")
    }

    /**
     * 開啟 App，訂單的讀取依設定失敗
     *
     * @param profile 種子的組合
     * @param failureCount 失敗的次數，之後恢復正常
     * @return 操作畫面的物件
     */
    private fun launch(profile: SeedProfile, failureCount: Int = Int.MAX_VALUE): ScreenDriver {
        val fault = ScriptedQueryFault(LedgerQueryTarget.ORDERS, times = failureCount, gate = gate)
        return app.launch(profile, faults = LedgerFaults(query = fault))
    }
}
