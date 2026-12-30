package com.leoho.buyledger.ui.lookups

import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performCustomAccessibilityActionWithLabel
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.debugsupport.LedgerQueryFault
import com.leoho.buyledger.shared.debugsupport.LedgerQueryTarget
import com.leoho.buyledger.shared.debugsupport.LedgerWriteFault
import com.leoho.buyledger.shared.debugsupport.LedgerWriteTarget
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.shared.domain.LookupKind
import com.leoho.buyledger.testing.LedgerFaults
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.ScriptedQueryFault
import com.leoho.buyledger.testing.ScriptedWriteFault
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.TestGate
import com.leoho.buyledger.testing.combineFaults
import com.leoho.buyledger.testing.openLookups
import com.leoho.buyledger.testing.openTab
import com.leoho.buyledger.ui.navigation.AppTab
import org.junit.Rule
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試商品類別的刪除、新增與讀取失敗時，畫面說明原因而且清單不變；帳本有 4 個類別 */
class LookupWriteFailureTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "LookupWriteFailureTest")

    /** 刪除回覆之前等待的關卡 */
    private val removalGate = TestGate()

    /** 刪除失敗的說明 */
    private val ScreenDriver.deleteFailedMessage: String
        get() = string(R.string.orders_lookup_message_item_deletion_failed)

    /** 新增失敗的說明 */
    private val ScreenDriver.addFailedMessage: String
        get() = string(R.string.orders_lookup_message_item_addition_failed)

    /** 清單上方讀取失敗的說明 */
    private val ScreenDriver.loadFailedMessage: String
        get() = string(R.string.orders_lookup_message_options_load_failed)

    /** 新增類別表單的標題 */
    private val ScreenDriver.newFormTitle: String
        get() = string(R.string.orders_edit_label_add_item_category)

    /** 類別名稱欄位朗讀的名稱 */
    private val ScreenDriver.nameLabel: String
        get() = string(R.string.orders_edit_label_category_name)

    /** 放行還在等待的刪除，行程才能結束 */
    @AfterTest
    fun tearDown() {
        removalGate.release()
    }

    // spectra-scenario: lookup-management / A failed operation leaves the list unchanged and states which operation failed
    // spectra-scenario: lookup-management / Dismissing a failure notice clears it
    // spectra-scenario: destructive-action-safeguard / Failed deletion leaves the item visible
    // spectra-scenario: destructive-action-safeguard / Failure notice appears after a confirmed context menu deletion fails
    /** 驗證從選單與朗讀的動作刪除失敗時都顯示通知，關閉後項目與筆數不變，清單上方沒有說明 */
    @OptIn(ExperimentalTestApi::class)
    @Test
    fun confirmDelete_寫入失敗_顯示通知而且項目與筆數不變() {
        // Given
        val screen = launch(ScriptedWriteFault(LedgerWriteTarget.CATEGORY_REMOVAL))
        val deleteLabel = screen.string(R.string.common_action_button_delete)
        val entries = listOf<() -> Unit>(
            { screen.requestDeletion("生活雜貨") },
            { composeRule.onNodeWithText("生活雜貨").performCustomAccessibilityActionWithLabel(deleteLabel) },
        )

        entries.forEach { requestDeletion ->
            // When
            requestDeletion()
            screen.waitForText(screen.string(R.string.orders_lookup_message_delete_cannot_be_undone, "生活雜貨"))
            screen.click(deleteLabel)
            screen.waitForText(screen.deleteFailedMessage)
            val hasFailureTitle = screen.isShown(screen.string(R.string.orders_list_label_operation_failed))
            screen.click(screen.string(R.string.orders_merge_label_ok))

            // Then
            screen.waitUntilGone(screen.deleteFailedMessage)
            assertTrue(hasFailureTitle, "通知沒有標題")
            assertTrue(screen.isShown("生活雜貨"))
            assertTrue(screen.isShown(screen.itemCountTitle(4)))
            assertFalse(screen.isShown(screen.loadFailedMessage))
        }
    }

    // spectra-scenario: destructive-action-safeguard / Deletion stays available after a failure notice
    /** 驗證關閉刪除失敗的通知後，刪除另一個項目時仍會先確認 */
    @Test
    fun confirmDelete_失敗通知關閉後_可以再開啟刪除確認() {
        // Given
        val screen = launch(ScriptedWriteFault(LedgerWriteTarget.CATEGORY_REMOVAL))
        screen.deleteRow("生活雜貨")
        screen.waitForText(screen.deleteFailedMessage)
        screen.click(screen.string(R.string.orders_merge_label_ok))
        screen.waitUntilGone(screen.deleteFailedMessage)

        // When
        screen.requestDeletion("服飾")

        // Then
        assertTrue(screen.isShown(screen.string(R.string.orders_detail_label_delete_item)))
    }

    // spectra-scenario: lookup-management / A notice that arrives while a form is open appears after the form closes
    /** 驗證新增表單開著時收到的刪除失敗，等表單關閉後才顯示，而且只顯示一次 */
    @Test
    fun confirmDelete_新增表單開著時失敗_表單關閉後顯示一次通知() {
        // Given
        removalGate.hold()
        val screen = launch(
            combineFaults(
                ScriptedWriteFault(LedgerWriteTarget.CATEGORY_REMOVAL, gate = removalGate),
                ScriptedWriteFault(LedgerWriteTarget.CATEGORY_ADDITION),
            ),
        )
        screen.deleteRow("生活雜貨")
        screen.waitUntil { removalGate.waitingCount == 1 }
        screen.openAddForm(R.string.orders_edit_label_add_category)
        screen.type(screen.nameLabel, "失敗類別")
        removalGate.release()
        assertTrue(screen.staysHidden(screen.deleteFailedMessage), "表單開著時就顯示了通知")
        screen.click(screen.string(R.string.orders_list_button_add))
        screen.waitForText(screen.addFailedMessage)

        // When
        screen.discardForm(screen.newFormTitle)

        // Then
        screen.waitForText(screen.deleteFailedMessage)
        composeRule.onAllNodesWithText(screen.string(R.string.orders_merge_label_ok)).assertCountEquals(1)
        screen.click(screen.string(R.string.orders_merge_label_ok))
        screen.waitUntilGone(screen.deleteFailedMessage)
        assertTrue(screen.staysHidden(screen.string(R.string.orders_list_label_operation_failed)), "又顯示了一次通知")
        screen.requestDeletion("服飾")
        assertTrue(screen.isShown("生活雜貨"))
    }

    /** 驗證刪除還在寫入時離開，之後失敗會在目前的畫面顯示一次通知 */
    @Test
    fun goBack_刪除寫入途中離開_失敗時顯示一次通知() {
        // Given
        removalGate.hold()
        val screen = launch(ScriptedWriteFault(LedgerWriteTarget.CATEGORY_REMOVAL, gate = removalGate))
        val noticeTitle = screen.string(R.string.common_general_label_action_not_finished)
        screen.deleteRow("生活雜貨")
        screen.waitUntil { removalGate.waitingCount == 1 }
        screen.clickDescription(screen.string(R.string.action_back))
        screen.waitUntilGone(screen.itemCountTitle(4))

        // When
        removalGate.release()

        // Then
        screen.waitForText(noticeTitle)
        screen.click(screen.string(R.string.orders_merge_label_ok))
        screen.waitUntilGone(noticeTitle)
        assertTrue(screen.staysHidden(noticeTitle), "看過之後又顯示一次")
    }

    // spectra-scenario: lookup-management / A failed operation leaves the list unchanged and states which operation failed
    // spectra-scenario: shared-presentation-store / A failed write on an open form
    /** 驗證新增失敗時表單保留輸入並說明原因，不另外顯示通知 */
    @Test
    fun save_新增寫入失敗_表單保留輸入並顯示原因() {
        // Given
        val screen = launch(ScriptedWriteFault(LedgerWriteTarget.CATEGORY_ADDITION))

        // When
        addFailingCategory(screen)

        // Then
        assertEquals("失敗類別", screen.fieldText(screen.nameLabel))
        assertTrue(screen.isShown(screen.newFormTitle))
        assertTrue(screen.staysHidden(screen.string(R.string.orders_list_label_operation_failed)))
    }

    // spectra-scenario: lookup-management / A failed operation leaves the list unchanged and states which operation failed
    /** 驗證新增失敗後捨棄表單，清單沒有新的名稱，上方也沒有讀取失敗的說明 */
    @Test
    fun discard_新增寫入失敗後捨棄_清單沒有新名稱也沒有載入錯誤() {
        // Given
        val screen = launch(ScriptedWriteFault(LedgerWriteTarget.CATEGORY_ADDITION))
        addFailingCategory(screen)

        // When
        screen.discardForm(screen.newFormTitle)

        // Then
        assertTrue(screen.staysHidden(screen.string(R.string.orders_list_label_operation_failed)))
        assertFalse(screen.isShown("失敗類別"))
        assertFalse(screen.isShown(screen.loadFailedMessage))
        assertTrue(screen.isShown(screen.itemCountTitle(4)))
    }

    // spectra-scenario: lookup-management / Items have not been read yet
    /** 驗證主檔讀取失敗時顯示說明，不顯示筆數也不當成沒有項目 */
    @Test
    fun launch_主檔第一次讀取失敗_顯示載入錯誤() {
        // Given
        val screen = launchWithQueryFault(ScriptedQueryFault(LedgerQueryTarget.LOOKUPS))

        // When
        screen.openLookups(LookupKind.CATEGORY)

        // Then
        screen.waitForText(screen.loadFailedMessage)
        assertFalse(screen.isShown(screen.itemCountTitle(0)))
        assertFalse(screen.isShown(screen.string(R.string.orders_edit_label_no_categories)))
    }

    // spectra-scenario: lookup-management / The initial load failure stays above the list
    /** 驗證讀取失敗後切到其他分頁再回來時重新讀取，讀到之後說明消失並列出項目 */
    @Test
    fun switchTab_第一次讀取失敗後再回來_重新讀取並列出項目() {
        // Given
        val fault = SwitchableLookupFault()
        val screen = launchWithQueryFault(fault)
        screen.openLookups(LookupKind.CATEGORY)
        screen.waitForText(screen.loadFailedMessage)

        // When
        screen.openTab(AppTab.DASHBOARD)
        screen.waitUntilGone(screen.loadFailedMessage)
        fault.isFailing = false
        screen.openTab(AppTab.MORE)

        // Then
        screen.waitForText(screen.itemCountTitle(4))
        assertFalse(screen.isShown(screen.loadFailedMessage))
    }

    /**
     * 開啟 App 的商品類別管理，寫入依設定失敗
     *
     * @param fault 寫入要發生的失敗
     * @return 已經列出類別的畫面，測試結束時關閉
     */
    private fun launch(fault: LedgerWriteFault): ScreenDriver {
        val screen = app.launch(SeedProfile.LOOKUPS_ONLY, faults = LedgerFaults(write = fault))
        screen.openLookups(LookupKind.CATEGORY)
        screen.waitForText(screen.itemCountTitle(4))
        return screen
    }

    /**
     * 開啟 App，讀取依設定失敗
     *
     * @param fault 讀取要發生的失敗
     * @return 停在總覽的畫面，測試結束時關閉
     */
    private fun launchWithQueryFault(fault: LedgerQueryFault): ScreenDriver =
        app.launch(SeedProfile.LOOKUPS_ONLY, faults = LedgerFaults(query = fault))

    /**
     * 新增一個會寫入失敗的類別，等到表單說明原因
     *
     * @param screen 顯示著類別清單的畫面
     */
    private fun addFailingCategory(screen: ScreenDriver) {
        screen.openAddForm(R.string.orders_edit_label_add_category)
        screen.type(screen.nameLabel, "失敗類別")
        screen.click(screen.string(R.string.orders_list_button_add))
        screen.waitForText(screen.addFailedMessage)
    }

    /** 主檔的讀取可以在途中由失敗改成正常 */
    private class SwitchableLookupFault : LedgerQueryFault {

        /** 主檔的讀取是否失敗 */
        @Volatile
        var isFailing = true

        /**
         * 決定這次讀取要不要失敗
         *
         * @param target 要執行的讀取
         * @return 讀取主檔而且 [isFailing] 時為 `true`
         */
        override suspend fun shouldFail(target: LedgerQueryTarget): Boolean =
            target == LedgerQueryTarget.LOOKUPS && isFailing
    }
}
