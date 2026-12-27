package com.leoho.buyledger.ui.orders

import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditAmountField
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditIntent
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.ui.navigation.AppScreenKey
import com.leoho.buyledger.ui.navigation.OrderFormOpening
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue
import org.junit.Rule

/** 測試訂單在表單開啟之後於別處更新、刪除，或合併來源改變時的處理 */
class OrderEditConflictTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "OrderEditConflictTest")

    // spectra-scenario: android-app / Continuing with the latest content
    /** 驗證以最新內容繼續後再儲存，自己的備註與別處的實付金額都在 */
    @Test
    fun continueWithLatest_再儲存一次_保留自己的備註與別處的金額() {
        // Given
        val screen = launchConflict()

        // When
        screen.scrollAndClick(screen.string(R.string.orders_edit_button_continue_with_latest))
        screen.waitForDescription(screen.customerNameLabel)
        screen.saveForm()

        // Then
        assertEquals(MY_NOTES to OTHER_AMOUNT, readNotesAndAmount(screen))
    }

    // spectra-scenario: android-app / Discarding the changes
    /** 驗證捨棄修改後關閉表單，訂單是別處更新的內容 */
    @Test
    fun discard_捨棄我的修改_關閉表單並保留別處的內容() {
        // Given
        val screen = launchConflict()

        // When
        screen.scrollAndClick(screen.string(R.string.orders_edit_button_discard_my_changes))
        screen.waitUntilFormClosed()

        // Then
        assertEquals("" to OTHER_AMOUNT, readNotesAndAmount(screen))
    }

    /** 驗證衝突時不能以返回鍵離開，要從兩個選擇裡選一個 */
    @Test
    fun goBack_正在顯示衝突_留在兩個選擇() {
        // Given
        val screen = launchConflict()

        // When
        screen.goBack()

        // Then
        assertTrue(screen.isShown(screen.string(R.string.orders_edit_title_conflict)))
        assertFalse(screen.isDescribed(screen.string(R.string.common_action_cancel)), "衝突時有關閉鍵")
    }

    /** 驗證顯示衝突時每個觸控目標都夠大，而且朗讀得出名稱 */
    @Test
    fun touchTargets_正在顯示衝突_夠大而且有名稱() {
        // When
        val screen = launchConflict()

        // Then
        screen.assertTouchTargets()
    }

    // spectra-scenario: android-app / The order was deleted
    /** 驗證訂單已被刪除時說明沒有儲存，只能關閉 */
    @Test
    fun save_訂單已在別處刪除_說明原因而且只能關閉() {
        // Given
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)
        screen.openOrderForm(ORDER_ID)
        screen.type(screen.notesLabel, MY_NOTES)
        screen.deleteOrderElsewhere(app.process, ORDER_ID)

        // When
        screen.click(screen.string(R.string.orders_edit_button_save))

        // Then
        screen.waitForText(R.string.orders_general_message_order_no_longer_exists)
        assertClosesWithoutSaving(screen)
        assertFalse(screen.readOrderRows(app.process).any { it.id == ORDER_ID }, "刪除的訂單又出現了")
    }

    // spectra-scenario: android-app / A source of a merge was changed
    /** 驗證合併的來源已更新時不合併，說明原因而且只能關閉 */
    @Test
    fun save_合併的來源已在別處更新_不合併而且只能關閉() {
        // Given
        val screen = app.launch(SeedProfile.MERGE_CANDIDATES)
        val primaryId = SeedFixtures.Orders.MERGE_PRIMARY
        val secondaryId = SeedFixtures.Orders.MERGE_CANDIDATES.first()
        val orderIds = screen.readOrderRows(app.process).map { it.id }
        screen.openOrderDetail(primaryId)
        val opening = OrderFormOpening.Merge(primaryId, secondaryId, keptPhotoHashes = emptyList())
        screen.present(AppScreenKey.OrderForm(opening))
        screen.waitForFocusedForm()
        screen.changeOrderElsewhere(app.process, secondaryId, changeAmount)

        // When
        screen.click(screen.string(R.string.orders_edit_button_save))

        // Then
        screen.waitForText(R.string.orders_edit_message_merge_sources_changed)
        assertClosesWithoutSaving(screen)
        assertEquals(orderIds, screen.readOrderRows(app.process).map { it.id })
    }

    /**
     * 開啟表單輸入備註，同一筆訂單的實付金額在別處改掉之後儲存，等到顯示衝突
     *
     * @return 顯示著衝突的畫面
     */
    private fun launchConflict(): ScreenDriver {
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)
        screen.openOrderForm(ORDER_ID)
        screen.type(screen.notesLabel, MY_NOTES)
        screen.changeOrderElsewhere(app.process, ORDER_ID, changeAmount)
        screen.click(screen.string(R.string.orders_edit_button_save))
        screen.waitForText(R.string.orders_edit_title_conflict)
        return screen
    }

    /**
     * 確認說明原因之後，唯一的動作是關閉
     *
     * @param screen 顯示著沒有儲存的說明的畫面
     */
    private fun assertClosesWithoutSaving(screen: ScreenDriver) {
        val closeLabel = screen.string(R.string.common_action_label_close)
        val otherActions = listOf(R.string.orders_edit_button_save, R.string.common_action_button_retry)
        assertTrue(screen.isShown(screen.string(R.string.common_general_label_change_not_saved)))
        assertEquals(emptyList(), otherActions.map { screen.string(it) }.filter { screen.isShown(it) })
        screen.clickDescription(closeLabel)
        screen.waitUntilFormClosed()
    }

    /**
     * 讀取帳本裡的備註與實付金額
     *
     * @param screen 開著正式 App 的畫面
     * @return 備註與實付金額
     */
    private fun readNotesAndAmount(screen: ScreenDriver): Pair<String, String> {
        val form = screen.readOrder(app.process, ORDER_ID).form
        return form.notes to form.chargedAmount.value
    }

    /** 測試共用的內容 */
    private companion object {

        /** 表單編輯的訂單 */
        const val ORDER_ID = SeedFixtures.Orders.MINIMAL_TODAY

        /** 使用者輸入的備註 */
        const val MY_NOTES = "客人要禮盒"

        /** 別處改成的實付金額 */
        const val OTHER_AMOUNT = "3500"

        /** 在別處更改實付金額 */
        val changeAmount = OrderEditIntent.AmountChanged(OrderEditAmountField.CHARGED_AMOUNT, OTHER_AMOUNT)
    }
}
