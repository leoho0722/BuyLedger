package com.leoho.buyledger.ui.orders

import androidx.annotation.StringRes
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeedFixtures.Lookups
import com.leoho.buyledger.testing.SeededAppRule
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試訂單來源、付款方式與手續費互相影響的規則在表單上的結果 */
class OrderEditFeesTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "OrderEditFeesTest")

    /** 驗證選擇蝦皮時帶入平台手續費，新訂單自動帶入的刷卡手續費還在 */
    @Test
    fun selectSource_選蝦皮_帶入平台手續費並保留自動帶入的費用() {
        // Given
        val screen = launchBlankForm()

        // When
        screen.selectSource(Lookups.SHOPEE)

        // Then
        assertEquals("5.00", screen.fieldText(Lookups.PLATFORM_FEE))
        assertEquals("1.50", screen.fieldText(Lookups.CARD_FEE))
    }

    /** 驗證選擇蝦皮再選信用卡時，平台與金流兩種手續費都帶入 */
    @Test
    fun selectPaymentMethod_選蝦皮再選信用卡_帶入兩種手續費() {
        // Given
        val screen = launchBlankForm()
        screen.selectSource(Lookups.SHOPEE)

        // When
        screen.selectPaymentMethod(Lookups.CREDIT_CARD)

        // Then
        assertEquals("5.00", screen.fieldText(Lookups.PLATFORM_FEE))
        assertEquals("2.00", screen.fieldText(Lookups.PAYMENT_FEE))
    }

    /** 驗證換到也接受信用卡的來源時保留付款方式，手續費換成新來源的設定 */
    @Test
    fun selectSource_換到也接受信用卡的來源_保留付款方式並換成新的費用() {
        // Given
        val screen = launchBlankForm()
        screen.selectSource(Lookups.SHOPEE)
        screen.selectPaymentMethod(Lookups.CREDIT_CARD)

        // When
        screen.selectSource(Lookups.OFFICIAL_SITE)

        // Then
        val paymentRow = hasText(screen.string(R.string.orders_list_label_payment_method)) and
            hasText(Lookups.CREDIT_CARD)
        composeRule.onNode(paymentRow).assertExists("沒有保留付款方式")
        assertEquals("2.75", screen.fieldText(Lookups.PAYMENT_FEE))
        assertEquals("1.50", screen.fieldText(Lookups.CARD_FEE))
        assertFalse(hasFeeField(Lookups.PLATFORM_FEE), "還留著蝦皮的平台手續費")
    }

    // spectra-scenario: order-editor-options / A payment method cleared by a source change must be chosen again
    /** 驗證換到不接受信用卡的來源時付款方式顯示請選擇，重新選擇之後才能儲存，重開後是新的來源與付款方式 */
    @Test
    fun selectSource_換到不接受信用卡的來源_重選付款方式後才能儲存() {
        // Given
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)
        screen.openOrderForm(SeedFixtures.Orders.MINIMAL_TODAY)

        // When
        screen.selectSource(Lookups.INSTAGRAM)
        val placeholder = screen.string(R.string.orders_edit_label_please_select)
        val isCleared = hasRow(screen, R.string.orders_list_label_payment_method, placeholder)
        val isEnabledBeforeSelecting = composeRule.isSaveEnabled(screen)
        screen.selectPaymentMethod(Lookups.BANK_TRANSFER)
        val isSelected = hasRow(screen, R.string.orders_list_label_payment_method, Lookups.BANK_TRANSFER)
        val isEnabledAfterSelecting = composeRule.isSaveEnabled(screen)
        screen.saveForm()
        screen.openOrderForm(SeedFixtures.Orders.MINIMAL_TODAY)

        // Then
        assertTrue(isCleared, "付款方式沒有顯示請選擇")
        assertFalse(isEnabledBeforeSelecting, "還沒重新選擇付款方式就可以儲存")
        assertTrue(isSelected, "付款方式沒有顯示重新選擇的結果")
        assertTrue(isEnabledAfterSelecting, "重新選擇付款方式之後不能儲存")
        assertTrue(hasRow(screen, R.string.orders_detail_label_order_source, Lookups.INSTAGRAM), "沒有儲存訂單來源")
        assertTrue(hasRow(screen, R.string.orders_list_label_payment_method, Lookups.BANK_TRANSFER), "沒有儲存付款方式")
    }

    /** 驗證新增費用時不列出已經在訂單上的項目，選了之後帶入它的預設值 */
    @Test
    fun addFee_已有刷卡手續費_選擇器不列它而且帶入預設值() {
        // Given
        val screen = launchBlankForm()
        val pickerTitle = screen.openFeePicker()

        // When
        val isExistingFeeListed = screen.isShown(Lookups.CARD_FEE)
        screen.revealAndClick(Lookups.PACKAGING_FEE)
        screen.waitUntilGone(pickerTitle)

        // Then
        assertFalse(isExistingFeeListed, "列出已經在訂單上的費用")
        assertEquals("30", screen.fieldText(Lookups.PACKAGING_FEE))
    }

    /** 驗證點了刪除鍵之後，那筆費用從表單消失，其他費用還在 */
    @Test
    fun deleteFee_刪除包材費_費用列消失() {
        // Given
        val screen = launchBlankForm()
        val pickerTitle = screen.openFeePicker()
        screen.revealAndClick(Lookups.PACKAGING_FEE)
        screen.waitUntilGone(pickerTitle)

        // When
        composeRule
            .onNode(hasContentDescription(screen.string(R.string.orders_edit_delete_row, Lookups.PACKAGING_FEE)))
            .performScrollTo()
            .performClick()

        // Then
        composeRule.waitForIdle()
        assertFalse(hasFeeField(Lookups.PACKAGING_FEE), "沒有刪除包材費")
        assertTrue(hasFeeField(Lookups.CARD_FEE), "刪除了其他費用")
    }

    /** 驗證還沒選訂單來源時，付款方式不能點，而且說明要先選來源 */
    @Test
    fun paymentMethod_還沒選訂單來源_停用並提示先選來源() {
        // Given
        val screen = launchBlankForm()

        // When
        val row = hasText(screen.string(R.string.orders_list_label_payment_method)) and
            hasText(screen.string(R.string.orders_edit_label_select_order_source_first))

        // Then
        composeRule.onNode(row).assertIsNotEnabled()
    }

    /** 驗證選了蝦皮之後，付款方式只列出蝦皮接受的信用卡 */
    @Test
    fun openPaymentPicker_選蝦皮後_只列接受的付款方式() {
        // Given
        val screen = launchBlankForm()
        screen.selectSource(Lookups.SHOPEE)

        // When
        screen.openFormPicker(
            R.string.orders_list_label_payment_method,
            R.string.orders_list_label_select_payment_method,
        )

        // Then
        val others = listOf(Lookups.BANK_TRANSFER, Lookups.CARDLESS)
        assertTrue(screen.isShown(Lookups.CREDIT_CARD))
        assertEquals(emptyList(), others.filter(screen::isShown))
    }

    /**
     * 開啟空白的新訂單
     *
     * @return 顯示著表單的畫面
     */
    private fun launchBlankForm(): ScreenDriver = app.launch(SeedProfile.LOOKUPS_ONLY).also { it.openBlankForm() }

    /**
     * 開啟費用項目的選擇器
     *
     * @receiver 顯示著訂單表單的畫面
     * @return 選擇器的標題
     */
    private fun ScreenDriver.openFeePicker(): String =
        openFormPicker(R.string.orders_lookup_label_add_fee, R.string.orders_lookup_label_fee_item)

    /**
     * 表單上有沒有一列選擇器顯示指定的值
     *
     * @param screen 顯示著訂單表單的畫面
     * @param labelId 那一列的名稱
     * @param value 目前的選擇，或還沒選擇時的提示
     * @return 名稱與值在同一列時為 `true`
     */
    private fun hasRow(
        screen: ScreenDriver,
        @StringRes labelId: Int,
        value: String,
    ): Boolean = composeRule
        .onAllNodes(hasText(screen.string(labelId)) and hasText(value) and hasClickAction())
        .fetchSemanticsNodes()
        .isNotEmpty()

    /**
     * 表單上有沒有一筆費用
     *
     * @param name 費用的名稱
     * @return 有它的數值欄位時為 `true`
     */
    private fun hasFeeField(name: String): Boolean = composeRule
        .onAllNodes(hasSetTextAction() and hasContentDescription(name))
        .fetchSemanticsNodes()
        .isNotEmpty()
}
