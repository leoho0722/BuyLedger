package com.leoho.buyledger.ui.campaigns

import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.assertIsOff
import androidx.compose.ui.test.assertIsOn
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isSelectable
import androidx.compose.ui.test.isToggleable
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.debugsupport.LedgerWriteTarget
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditIntent
import com.leoho.buyledger.testing.LedgerFaults
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.ScriptedWriteFault
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.openTab
import com.leoho.buyledger.ui.format.formatTwd
import com.leoho.buyledger.ui.navigation.AppScreenKey
import com.leoho.buyledger.ui.navigation.AppTab
import com.leoho.buyledger.ui.orders.changeOrderElsewhere
import com.leoho.buyledger.ui.orders.readOrder
import com.leoho.buyledger.ui.orders.topScreen
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試開團詳情的狀態、結團、刪除與客戶分貨 */
class CampaignDetailFlowTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "CampaignDetailFlowTest")

    /** 驗證取消刪除之後留在詳情，開團還在 */
    @Test
    fun cancelDelete_刪除確認選取消_停留在開團詳情() {
        // Given
        val screen = launchKoreaCampaign()
        val question = askDeletion(screen)

        // When
        screen.click(screen.string(R.string.common_action_cancel))
        screen.waitUntilGone(question)

        // Then
        assertTrue(screen.isShown(screen.string(R.string.orders_general_label_campaign_details)))
        assertTrue(screen.isShown(SeedFixtures.Campaigns.KOREA_NAME))
    }

    // spectra-scenario: gesture-and-target-affordance / Campaign deletion is reachable without a long press
    /** 驗證確認刪除之後回到清單，清單也沒有這個開團 */
    @Test
    fun confirmDelete_確認刪除_返回列表並移除該列() {
        // Given
        val screen = launchKoreaCampaign()
        askDeletion(screen)

        // When
        screen.click(screen.string(R.string.common_action_button_delete))

        // Then
        screen.waitUntilGone(screen.string(R.string.orders_general_label_campaign_details))
        screen.waitForText(SeedFixtures.Campaigns.JAPAN_NAME)
        assertFalse(screen.isShown(SeedFixtures.Campaigns.KOREA_NAME), "清單還有刪除的開團")
    }

    // spectra-scenario: destructive-action-safeguard / Failure notice appears after a confirmed campaign deletion fails
    // spectra-scenario: campaign-write-ordering / Dismissal leaves no residue
    /** 驗證刪除失敗時告知原因並留在詳情，關閉通知之後可以再刪除一次 */
    @Test
    fun confirmDelete_寫入失敗_關閉通知後可以再刪除() {
        // Given
        val screen = launchKoreaCampaign(failingCampaignWrites)
        val failure = screen.string(R.string.campaigns_general_message_campaign_deletion_failed)
        askDeletion(screen)

        // When
        screen.click(screen.string(R.string.common_action_button_delete))
        screen.waitForText(failure)
        screen.click(screen.string(R.string.orders_merge_label_ok))
        screen.waitUntilGone(failure)

        // Then
        askDeletion(screen)
    }

    // spectra-scenario: campaign-management / Settle a closed campaign
    // spectra-scenario: irreversible-action-safeguard / Campaign settlement is confirmed
    /** 驗證確認之後才結團，已收單的狀態不變 */
    @Test
    fun confirmSettle_已收單的開團_顯示結團日期而且狀態不變() {
        // Given
        val screen = launchKoreaCampaign()
        val settled = screen.string(R.string.campaigns_list_label_settled)
        closeCampaign(screen)
        askSettlement(screen)
        assertFalse(screen.isShown(settled), "還沒確認就已經結團")

        // When
        screen.click(screen.string(R.string.campaigns_list_label_settle))

        // Then
        screen.waitForText(settled)
        screen.waitForText(R.string.campaigns_detail_label_settled_date)
        assertTrue(screen.isShown(screen.string(R.string.common_general_label_closed)))
    }

    // spectra-scenario: irreversible-action-safeguard / Declining settlement writes nothing
    /** 驗證取消結團之後沒有結團，仍然可以再選擇結團 */
    @Test
    fun cancelSettle_結團確認選取消_停留詳情且未結團() {
        // Given
        val screen = launchKoreaCampaign()
        val question = askSettlement(screen)

        // When
        screen.click(screen.string(R.string.common_action_cancel))
        screen.waitUntilGone(question)

        // Then
        assertTrue(screen.isShown(screen.string(R.string.orders_general_label_campaign_details)))
        assertFalse(screen.isShown(screen.string(R.string.campaigns_list_label_settled)), "取消之後仍然結團")
        askSettlement(screen)
    }

    // spectra-scenario: campaign-write-ordering / Failed settle leaves the campaign unsettled
    /** 驗證結團寫入失敗時告知原因，開團沒有結團 */
    @Test
    fun confirmSettle_寫入失敗_顯示原因而且未結團() {
        // Given
        val screen = launchKoreaCampaign(failingCampaignWrites)
        askSettlement(screen)

        // When
        screen.click(screen.string(R.string.campaigns_list_label_settle))

        // Then
        screen.waitForText(R.string.campaigns_general_message_campaign_settlement_failed)
        screen.click(screen.string(R.string.orders_merge_label_ok))
        assertFalse(screen.isShown(screen.string(R.string.campaigns_list_label_settled)))
    }

    // spectra-scenario: campaign-write-ordering / Failed status change leaves the status unchanged
    /** 驗證更改狀態失敗時告知原因，畫面仍是原本的狀態 */
    @Test
    fun selectStatus_寫入失敗_顯示原因而且狀態不變() {
        // Given
        val screen = launchKoreaCampaign(failingCampaignWrites)

        // When
        screen.chooseCampaignAction(screen.string(R.string.common_general_label_closed))

        // Then
        screen.waitForText(R.string.campaigns_general_message_campaign_status_update_failed)
        screen.click(screen.string(R.string.orders_merge_label_ok))
        assertTrue(screen.isShown(screen.string(R.string.common_general_label_active)))
        assertFalse(screen.isShown(screen.string(R.string.common_general_label_closed)))
    }

    // spectra-scenario: order-payment-receipt-status / Received order contributes to received amount
    /** 驗證把未收款的訂單標記為已收款後，已收的金額更新而且應收不變 */
    @Test
    fun toggleReceipt_未收款訂單_已收更新而且應收不變() {
        // Given
        val screen = launchKoreaCampaign()
        val total = formatTwd(RECEIVABLE, screen.locale)
        composeRule.waitForValue(screen.string(R.string.campaigns_detail_label_receivable), total)
        waitForReceivedAmount(screen, RECEIVED)

        // When
        screen.scrollAndClick(SeedFixtures.Campaigns.KOREA_UNPAID_CUSTOMER)
        screen.scrollAndClick(screen.string(R.string.orders_filter_status_pending_payment))

        // Then
        waitForReceivedAmount(screen, RECEIVABLE)
        composeRule.waitForValue(screen.string(R.string.campaigns_detail_label_receivable), total)
    }

    /** 驗證再切換一次之後，已收的金額回到原本的數字 */
    @Test
    fun toggleReceipt_切換兩次_已收還原() {
        // Given
        val screen = launchKoreaCampaign()
        val total = formatTwd(RECEIVABLE, screen.locale)
        screen.scrollAndClick(SeedFixtures.Campaigns.KOREA_UNPAID_CUSTOMER)
        screen.scrollAndClick(screen.string(R.string.orders_filter_status_pending_payment))
        waitForReceivedAmount(screen, RECEIVABLE)

        // When
        screen.scrollAndClick(screen.string(R.string.orders_general_status_received))

        // Then
        waitForReceivedAmount(screen, RECEIVED)
        screen.waitForText(R.string.orders_filter_status_pending_payment)
        composeRule.waitForValue(screen.string(R.string.campaigns_detail_label_receivable), total)
    }

    /** 驗證收款狀態寫入失敗時告知原因，金額不變 */
    @Test
    fun toggleReceipt_寫入失敗_顯示原因而且已收不變() {
        // Given
        val fault = ScriptedWriteFault(LedgerWriteTarget.ORDER_RECEIPT_STATUS_UPDATE)
        val screen = launchKoreaCampaign(LedgerFaults(write = fault))
        screen.scrollAndClick(SeedFixtures.Campaigns.KOREA_UNPAID_CUSTOMER)

        // When
        screen.scrollAndClick(screen.string(R.string.orders_filter_status_pending_payment))

        // Then
        screen.waitForText(R.string.orders_general_message_receipt_status_update_failed)
        screen.click(screen.string(R.string.orders_merge_label_ok))
        waitForReceivedAmount(screen, RECEIVED)
    }

    /** 驗證只看未收款時開關是開啟，已經全部收款的客戶不顯示 */
    @Test
    fun toggleUnpaidOnly_開啟_隱藏已收款客戶列() {
        // Given
        val screen = launchKoreaCampaign()
        SeedFixtures.Campaigns.KOREA_PAID_CUSTOMERS.forEach(screen::waitForText)
        unpaidOnlyToggle(screen).assertIsOff()

        // When
        showUnpaidOnly(screen)

        // Then
        assertShowsUnpaidOnly(screen)
        assertTrue(screen.isShown(SeedFixtures.Campaigns.KOREA_UNPAID_CUSTOMER))
    }

    // spectra-scenario: campaign-management / Unpaid-only filter persists across leaving and re-entering detail
    /** 驗證回到清單再進入詳情時，開關仍是開啟，而且只看未收款 */
    @Test
    fun reopen_返回後再進入_保留未收款篩選() {
        // Given
        val screen = launchKoreaCampaign()
        showUnpaidOnly(screen)

        // When
        screen.clickDescription(screen.string(R.string.action_back))
        screen.waitUntilGone(screen.string(R.string.orders_general_label_campaign_details))
        screen.openKoreaCampaign()

        // Then
        assertShowsUnpaidOnly(screen)
    }

    // spectra-scenario: navigation-path-integrity / Campaign detail retains its local filter
    /** 驗證旋轉並往返其他分頁之後，停在同一個詳情而且仍然只看未收款 */
    @Test
    fun selectTab_旋轉後往返分頁_保留詳情與未收款篩選() {
        // Given
        val screen = launchKoreaCampaign()
        showUnpaidOnly(screen)

        // When
        screen.rotate()
        screen.openTab(AppTab.INSIGHTS)
        screen.waitUntilGone(screen.string(R.string.orders_general_label_campaign_details))
        screen.openTab(AppTab.CAMPAIGNS)

        // Then
        screen.waitForText(R.string.orders_general_label_campaign_details)
        screen.waitForText(SeedFixtures.Campaigns.KOREA_UNPAID_CUSTOMER)
        assertShowsUnpaidOnly(screen)
    }

    // spectra-scenario: android-app / Process restoration
    // spectra-scenario: interface-consistency / Returning to the Android app after the system ended its process
    /** 驗證開著開團詳情時行程終止，回來之後仍選取開團分頁並顯示同一個開團 */
    @Test
    fun simulateProcessDeath_顯示開團詳情_還原到同一個開團() {
        // Given
        val screen = launchKoreaCampaign()

        // When
        app.simulateProcessDeath()
        screen.waitForText(R.string.orders_general_label_campaign_details)
        screen.waitForText(SeedFixtures.Campaigns.KOREA_UNPAID_CUSTOMER)

        // Then
        composeRule.onNode(isSelectable() and hasText(screen.string(AppTab.CAMPAIGNS.titleId))).assertIsSelected()
        assertEquals(AppScreenKey.CampaignDetail(SeedFixtures.Campaigns.KOREA_ID), screen.topScreen)
        assertTrue(screen.isShown(SeedFixtures.Campaigns.KOREA_NAME))
    }

    /** 驗證沒有商品的訂單以 App 語言顯示替代的名稱，英文時沒有正體中文，改成正體中文之後沒有英文 */
    @Test
    fun setAppLanguage_訂單沒有商品_替代的名稱跟著App語言() {
        // Given
        val screen = app.launch(SeedProfile.CAMPAIGNS_WITH_ORDERS)
        screen.setAppLanguage("en")
        screen.openKoreaCampaign()
        val itemIds = screen
            .readOrder(app.process, UNPAID_ORDER_ID)
            .form.items
            .map { it.id }
        screen.changeOrderElsewhere(app.process, UNPAID_ORDER_ID, OrderEditIntent.ItemsDeleted(itemIds))
        screen.scrollAndClick(SeedFixtures.Campaigns.KOREA_UNPAID_CUSTOMER)
        screen.waitForText("Unnamed Item")
        val isChineseShownInEnglish = screen.isShown("未命名商品")

        // When
        screen.setAppLanguage("zh-Hant-TW")

        // Then
        screen.waitForText("未命名商品")
        assertFalse(isChineseShownInEnglish, "英文介面有正體中文的名稱")
        assertFalse(screen.isShown("Unnamed Item"), "正體中文介面有英文的名稱")
    }

    /**
     * 開啟 App 與四月韓國團的詳情
     *
     * @param faults 帳本的讀取與寫入要發生的失敗
     * @return 已經顯示客戶分貨的畫面
     */
    private fun launchKoreaCampaign(faults: LedgerFaults = LedgerFaults()): ScreenDriver {
        val launched = app.launch(SeedProfile.CAMPAIGNS_WITH_ORDERS, faults = faults)
        launched.openKoreaCampaign()
        return launched
    }

    /**
     * 選擇刪除，等到確認框出現
     *
     * @param screen 顯示著四月韓國團詳情的畫面
     * @return 確認框的內文
     */
    private fun askDeletion(screen: ScreenDriver): String {
        val name = SeedFixtures.Campaigns.KOREA_NAME
        screen.chooseCampaignAction(screen.string(R.string.orders_general_label_delete_campaign))
        return screen.string(R.string.campaigns_detail_message_delete_cannot_be_undone, name).also(screen::waitForText)
    }

    /**
     * 選擇結團，等到確認框出現
     *
     * @param screen 顯示著四月韓國團詳情的畫面
     * @return 確認框的內文
     */
    private fun askSettlement(screen: ScreenDriver): String {
        val name = SeedFixtures.Campaigns.KOREA_NAME
        screen.chooseCampaignAction(screen.string(R.string.campaigns_detail_label_campaign_settlement))
        return screen.string(R.string.campaigns_detail_message_settle_cannot_be_undone, name).also(screen::waitForText)
    }

    /**
     * 把狀態改成已收單，等到畫面更新
     *
     * @param screen 顯示著進行中的開團詳情的畫面
     */
    private fun closeCampaign(screen: ScreenDriver) {
        screen.chooseCampaignAction(screen.string(R.string.common_general_label_closed))
        screen.waitUntilGone(screen.string(R.string.common_general_label_active))
    }

    /**
     * 等到結算的已收是指定的金額
     *
     * @param screen 顯示著四月韓國團詳情的畫面
     * @param amount 新台幣金額
     */
    private fun waitForReceivedAmount(screen: ScreenDriver, amount: String) {
        val text = formatTwd(amount, screen.locale)
        composeRule.waitForValue(screen.string(R.string.orders_edit_label_paid), text)
    }

    /**
     * 開啟只看未收款，等到已收款的客戶消失
     *
     * @param screen 顯示著四月韓國團詳情的畫面
     */
    private fun showUnpaidOnly(screen: ScreenDriver) {
        screen.scrollAndClick(screen.string(R.string.campaigns_detail_label_unpaid_only))
        SeedFixtures.Campaigns.KOREA_PAID_CUSTOMERS.forEach(screen::waitUntilGone)
    }

    /**
     * 找出只看未收款的開關
     *
     * @param screen 顯示著四月韓國團詳情的畫面
     * @return 唯一的開關
     */
    private fun unpaidOnlyToggle(screen: ScreenDriver): SemanticsNodeInteraction =
        composeRule.onNode(isToggleable() and hasText(screen.string(R.string.campaigns_detail_label_unpaid_only)))

    /**
     * 確認只看未收款的開關是開啟，已收款的客戶沒有顯示
     *
     * @param screen 顯示著四月韓國團詳情的畫面，分貨已經出現
     */
    private fun assertShowsUnpaidOnly(screen: ScreenDriver) {
        unpaidOnlyToggle(screen).assertIsOn()
        SeedFixtures.Campaigns.KOREA_PAID_CUSTOMERS.forEach { customer ->
            assertFalse(screen.isShown(customer), "沒有套用篩選，還看得到$customer")
        }
    }

    /** 測試共用的資料 */
    private companion object {

        /** 四月韓國團的應收，三筆訂單都收款之後的已收也是這個數字 */
        const val RECEIVABLE = "16780"

        /** 四月韓國團一開始的已收 */
        const val RECEIVED = "11800"

        /** 四月韓國團未收款客戶唯一的訂單 */
        const val UNPAID_ORDER_ID = "BL-2604-017"

        /** 讓開團的每次寫入都失敗 */
        val failingCampaignWrites: LedgerFaults
            get() = LedgerFaults(write = ScriptedWriteFault(LedgerWriteTarget.CAMPAIGN))
    }
}
