package com.leoho.buyledger.ui.lookups

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isToggleable
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performScrollTo
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem
import com.leoho.buyledger.shared.presentation.lookups.paymentmethods.PaymentMethodEditForm
import com.leoho.buyledger.shared.presentation.lookups.paymentmethods.PaymentMethodManagementForm
import com.leoho.buyledger.shared.presentation.lookups.paymentmethods.PaymentMethodManagementIntent
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.ui.designsystem.ComponentRule
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試主檔表單的收起、儲存中的狀態與沒有存成功的原因；以編輯付款方式的表單代表 */
class LookupFormSheetTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示表單的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 表單目前的內容 */
    private var form by mutableStateOf(EDITED_FORM)

    /** 依序記下畫面送出的意圖 */
    private val intents = mutableListOf<PaymentMethodManagementIntent>()

    /** 說明內容在別處改過的訊息 */
    private val ScreenDriver.changedMessage: String
        get() = string(R.string.common_general_message_content_changed_elsewhere)

    /** 載入最新內容的按鈕 */
    private val ScreenDriver.reloadLabel: String
        get() = string(R.string.common_general_label_load_latest_content)

    /** 儲存按鈕的文字 */
    private val ScreenDriver.saveLabel: String
        get() = string(R.string.orders_edit_button_save)

    /** 名稱欄位朗讀的名稱 */
    private val ScreenDriver.nameLabel: String
        get() = string(R.string.orders_detail_label_payment_method_name)

    // spectra-scenario: sheet-dismissal-safeguard / Dirty edit sheet resists swipe-to-dismiss
    /** 驗證有還沒儲存的變更時，下滑不做事，返回鍵送出一次取消，表單留在原位而且保留輸入 */
    @Test
    fun dismiss_有未儲存的變更_下滑不做事而且返回鍵送出取消() {
        // Given
        val screen = showSheet()
        val originalBounds = screen.bounds(screen.saveLabel)

        // When
        screen.swipeDownSheet()
        val countAfterSwipe = intents.size
        screen.goBack()
        screen.waitUntil { intents.size > countAfterSwipe }
        composeRule.waitForIdle()

        // Then
        assertEquals(0, countAfterSwipe)
        assertSent(PaymentMethodManagementIntent.CancelTapped)
        assertEquals(originalBounds, screen.bounds(screen.saveLabel))
        assertEquals(EDITED_FORM.name, screen.fieldText(screen.nameLabel))
    }

    /** 驗證儲存中不能收起也不能再改，標題列的取消與儲存都停用 */
    @Test
    fun save_儲存中_不能收起而且欄位停用() {
        // Given
        form = EDITED_FORM.copy(isSaving = true)
        val screen = showSheet()

        // When
        screen.swipeDownSheet()
        screen.goBack()

        // Then
        assertTrue(screen.isShown(screen.saveLabel))
        assertSent()
        composeRule.onNode(hasContentDescription(screen.string(R.string.common_action_cancel))).assertIsNotEnabled()
        composeRule.onNode(hasText(screen.saveLabel)).assertIsNotEnabled()
        composeRule.onNode(hasContentDescription(screen.nameLabel)).assertIsNotEnabled()
        composeRule
            .onNode(isToggleable() and hasText(screen.string(R.string.common_ui_label_mark_as_cardless)))
            .assertIsNotEnabled()
    }

    /** 驗證內容在別處改過時不能儲存，朗讀原因並可以載入最新的內容 */
    @Test
    fun problem_內容在別處改過_可以載入最新內容() {
        // Given
        val screen = showSheet()
        composeRule.onNode(hasText(screen.saveLabel)).assertIsEnabled()

        // When
        screen.onMain { form = EDITED_FORM.copy(problem = LookupFormProblem.CHANGED_ELSEWHERE) }
        screen.waitForText(screen.changedMessage)
        screen.scrollAndClick(screen.reloadLabel)

        // Then
        composeRule.onNodeWithText(screen.changedMessage).assert(isPolitelySpoken)
        composeRule.onNode(hasText(screen.saveLabel)).assertIsNotEnabled()
        assertSent(PaymentMethodManagementIntent.LoadLatestTapped)
    }

    /** 驗證重新載入失敗後再試一次時，等待期間不重複朗讀原本的原因 */
    @Test
    fun problem_載入失敗後再試一次_不重複朗讀原本的原因() {
        // Given
        form = EDITED_FORM.copy(problem = LookupFormProblem.RELOAD_FAILED)
        val screen = showSheet()
        screen.waitForText(R.string.common_general_message_latest_content_not_loaded)

        // When
        screen.onMain { form = EDITED_FORM.copy(problem = LookupFormProblem.CHANGED_ELSEWHERE) }
        screen.waitForText(screen.changedMessage)

        // Then
        composeRule.onNodeWithText(screen.changedMessage).assert(!isPolitelySpoken)
    }

    /** 驗證內容在別處刪除時說明原因，不能儲存也沒有載入最新內容的按鈕 */
    @Test
    fun problem_內容在別處刪除_不能儲存也不能載入() {
        // Given
        form = EDITED_FORM.copy(problem = LookupFormProblem.REMOVED_ELSEWHERE)

        // When
        val screen = showSheet()

        // Then
        assertTrue(screen.isShown(screen.string(R.string.common_general_message_content_removed_elsewhere)))
        assertFalse(screen.isShown(screen.reloadLabel))
        composeRule.onNode(hasText(screen.saveLabel)).assertIsNotEnabled()
    }

    /** 驗證系統字級兩倍時，標題列的動作看得到，最下方的原因與按鈕能捲動到 */
    @Test
    fun form_字級兩倍_原因與按鈕都捲動得到() {
        // Given
        form = EDITED_FORM.copy(problem = LookupFormProblem.CHANGED_ELSEWHERE)
        val screen = showSheet()

        // When
        screen.setFontScale(2f)
        screen.waitForText(screen.changedMessage)

        // Then
        composeRule.onNodeWithText(screen.saveLabel).assertIsDisplayed()
        composeRule.onNodeWithText(screen.changedMessage).performScrollTo().assertIsDisplayed()
        composeRule.onNodeWithText(screen.reloadLabel).performScrollTo().assertIsDisplayed()
    }

    /**
     * 顯示表單，等到開啟的動畫播完；送出的意圖只記下來，不改變表單
     *
     * @return 操作畫面的物件
     */
    private fun showSheet(): ScreenDriver {
        val screen = component.show {
            PaymentMethodFormSheet(
                form = PaymentMethodManagementForm.Edit(form),
                onIntent = { intents += it },
            )
        }
        screen.waitForText(screen.saveLabel)
        composeRule.waitForIdle()
        return screen
    }

    /**
     * 確認畫面送出的全部意圖
     *
     * @param expected 依送出的順序；沒有時代表什麼都沒有送出
     */
    private fun assertSent(vararg expected: PaymentMethodManagementIntent) {
        assertEquals(expected.toList(), intents)
    }

    /** 測試共用的內容 */
    private companion object {

        /** 改了名稱而還沒儲存的表單 */
        val EDITED_FORM = PaymentMethodEditForm(
            originalName = "信用卡",
            originalIsCardless = false,
            originalIsBankTransfer = false,
            name = "信用卡一次付清",
            isCardless = false,
            isBankTransfer = false,
            isSaving = false,
            isDiscardConfirmationPresented = false,
            correction = null,
            problem = null,
        )

        /** 出現或改變時會朗讀 */
        val isPolitelySpoken = SemanticsMatcher.expectValue(SemanticsProperties.LiveRegion, LiveRegionMode.Polite)
    }
}
