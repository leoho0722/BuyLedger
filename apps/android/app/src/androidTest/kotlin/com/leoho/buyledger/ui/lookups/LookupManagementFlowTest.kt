package com.leoho.buyledger.ui.lookups

import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithText
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.debugsupport.LedgerWriteTarget
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.shared.domain.LookupKind
import com.leoho.buyledger.testing.LedgerFaults
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.ScriptedWriteFault
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.openLookups
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue
import kotlin.time.Duration.Companion.seconds

/** 測試商品類別與對帳狀態的新增、改名與刪除，以及表單有輸入時的關閉 */
class LookupManagementFlowTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "LookupManagementFlowTest")

    /** 類別名稱欄位朗讀的名稱 */
    private val ScreenDriver.nameLabel: String
        get() = string(R.string.orders_edit_label_category_name)

    /** 新增類別表單的標題 */
    private val ScreenDriver.newFormTitle: String
        get() = string(R.string.orders_edit_label_add_item_category)

    /** 重新命名類別表單的標題 */
    private val ScreenDriver.renameFormTitle: String
        get() = string(R.string.orders_lookup_label_rename_product_category)

    // spectra-scenario: lookup-management / Add a lookup item
    // spectra-scenario: lookup-management / Count is displayed
    // spectra-scenario: standard-navigation-affordance / Adding a lookup item uses a form sheet
    /** 驗證新增商品類別後表單關閉，清單列出去掉前後空白的名稱，筆數加一 */
    @Test
    fun save_新增商品類別_清單出現新名稱() {
        // Given
        val screen = launch()
        screen.waitForText(screen.itemCountTitle(4))
        screen.openAddForm(R.string.orders_edit_label_add_category)
        screen.type(screen.nameLabel, "  手作小物 ")

        // When
        screen.click(screen.string(R.string.orders_list_button_add))

        // Then
        screen.waitUntilGone(screen.newFormTitle)
        screen.waitForText("手作小物")
        assertTrue(screen.isShown(screen.itemCountTitle(5)), "筆數沒有增加：${screen.texts}")
    }

    // spectra-scenario: lookup-management / Rename a lookup item
    /** 驗證重新命名商品類別後，清單只有新的名稱 */
    @Test
    fun rename_商品類別改名_清單只顯示新名稱() {
        // Given
        val screen = launch(SeedProfile.MINIMAL_ORDERS)
        screen.waitForText("服飾")
        screen.editRow("服飾", R.string.orders_lookup_label_rename)
        screen.replaceText(screen.nameLabel, "衣著")

        // When
        screen.click(screen.string(R.string.orders_edit_button_save))

        // Then
        screen.waitUntilGone(screen.renameFormTitle)
        screen.waitForText("衣著")
        screen.waitUntilGone("服飾")
    }

    /** 驗證重新命名對帳狀態使用自己的標題與欄位名稱，清單顯示新的名稱 */
    @Test
    fun rename_對帳狀態改名_清單只顯示新名稱() {
        // Given
        val screen = launch(kind = LookupKind.RECONCILIATION_STATUS)
        screen.waitForText(screen.itemCountTitle(3))
        screen.editRow("對帳失敗", R.string.orders_lookup_label_rename)
        val formTitle = screen.string(R.string.orders_lookup_label_rename_status)
        assertTrue(screen.isShown(formTitle), "表單的標題不是對帳狀態：${screen.texts}")
        screen.replaceText(screen.string(R.string.orders_edit_label_reconciliation_status_name), "需要追查")

        // When
        screen.click(screen.string(R.string.orders_edit_button_save))

        // Then
        screen.waitUntilGone(formTitle)
        screen.waitForText("需要追查")
        screen.waitUntilGone("對帳失敗")
    }

    // spectra-scenario: lookup-management / Delete a lookup item
    // spectra-scenario: destructive-action-safeguard / Deleting a lookup item requires confirmation
    // spectra-scenario: destructive-action-safeguard / Successful deletion removes the item
    /** 驗證刪除商品類別之前先說明對既有訂單的影響，確認後清單移除它而且筆數減一 */
    @Test
    fun confirmDelete_商品類別_清單移除而且筆數減少() {
        // Given
        val screen = launch()
        screen.waitForText(screen.itemCountTitle(4))
        screen.requestDeletion("生活雜貨")
        assertTrue(screen.isShown("生活雜貨"), "確認之前就移除了")

        // When
        screen.click(screen.string(R.string.common_action_button_delete))

        // Then
        screen.waitUntilGone("生活雜貨")
        screen.waitForText(screen.itemCountTitle(3))
    }

    // spectra-scenario: destructive-action-safeguard / Cancelling the confirmation changes nothing
    /** 驗證取消刪除後項目還在，而且沒有寫入帳本；有寫入時會失敗並顯示通知 */
    @Test
    fun cancelDelete_刪除確認選取消_保留項目而且沒有寫入() {
        // Given
        val screen = launch(faults = LedgerFaults(write = ScriptedWriteFault(LedgerWriteTarget.CATEGORY_REMOVAL)))
        screen.waitForText(screen.itemCountTitle(4))
        screen.requestDeletion("生活雜貨")

        // When
        screen.click(screen.string(R.string.common_action_cancel))

        // Then
        screen.waitUntilGone(screen.string(R.string.orders_detail_label_delete_item))
        runBlocking { withTimeout(10.seconds) { app.process.storeRuntime.waitForCommits() } }
        composeRule.waitForIdle()
        assertFalse(screen.isShown(screen.string(R.string.orders_list_label_operation_failed)), "取消後仍寫入了")
        assertTrue(screen.isShown("生活雜貨"))
        assertTrue(screen.isShown(screen.itemCountTitle(4)))
    }

    // spectra-scenario: navigation-path-integrity / Lookup management presents one sheet
    /** 驗證旋轉後改名的輸入與焦點還在、只有一層表單，而且可以接著輸入 */
    @Test
    fun rotate_改名表單輸入後_草稿保留而且只有一層表單() {
        // Given
        val screen = launch(SeedProfile.MINIMAL_ORDERS)
        screen.waitForText("服飾")
        screen.editRow("服飾", R.string.orders_lookup_label_rename)
        screen.replaceText(screen.nameLabel, "衣著")

        // When
        screen.rotate()
        screen.waitForText(screen.renameFormTitle)
        val restoredName = screen.fieldText(screen.nameLabel)
        // 輸入時會自動取得焦點，所以在輸入之前讀取
        val isFocusRestored = screen.isFocused(screen.nameLabel)
        screen.type(screen.nameLabel, "A")

        // Then
        assertEquals("衣著", restoredName)
        assertTrue(isFocusRestored, "旋轉之後沒有焦點")
        assertEquals("衣著A", screen.fieldText(screen.nameLabel))
        composeRule.onAllNodesWithText(screen.renameFormTitle).assertCountEquals(1)
    }

    // spectra-scenario: standard-navigation-affordance / Adding a lookup item uses a form sheet
    /** 驗證新增表單有輸入時下滑不做事，取消與返回都先確認，選擇繼續編輯後保留輸入 */
    @Test
    fun cancel_新增表單有輸入_下滑不做事而取消與返回先確認() {
        // Given
        val screen = launch()
        screen.waitForText(screen.itemCountTitle(4))
        screen.openAddForm(R.string.orders_edit_label_add_category)
        screen.type(screen.nameLabel, "手作小物")
        screen.finishTyping(screen.nameLabel)
        val message = screen.string(R.string.orders_lookup_message_item_has_unsaved)
        val dismissals = listOf<() -> Unit>(
            { screen.cancelForm() },
            { screen.goBack() },
        )
        screen.swipeDownSheet()
        assertFalse(screen.isShown(message), "下滑之後出現確認")

        dismissals.forEach { dismiss ->
            // When
            dismiss()
            screen.waitForText(message)
            screen.click(screen.string(R.string.orders_list_label_keep_editing))

            // Then
            screen.waitUntilGone(message)
            assertEquals("手作小物", screen.fieldText(screen.nameLabel))
            composeRule.onAllNodesWithText(screen.newFormTitle).assertCountEquals(1)
        }
    }

    /** 驗證改了對帳狀態的名稱之後，下滑不關閉也不詢問，返回鍵會先詢問，選擇繼續編輯後輸入還在 */
    @Test
    fun goBack_有修改_詢問後可以繼續編輯() {
        // Given
        val screen = launch(kind = LookupKind.RECONCILIATION_STATUS)
        val formTitle = screen.string(R.string.orders_lookup_label_rename_status)
        val statusLabel = screen.string(R.string.orders_edit_label_reconciliation_status_name)
        val question = screen.string(R.string.orders_lookup_message_item_has_unsaved)
        screen.waitForText(screen.itemCountTitle(3))
        screen.editRow("對帳失敗", R.string.orders_lookup_label_rename)
        screen.replaceText(statusLabel, "需要追查")
        screen.finishTyping(statusLabel)
        screen.swipeDownSheet()
        assertFalse(screen.isShown(question), "下滑之後出現詢問")
        composeRule.onNodeWithText(formTitle).assertIsDisplayed()

        // When
        screen.goBack()
        screen.waitForText(question)
        screen.click(screen.string(R.string.orders_list_label_keep_editing))
        screen.waitUntilGone(question)

        // Then
        composeRule.onNodeWithText(formTitle).assertIsDisplayed()
        assertEquals("需要追查", screen.fieldText(statusLabel))
    }

    /** 驗證確定捨棄後關閉新增表單，清單沒有新的名稱 */
    @Test
    fun discard_新增表單有輸入_關閉表單而且不新增() {
        // Given
        val screen = launch()
        screen.waitForText(screen.itemCountTitle(4))
        screen.openAddForm(R.string.orders_edit_label_add_category)
        screen.type(screen.nameLabel, "手作小物")

        // When
        screen.discardForm(screen.newFormTitle)

        // Then
        assertFalse(screen.isShown("手作小物"))
        assertTrue(screen.isShown(screen.itemCountTitle(4)))
    }

    /** 驗證沒有輸入時取消直接關閉新增表單，不先確認 */
    @Test
    fun cancel_新增表單沒有輸入_直接關閉() {
        // Given
        val screen = launch()
        screen.waitForText(screen.itemCountTitle(4))
        screen.openAddForm(R.string.orders_edit_label_add_category)

        // When
        screen.cancelForm()

        // Then
        screen.waitUntilGone(screen.newFormTitle)
        assertFalse(screen.isShown(screen.string(R.string.orders_list_label_discard_changes)))
    }

    /**
     * 開啟 App 的主檔管理
     *
     * @param seed 種子的組合
     * @param kind 要管理的主檔
     * @param faults 帳本的讀取與寫入要發生的失敗
     * @return 顯示著主檔清單的畫面，測試結束時關閉
     */
    private fun launch(
        seed: SeedProfile = SeedProfile.LOOKUPS_ONLY,
        kind: LookupKind = LookupKind.CATEGORY,
        faults: LedgerFaults = LedgerFaults(),
    ): ScreenDriver {
        val screen = app.launch(seed, faults = faults)
        screen.openLookups(kind)
        return screen
    }
}
