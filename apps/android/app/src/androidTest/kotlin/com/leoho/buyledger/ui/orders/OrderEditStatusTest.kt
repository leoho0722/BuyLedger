package com.leoho.buyledger.ui.orders

import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.getUnclippedBoundsInRoot
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isSelectable
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementContent
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementIntent
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementKind
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeedFixtures.Lookups
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.openOrders
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試訂單表單上的收款狀態、對帳狀態與開團 */
class OrderEditStatusTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "OrderEditStatusTest")

    /** 收款狀態的「待收款」 */
    private val ScreenDriver.pendingLabel: String
        get() = string(R.string.orders_filter_status_pending_payment)

    /** 收款狀態的「已收款」 */
    private val ScreenDriver.receivedLabel: String
        get() = string(R.string.orders_general_status_received)

    /** 對帳狀態那一列的名稱 */
    private val ScreenDriver.reconciliationLabel: String
        get() = string(R.string.orders_edit_label_reconciliation_status)

    // spectra-scenario: order-payment-receipt-status / Default receipt status
    /** 驗證新增的訂單預設是待收款，儲存後重新開啟仍是待收款 */
    @Test
    fun save_新增訂單沒有改收款狀態_重開後是待收款() {
        // Given
        val screen = app.launch(SeedProfile.LOOKUPS_ONLY)
        screen.openBlankForm()
        screen.type(screen.customerNameLabel, "王小明")
        screen.selectSource(Lookups.SHOPEE)
        screen.selectCategory(Lookups.CATEGORIES.first())

        // When
        val isPendingByDefault = isSegmentSelected(screen.pendingLabel)
        screen.saveForm()
        screen.openOrderForm(screen.readOrderRows(app.process).single().id)

        // Then
        assertTrue(isPendingByDefault, "新訂單沒有預設待收款")
        assertTrue(isSegmentSelected(screen.pendingLabel), "重開後不是待收款")
    }

    // spectra-scenario: order-payment-receipt-status / Set an order to received
    /** 驗證改成已收款並儲存後，重新開啟仍是已收款 */
    @Test
    fun save_改成已收款_重開後仍是已收款() {
        // Given
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)
        screen.openOrderForm(SeedFixtures.Orders.MINIMAL_TODAY)

        // When
        val wasPending = isSegmentSelected(screen.pendingLabel)
        segment(screen.receivedLabel).performScrollTo().performClick()
        screen.saveForm()
        screen.openOrderForm(SeedFixtures.Orders.MINIMAL_TODAY)

        // Then
        assertTrue(wasPending, "修改之前不是待收款")
        assertTrue(isSegmentSelected(screen.receivedLabel), "重開後不是已收款")
        assertFalse(isSegmentSelected(screen.pendingLabel), "重開後仍選著待收款")
    }

    // spectra-scenario: order-reconciliation-status / Bank-transfer payment method reveals the row
    /** 驗證付款方式選銀行轉帳後，付款方式下方出現對帳狀態 */
    @Test
    fun selectPaymentMethod_選銀行轉帳_付款方式下方出現對帳狀態() {
        // Given
        val screen = app.launch(SeedProfile.LOOKUPS_ONLY)
        screen.openBlankForm()
        screen.selectSource(Lookups.INSTAGRAM)
        val paymentLabel = screen.string(R.string.orders_list_label_payment_method)
        val placeholder = screen.string(R.string.orders_edit_label_reconciliation_status2)

        // When
        val wasShown = hasReconciliationRow(screen)
        screen.selectPaymentMethod(Lookups.BANK_TRANSFER)
        val paymentRow = composeRule.formRow(paymentLabel, Lookups.BANK_TRANSFER).getUnclippedBoundsInRoot()
        val reconciliationRow = composeRule.formRow(screen.reconciliationLabel, placeholder).getUnclippedBoundsInRoot()

        // Then
        assertFalse(wasShown, "選付款方式之前就有對帳狀態")
        assertTrue(paymentRow.bottom <= reconciliationRow.top, "對帳狀態不在付款方式下方")
    }

    // spectra-scenario: order-reconciliation-status / Cardless payment method reveals the row
    // spectra-scenario: order-reconciliation-status / Other payment method hides the row
    /** 驗證無卡付款的訂單有對帳狀態，改成信用卡後那一列消失 */
    @Test
    fun selectPaymentMethod_無卡改成信用卡_對帳狀態消失() {
        // Given
        val screen = launchCardlessOrder()

        // When
        val wasShown = hasReconciliationRow(screen)
        screen.selectPaymentMethod(Lookups.CREDIT_CARD)

        // Then
        assertTrue(wasShown, "無卡付款沒有對帳狀態")
        assertFalse(hasReconciliationRow(screen), "信用卡仍有對帳狀態")
    }

    // spectra-scenario: order-reconciliation-status / Select an existing reconciliation status
    /** 驗證從選擇器選對帳狀態並儲存後，重新開啟仍是同一個 */
    @Test
    fun save_選擇既有的對帳狀態_重開後相同() {
        // Given
        val screen = launchCardlessOrder()
        val status = Lookups.RECONCILIATION_STATUSES[1]

        // When
        screen.selectOption(
            R.string.orders_edit_label_reconciliation_status,
            R.string.orders_edit_label_reconciliation_status2,
            status,
        )
        screen.saveForm()
        screen.openOrderForm(SeedFixtures.Orders.PAYMENT_METHOD_CORRECTION)

        // Then
        composeRule.formRow(screen.reconciliationLabel, status).assertExists("沒有儲存對帳狀態")
    }

    // spectra-scenario: order-reconciliation-status / Add a reconciliation status from the picker
    /** 驗證在選擇器新增對帳狀態後套用到這筆訂單，主檔也多了它 */
    @Test
    fun add_在選擇器新增對帳狀態_套用到訂單並加入主檔() {
        // Given
        val screen = launchCardlessOrder()
        val pickerTitle = screen.openFormPicker(
            R.string.orders_edit_label_reconciliation_status,
            R.string.orders_edit_label_reconciliation_status2,
        )

        // When
        screen.click(screen.string(R.string.orders_edit_label_add_status))
        screen.type(screen.string(R.string.orders_edit_label_reconciliation_status_name), NEW_STATUS)
        screen.click(screen.string(R.string.orders_list_button_add))
        screen.waitUntilSheetClosed(pickerTitle)

        // Then
        composeRule.formRow(screen.reconciliationLabel, NEW_STATUS).assertExists("沒有套用新增的對帳狀態")
        assertTrue(NEW_STATUS in readReconciliationStatuses(screen), "主檔沒有新增的對帳狀態")
    }

    // spectra-scenario: order-reconciliation-status / Empty master data shows an empty state
    /** 驗證沒有任何對帳狀態時，表單的列顯示提示，選擇器顯示空狀態 */
    @Test
    fun openPicker_沒有任何對帳狀態_列顯示提示而且選擇器是空狀態() {
        // Given
        val screen = app.launch(SeedProfile.LOOKUPS_ONLY)
        screen.openOrders()
        val remaining = readReconciliationStatuses(screen, deleting = Lookups.RECONCILIATION_STATUSES)
        screen.openBlankForm()
        screen.selectSource(Lookups.INSTAGRAM)
        screen.selectPaymentMethod(Lookups.BANK_TRANSFER)
        val placeholder = screen.string(R.string.orders_edit_label_reconciliation_status2)

        // When
        val showsPlaceholder = composeRule.hasFormRow(screen.reconciliationLabel, placeholder)
        screen.scrollAndClick(screen.reconciliationLabel)
        screen.waitForText(R.string.orders_edit_label_no_reconciliation_statuses)

        // Then
        assertEquals(emptyList(), remaining)
        assertTrue(showsPlaceholder, "列沒有顯示提示")
        assertTrue(screen.isShown(screen.string(R.string.orders_edit_message_add_first_reconciliation)))
    }

    // spectra-scenario: order-campaign-assignment / Only ongoing campaigns are offered
    // spectra-scenario: order-campaign-assignment / Regular orders keep single selection
    /** 驗證一般訂單的開團選單不列已收單的開團，改選另一團並儲存後只歸屬那一團 */
    @Test
    fun selectCampaign_改選另一個開團_只提供進行中的開團而且只保留一個() {
        // Given
        val screen = app.launch(SeedProfile.CATEGORY_FILTER)
        val orderId = SeedFixtures.Orders.CATEGORY_FILTER_ALL.first()
        screen.openOrderForm(orderId)
        val label = screen.string(R.string.orders_detail_title_campaigns)
        val unassigned = screen.string(R.string.orders_detail_label_unassigned)
        val (current, other) = SeedFixtures.Campaigns.CATEGORY_FILTER_ONGOING_NAMES

        // When
        composeRule.formRow(label, current).performScrollTo().performClick()
        screen.waitForText(other)
        val isUnassignedListed = screen.isShown(unassigned)
        val isClosedListed = screen.isShown(SeedFixtures.Campaigns.CATEGORY_FILTER_CLOSED_NAME)
        screen.click(other)
        screen.saveForm()
        screen.openOrderForm(orderId)

        // Then
        assertTrue(isUnassignedListed, "選單沒有未歸團")
        assertFalse(isClosedListed, "選單列出已收單的開團")
        composeRule.formRow(label, other).assertExists("沒有只保留改選的開團")
    }

    /** 驗證把開團改回未歸團並儲存後，重新開啟是未歸團 */
    @Test
    fun selectCampaign_改回未歸團_重開後是未歸團() {
        // Given
        val screen = app.launch(SeedProfile.CATEGORY_FILTER)
        val orderId = SeedFixtures.Orders.CATEGORY_FILTER_ALL.first()
        screen.openOrderForm(orderId)
        val label = screen.string(R.string.orders_detail_title_campaigns)
        val unassigned = screen.string(R.string.orders_detail_label_unassigned)
        val current = SeedFixtures.Campaigns.CATEGORY_FILTER_ONGOING_NAMES.first()

        // When
        composeRule.formRow(label, current).performScrollTo().performClick()
        screen.click(unassigned)
        screen.saveForm()
        screen.openOrderForm(orderId)

        // Then
        composeRule.formRow(label, unassigned).assertExists("沒有改回未歸團")
    }

    /**
     * 開啟一筆蝦皮來源、無卡付款而且還沒有對帳狀態的訂單
     *
     * @return 顯示著編輯表單的畫面
     */
    private fun launchCardlessOrder(): ScreenDriver = app
        .launch(SeedProfile.PAYMENT_METHOD_CORRECTION)
        .also { it.openOrderForm(SeedFixtures.Orders.PAYMENT_METHOD_CORRECTION) }

    /**
     * 收款狀態分段控制的一段
     *
     * @param title 那一段的文字
     * @return 那一段的按鈕
     */
    private fun segment(title: String): SemanticsNodeInteraction = composeRule.onNode(hasText(title) and isSelectable())

    /**
     * 收款狀態的一段目前是否選取
     *
     * @param title 那一段的文字
     * @return 選取時為 `true`
     */
    private fun isSegmentSelected(title: String): Boolean =
        segment(title).fetchSemanticsNode().config[SemanticsProperties.Selected]

    /**
     * 表單上目前有沒有對帳狀態那一列
     *
     * @param screen 顯示著訂單表單的畫面
     * @return 有這一列時為 `true`
     */
    private fun hasReconciliationRow(screen: ScreenDriver): Boolean = composeRule
        .onAllNodes(hasText(screen.reconciliationLabel) and hasClickAction())
        .fetchSemanticsNodes()
        .isNotEmpty()

    /**
     * 讀取對帳狀態的主檔，可以先刪除一些項目；不經過畫面
     *
     * @param screen 開著正式 App 的畫面
     * @param deleting 讀取之前要刪除的名稱
     * @return 主檔裡的名稱
     */
    private fun readReconciliationStatuses(screen: ScreenDriver, deleting: List<String> = emptyList()): List<String> {
        val environment = app.process.dependencies.environment
        val store = screen.onMain {
            environment.makeLookupManagementStore(LookupManagementKind.RECONCILIATION_STATUS)
        }
        screen.waitUntil { store.state.value.content is LookupManagementContent.Loaded }
        deleting.forEach { name ->
            screen.onMain {
                store.send(LookupManagementIntent.DeleteTapped(name))
                store.send(LookupManagementIntent.DeleteConfirmed)
            }
            screen.waitUntil {
                val content = store.state.value.content
                content is LookupManagementContent.Loaded && name !in content.items
            }
        }
        return screen.onMain {
            store.close()
            (store.state.value.content as LookupManagementContent.Loaded).items
        }
    }

    /** 測試共用的內容 */
    private companion object {

        /** 主檔沒有的對帳狀態 */
        const val NEW_STATUS = "需要追查"
    }
}
