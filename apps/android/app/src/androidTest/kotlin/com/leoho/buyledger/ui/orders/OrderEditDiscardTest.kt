package com.leoho.buyledger.ui.orders

import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.ui.navigation.AppScreenKey
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse

/** 測試關閉訂單表單：沒有修改時直接關閉，有修改時先詢問 */
class OrderEditDiscardTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "OrderEditDiscardTest")

    // spectra-scenario: android-app / Leaving a number field without typing
    /** 驗證點了金額欄但沒有輸入時，欄位還原成原本的金額，關閉時不詢問 */
    @Test
    fun cancel_金額只聚焦沒有輸入_直接關閉表單() {
        // Given
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)
        screen.openOrderForm(SeedFixtures.Orders.MINIMAL_TODAY)
        composeRule.tapField(screen.chargedAmountLabel)
        val textWhileFocused = screen.fieldText(screen.chargedAmountLabel)

        // When
        screen.pressImeAction(screen.chargedAmountLabel)
        val textAfterLeaving = screen.fieldText(screen.chargedAmountLabel)
        screen.cancelForm()

        // Then
        assertClosedWithoutQuestion(screen)
        assertEquals("", textWhileFocused)
        assertEquals(CHARGED_AMOUNT, textAfterLeaving)
    }

    /** 驗證輸入金額之後又全部刪掉時還原成原本的金額，關閉時不詢問 */
    @Test
    fun cancel_金額輸入後刪空_還原原值並直接關閉() {
        // Given
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)
        screen.openOrderForm(SeedFixtures.Orders.MINIMAL_TODAY)

        // When
        screen.type(screen.chargedAmountLabel, "9")
        screen.replaceText(screen.chargedAmountLabel, "")
        screen.pressImeAction(screen.chargedAmountLabel)
        val restoredAmount = screen.fieldText(screen.chargedAmountLabel)
        screen.cancelForm()

        // Then
        assertClosedWithoutQuestion(screen)
        assertEquals(CHARGED_AMOUNT, restoredAmount)
    }

    /** 驗證有無卡折抵的訂單，實付輸入後又刪掉時折抵不變，關閉時不詢問 */
    @Test
    fun cancel_已有折抵時實付刪空_折抵還原並直接關閉() {
        // Given
        val screen = app.launch(SeedProfile.PAYMENT_METHOD_CORRECTION)
        screen.openOrderForm(SeedFixtures.Orders.PAYMENT_METHOD_CORRECTION)

        // When
        screen.type(screen.chargedAmountLabel, "5")
        screen.replaceText(screen.chargedAmountLabel, "")
        screen.pressImeAction(screen.chargedAmountLabel)
        val deduction = screen.fieldText(screen.deductionLabel)
        screen.cancelForm()

        // Then
        assertClosedWithoutQuestion(screen)
        assertEquals("100", deduction)
    }

    /** 驗證從詳情開啟編輯而沒有修改時，系統的返回操作回到同一筆訂單的詳情 */
    @Test
    fun cancel_從詳情開啟編輯沒有修改_回到同一筆詳情() {
        // Given
        val screen = app.launch(SeedProfile.MERGE_CANDIDATES)
        screen.openOrderForm(SeedFixtures.Orders.MERGE_PRIMARY)

        // When
        screen.goBack()

        // Then
        assertClosedWithoutQuestion(screen)
        assertEquals<AppScreenKey>(AppScreenKey.OrderDetail(SeedFixtures.Orders.MERGE_PRIMARY), screen.topScreen)
    }

    /** 驗證開啟選擇器而沒有選擇時不算修改，關閉時不詢問 */
    @Test
    fun cancel_進過選擇器沒有修改_直接關閉() {
        // Given
        val screen = app.launch(SeedProfile.LOOKUPS_ONLY)
        screen.openBlankForm()

        // When
        val pickerTitle = screen.openFormPicker(
            R.string.orders_detail_label_order_source,
            R.string.orders_edit_label_select_order_source,
        )
        screen.goBack()
        screen.waitUntilGone(pickerTitle)
        screen.cancelForm()

        // Then
        assertClosedWithoutQuestion(screen)
    }

    /** 驗證有修改時先詢問，選擇繼續編輯後留在表單而且輸入還在 */
    @Test
    fun cancel_有修改時選繼續編輯_留在表單() {
        // Given
        val screen = app.launch(SeedProfile.LOOKUPS_ONLY)
        screen.openBlankForm()
        screen.type(screen.customerNameLabel, "王小明")
        screen.finishTyping(screen.customerNameLabel)

        // When
        screen.goBack()
        screen.waitForText(R.string.orders_edit_message_order_has_unsaved)
        screen.click(screen.string(R.string.orders_list_label_keep_editing))
        screen.waitUntilGone(screen.string(R.string.orders_edit_message_order_has_unsaved))

        // Then
        assertEquals("王小明", screen.fieldText(screen.customerNameLabel))
    }

    /** 驗證有修改時選擇捨棄，表單關閉並回到清單，沒有留下訂單 */
    @Test
    fun discard_有修改_關閉表單並回到清單() {
        // Given
        val screen = app.launch(SeedProfile.LOOKUPS_ONLY)
        screen.openBlankForm()
        screen.type(screen.customerNameLabel, "王小明")

        // When
        screen.cancelForm()
        screen.waitForText(R.string.orders_edit_message_order_has_unsaved)
        screen.click(screen.string(R.string.orders_list_label_discard_changes))

        // Then
        screen.waitUntilFormClosed()
        assertEquals<AppScreenKey>(AppScreenKey.OrderList, screen.topScreen)
        assertFalse(screen.isShown("王小明"), "捨棄之後清單還有這筆訂單")
    }

    /** 驗證空白的新訂單沒有修改時，關閉後回到清單 */
    @Test
    fun cancel_新增表單沒有修改_回到清單() {
        // Given
        val screen = app.launch(SeedProfile.FULL_ORDERS)
        screen.openBlankForm()

        // When
        screen.cancelForm()

        // Then
        assertClosedWithoutQuestion(screen)
        assertEquals<AppScreenKey>(AppScreenKey.OrderList, screen.topScreen)
    }

    /**
     * 確認表單直接關閉，沒有詢問是否捨棄
     *
     * @param screen 剛送出關閉的畫面
     */
    private fun assertClosedWithoutQuestion(screen: ScreenDriver) {
        val question = screen.string(R.string.orders_edit_message_order_has_unsaved)
        assertFalse(screen.isShown(question), "沒有修改卻詢問是否捨棄")
        screen.waitUntilFormClosed()
    }

    /** 種子訂單的內容 */
    private companion object {

        /** `MINIMAL_TODAY` 的客戶實付 */
        const val CHARGED_AMOUNT = "4200"
    }
}
