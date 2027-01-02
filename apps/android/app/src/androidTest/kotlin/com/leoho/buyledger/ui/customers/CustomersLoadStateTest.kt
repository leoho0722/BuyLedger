package com.leoho.buyledger.ui.customers

import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.debugsupport.LedgerQueryTarget
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.shared.presentation.orderlist.OrderListLoadState
import com.leoho.buyledger.testing.LedgerFaults
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.ScriptedQueryFault
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.TestGate
import com.leoho.buyledger.testing.openCustomers
import com.leoho.buyledger.ui.app.coordinator
import org.junit.Rule
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試訂單還沒讀到或讀取失敗時的客戶名單，都不可以顯示成沒有客戶 */
class CustomersLoadStateTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "CustomersLoadStateTest")

    /** 訂單的讀取回覆之前等待的關卡 */
    private val gate = TestGate()

    /** 放行還在等待的讀取，行程才能結束 */
    @AfterTest
    fun tearDown() {
        gate.release()
    }

    // spectra-scenario: honest-state-feedback / Customers screen failure is not shown as an empty result
    /** 驗證每次讀取訂單都失敗時顯示失敗與重試鍵，不顯示沒有客戶的說明 */
    @Test
    fun launch_訂單讀取失敗_顯示失敗與重試鍵而不是空狀態() {
        // Given
        val screen = launch()

        // When
        screen.openCustomers()
        screen.waitForText(R.string.orders_general_message_orders_load_failed)

        // Then
        assertTrue(screen.isShown(screen.string(R.string.common_action_button_retry)), "沒有重試鍵：${screen.texts}")
        assertTrue(screen.staysHidden(screen.string(R.string.customers_list_label_no_customers)))
        assertTrue(screen.isShown(screen.string(R.string.orders_general_message_orders_load_failed)))
    }

    // spectra-scenario: honest-state-feedback / Customers screen shows loading while orders are still loading
    /** 驗證開啟客戶名單時重新讀取訂單，讀完之前顯示載入中，之後顯示失敗 */
    @Test
    fun launch_讀取還沒結束_先顯示載入中再顯示失敗() {
        // Given
        val screen = launch()
        waitForFirstFailure(screen)
        gate.hold()

        // When
        screen.openCustomers()
        screen.waitForDescription(screen.string(R.string.common_action_label_loading))
        val showsEmptyState = screen.isShown(screen.string(R.string.customers_list_label_no_customers))
        gate.release()

        // Then
        screen.waitForText(R.string.orders_general_message_orders_load_failed)
        assertFalse(showsEmptyState, "讀取期間顯示了沒有客戶")
        assertTrue(screen.isShown(screen.string(R.string.common_action_button_retry)))
    }

    // spectra-scenario: honest-state-feedback / Repeated failure does not loop
    /** 驗證重試之後回到載入中，再次失敗時仍顯示失敗，而且不會自己再讀一次 */
    @Test
    fun retry_再次失敗_回到載入中後仍顯示失敗() {
        // Given
        val screen = launch()
        screen.openCustomers()
        screen.waitForText(R.string.orders_general_message_orders_load_failed)
        gate.hold()

        // When
        screen.click(screen.string(R.string.common_action_button_retry))
        screen.waitForDescription(screen.string(R.string.common_action_label_loading))
        gate.release()
        screen.waitForText(R.string.orders_general_message_orders_load_failed)
        // 之後再有讀取時會停在關卡
        gate.hold()

        // Then
        assertTrue(screen.staysHidden(screen.string(R.string.customers_list_label_no_customers)))
        assertTrue(screen.isShown(screen.string(R.string.orders_general_message_orders_load_failed)))
        assertEquals(0, gate.waitingCount, "失敗之後又自己讀了一次")
    }

    /** 驗證只有第一次讀取失敗時，重試之後顯示帳本裡的客戶 */
    @Test
    fun retry_只有第一次失敗_顯示客戶() {
        // Given
        gate.hold()
        val screen = launch(SeedProfile.MERGE_CANDIDATES, failureCount = 1)
        screen.openCustomers()
        screen.waitForDescription(screen.string(R.string.common_action_label_loading))
        gate.release()
        screen.waitForText(R.string.orders_general_message_orders_load_failed)

        // When
        screen.click(screen.string(R.string.common_action_button_retry))

        // Then
        screen.waitForText("林書宇")
        assertFalse(screen.isShown(screen.string(R.string.orders_general_message_orders_load_failed)))
    }

    /**
     * 開啟 App，訂單的讀取依設定失敗
     *
     * @param profile 種子的組合
     * @param failureCount 失敗的次數，之後恢復正常
     * @return 顯示著分頁的畫面，測試結束時關閉
     */
    private fun launch(profile: SeedProfile = SeedProfile.EMPTY, failureCount: Int = Int.MAX_VALUE): ScreenDriver {
        val fault = ScriptedQueryFault(LedgerQueryTarget.ORDERS, times = failureCount, gate = gate)
        val screen = app.launch(profile, faults = LedgerFaults(query = fault))
        screen.waitForText(R.string.dashboard_overview_title_overview)
        return screen
    }

    /**
     * 等到啟動時的訂單讀取已經失敗過一次
     *
     * @param screen 顯示著分頁的畫面
     */
    private fun waitForFirstFailure(screen: ScreenDriver) {
        val coordinator = screen.coordinator
        screen.waitUntil {
            coordinator.rootStores
                ?.orderList
                ?.state
                ?.value
                ?.loadState == OrderListLoadState.FAILED
        }
    }
}
