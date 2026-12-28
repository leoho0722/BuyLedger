package com.leoho.buyledger.ui.components

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertIsOff
import androidx.compose.ui.test.assertIsOn
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isToggleable
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.ui.designsystem.ComponentRule
import kotlin.test.Test
import kotlin.test.assertEquals
import org.junit.Rule

/** 測試付款方式的名稱與兩個分類開關 */
class BLPaymentMethodEditorTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示付款方式欄位的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 名稱 */
    private var name by mutableStateOf("匯款")

    /** 是否是無卡類 */
    private var isCardless by mutableStateOf(false)

    /** 是否是銀行匯款類 */
    private var isBankTransfer by mutableStateOf(true)

    /** 是否可以編輯 */
    private var isEnabled by mutableStateOf(true)

    /** 驗證名稱與兩個開關各自回報，不互相影響 */
    @Test
    fun edit_改名稱與無卡類_不影響銀行匯款類() {
        // Given
        val screen = showEditor()
        val cardlessLabel = screen.string(R.string.common_ui_label_mark_as_cardless)
        val bankTransferLabel = screen.string(R.string.common_ui_label_mark_as_bank)

        // When
        screen.type(screen.string(R.string.orders_detail_label_payment_method_name), "二")
        screen.click(cardlessLabel)

        // Then
        assertEquals("匯款二", name)
        composeRule.onNode(isToggleable() and hasText(cardlessLabel)).assertIsOn()
        composeRule.onNode(isToggleable() and hasText(bankTransferLabel)).assertIsOn()
        screen.click(bankTransferLabel)
        composeRule.onNode(isToggleable() and hasText(cardlessLabel)).assertIsOn()
        composeRule.onNode(isToggleable() and hasText(bankTransferLabel)).assertIsOff()
    }

    /** 驗證儲存中名稱與兩個開關都不能操作 */
    @Test
    fun edit_儲存中_全部停用() {
        // Given
        isEnabled = false

        // When
        val screen = showEditor()

        // Then
        val nameLabel = screen.string(R.string.orders_detail_label_payment_method_name)
        composeRule.onNode(hasContentDescription(nameLabel)).assertIsNotEnabled()
        listOf(R.string.common_ui_label_mark_as_cardless, R.string.common_ui_label_mark_as_bank).forEach {
            composeRule.onNode(isToggleable() and hasText(screen.string(it))).assertIsNotEnabled()
        }
    }

    /**
     * 顯示付款方式的欄位，編輯的內容存進各個狀態
     *
     * @return 操作畫面的物件
     */
    private fun showEditor(): ScreenDriver = component.show {
        BLPaymentMethodEditor(
            name = name,
            isCardless = isCardless,
            isBankTransfer = isBankTransfer,
            isEnabled = isEnabled,
            errorMessage = null,
            onNameChange = { name = it },
            onCardlessChange = { isCardless = it },
            onBankTransferChange = { isBankTransfer = it },
        )
    }
}
