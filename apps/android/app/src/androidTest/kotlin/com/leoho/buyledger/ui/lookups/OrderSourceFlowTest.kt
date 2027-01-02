package com.leoho.buyledger.ui.lookups

import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithText
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.debugsupport.LedgerWriteTarget
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.shared.domain.LookupKind
import com.leoho.buyledger.testing.LedgerFaults
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.ScriptedWriteFault
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.openLookups
import com.leoho.buyledger.ui.format.joinNames
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試訂單來源的費用、接受的付款方式、同名合併與刪除；帳本有 4 個訂單來源 */
class OrderSourceFlowTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "OrderSourceFlowTest")

    /** 名稱欄位朗讀的名稱 */
    private val ScreenDriver.nameLabel: String
        get() = string(R.string.orders_edit_label_source_name)

    /** 編輯表單的標題 */
    private val ScreenDriver.editFormTitle: String
        get() = string(R.string.orders_lookup_label_edit_order_source)

    /** 儲存按鈕的文字 */
    private val ScreenDriver.saveLabel: String
        get() = string(R.string.orders_edit_button_save)

    /** 訂單來源本身的平台手續費欄位朗讀的名稱 */
    private val ScreenDriver.platformFeeLabel: String
        get() = joinNames(listOf(SeedFixtures.Lookups.PLATFORM_FEE, string(R.string.orders_lookup_label_fee_value)))

    /** 信用卡的金流手續費欄位朗讀的名稱 */
    private val ScreenDriver.creditCardFeeLabel: String
        get() = joinNames(
            listOf(
                SeedFixtures.Lookups.CREDIT_CARD,
                SeedFixtures.Lookups.PAYMENT_FEE,
                string(R.string.orders_lookup_label_fee_value),
            ),
        )

    // spectra-scenario: lookup-management / Delete a lookup item
    /** 驗證確認刪除訂單來源後，清單移除它而且筆數減一 */
    @Test
    fun confirmDelete_沒有設定的訂單來源_清單移除而且筆數減少() {
        // Given
        val screen = launch()

        // When
        screen.deleteRow(SeedFixtures.Lookups.COMMUNITY)

        // Then
        screen.waitUntilGone(SeedFixtures.Lookups.COMMUNITY)
        screen.waitForText(screen.itemCountTitle(3))
    }

    // spectra-scenario: lookup-management / Configure a platform fee and an accepted payment method
    /** 驗證加入來源的費用與接受的付款方式並儲存後，重新開啟仍是相同的設定 */
    @Test
    fun save_設定來源費用與付款費用_重新開啟仍是相同設定() {
        // Given
        val screen = launch()
        val feeItemLabel = screen.string(R.string.orders_lookup_label_fee_item)
        val addFeeLabel = screen.string(R.string.orders_lookup_label_add_fee)
        screen.editRow(SeedFixtures.Lookups.COMMUNITY)
        screen.scrollAndClick(addFeeLabel)
        composeRule.chooseInMenuRow(feeItemLabel, SeedFixtures.Lookups.PLATFORM_FEE)
        screen.replaceText(screen.platformFeeLabel, "3")
        screen.scrollAndClick(screen.string(R.string.orders_lookup_label_add_accepted_payment_method))
        composeRule.chooseInMenuRow(
            label = screen.string(R.string.orders_list_label_payment_method),
            option = SeedFixtures.Lookups.CREDIT_CARD,
        )
        composeRule.revealAndClickDescription(joinNames(listOf(SeedFixtures.Lookups.CREDIT_CARD, addFeeLabel)))
        composeRule.chooseInMenuRow(feeItemLabel, SeedFixtures.Lookups.PAYMENT_FEE, index = 1)
        screen.replaceText(screen.creditCardFeeLabel, "2")

        // When
        screen.click(screen.saveLabel)
        screen.waitUntilGone(screen.editFormTitle)
        screen.editRow(SeedFixtures.Lookups.COMMUNITY)

        // Then
        assertConfiguration(screen, SeedFixtures.Lookups.COMMUNITY, platformFee = "3", creditCardFee = "2")
    }

    /** 驗證編輯有設定的訂單來源時，表單帶出它的費用、付款方式與付款方式的費用 */
    @Test
    fun open_有設定的訂單來源_帶出費用與付款方式() {
        // Given
        val screen = launch()

        // When
        screen.editRow(SeedFixtures.Lookups.SHOPEE)

        // Then
        assertConfiguration(screen, SeedFixtures.Lookups.SHOPEE, platformFee = "5", creditCardFee = "2")
    }

    /** 驗證移除費用與接受的付款方式並儲存後，重新開啟沒有任何設定 */
    @Test
    fun save_移除費用與付款方式_重新開啟沒有設定() {
        // Given
        val screen = launch()
        val deleteLabel = screen.string(R.string.common_action_button_delete)
        screen.editRow(SeedFixtures.Lookups.SHOPEE)
        composeRule.revealAndClickDescription(joinNames(listOf(SeedFixtures.Lookups.PLATFORM_FEE, deleteLabel)))
        composeRule.revealAndClickDescription(joinNames(listOf(SeedFixtures.Lookups.CREDIT_CARD, deleteLabel)))

        // When
        screen.click(screen.saveLabel)
        screen.waitUntilGone(screen.editFormTitle)
        screen.editRow(SeedFixtures.Lookups.SHOPEE)

        // Then
        assertEquals(SeedFixtures.Lookups.SHOPEE, screen.fieldText(screen.nameLabel))
        assertFalse(screen.isShown(SeedFixtures.Lookups.PLATFORM_FEE))
        assertFalse(screen.isShown(SeedFixtures.Lookups.CREDIT_CARD))
    }

    /** 驗證改成已經有的名稱時先確認，取消後表單保留輸入，確認之後兩個來源合併成一個 */
    @Test
    fun save_改名撞名_確認後才合併() {
        // Given
        val screen = launch()
        val notice = screen.string(R.string.orders_lookup_message_order_source_merge_notice)
        screen.editRow(SeedFixtures.Lookups.COMMUNITY)
        screen.replaceText(screen.nameLabel, SeedFixtures.Lookups.SHOPEE)
        screen.click(screen.saveLabel)
        screen.waitForText(notice)
        screen.click(screen.string(R.string.common_action_cancel))
        screen.waitUntilGone(notice)
        assertEquals(SeedFixtures.Lookups.SHOPEE, screen.fieldText(screen.nameLabel), "取消之後輸入不見了")

        // When
        screen.click(screen.saveLabel)
        screen.waitForText(notice)
        screen.click(screen.string(R.string.orders_lookup_label_merge_confirm))

        // Then
        screen.waitUntilGone(screen.editFormTitle)
        screen.waitUntilGone(SeedFixtures.Lookups.COMMUNITY)
        screen.waitForText(screen.itemCountTitle(3))
    }

    // spectra-scenario: lookup-management / Declining the merge changes nothing
    /** 驗證取消合併並捨棄變更後，兩個訂單來源與設定都沒有改變 */
    @Test
    fun save_撞名確認選取消後捨棄_兩個來源都不變() {
        // Given
        val screen = launch()
        val notice = screen.string(R.string.orders_lookup_message_order_source_merge_notice)
        screen.editRow(SeedFixtures.Lookups.COMMUNITY)
        screen.replaceText(screen.nameLabel, SeedFixtures.Lookups.SHOPEE)
        screen.click(screen.saveLabel)
        screen.waitForText(notice)

        // When
        screen.click(screen.string(R.string.common_action_cancel))
        screen.waitUntilGone(notice)
        screen.discardForm(screen.editFormTitle)

        // Then
        assertTrue(screen.isShown(SeedFixtures.Lookups.COMMUNITY))
        assertTrue(screen.isShown(screen.itemCountTitle(4)))
        screen.editRow(SeedFixtures.Lookups.SHOPEE)
        assertConfiguration(screen, SeedFixtures.Lookups.SHOPEE, platformFee = "5", creditCardFee = "2")
    }

    /** 驗證有還沒儲存的變更時，取消會先確認，選擇繼續編輯保留輸入，捨棄之後名稱不變 */
    @Test
    fun cancel_有未儲存的變更_確認後才捨棄() {
        // Given
        val screen = launch()
        val message = screen.string(R.string.orders_lookup_message_item_has_unsaved)
        screen.editRow(SeedFixtures.Lookups.COMMUNITY)
        screen.replaceText(screen.nameLabel, "代購群組")
        screen.cancelForm()
        screen.waitForText(message)
        screen.click(screen.string(R.string.orders_list_label_keep_editing))
        screen.waitUntilGone(message)
        assertEquals("代購群組", screen.fieldText(screen.nameLabel), "繼續編輯之後輸入不見了")

        // When
        screen.discardForm(screen.editFormTitle)

        // Then
        assertTrue(screen.isShown(SeedFixtures.Lookups.COMMUNITY))
        assertFalse(screen.isShown("代購群組"))
    }

    /** 驗證改了費用的數值之後，下滑不關閉也不詢問，返回鍵會先詢問，選擇繼續編輯後輸入還在 */
    @Test
    fun goBack_有修改_詢問後可以繼續編輯() {
        // Given
        val screen = launch()
        val question = screen.string(R.string.orders_lookup_message_item_has_unsaved)
        screen.editRow(SeedFixtures.Lookups.SHOPEE)
        screen.replaceText(screen.platformFeeLabel, "6")
        screen.finishTyping(screen.platformFeeLabel)
        screen.swipeDownSheet()
        assertFalse(screen.isShown(question), "下滑之後出現詢問")
        composeRule.onNodeWithText(screen.editFormTitle).assertIsDisplayed()

        // When
        screen.goBack()
        screen.waitForText(question)
        screen.click(screen.string(R.string.orders_list_label_keep_editing))
        screen.waitUntilGone(question)

        // Then
        composeRule.onNodeWithText(screen.editFormTitle).assertIsDisplayed()
        assertEquals("6", screen.fieldText(screen.platformFeeLabel))
    }

    // spectra-scenario: lookup-management / A failed configuration write leaves the source unchanged
    /** 驗證儲存失敗時表單保留輸入並說明原因，捨棄後重新開啟仍是原本的設定 */
    @Test
    fun save_寫入失敗_保留輸入並說明原因而且設定不變() {
        // Given
        val screen = launch(LedgerFaults(write = ScriptedWriteFault(LedgerWriteTarget.OTHER_LOOKUP)))
        screen.editRow(SeedFixtures.Lookups.SHOPEE)
        screen.replaceText(screen.platformFeeLabel, "6")

        // When
        screen.click(screen.saveLabel)
        screen.waitForText(R.string.orders_lookup_message_order_source_update_failed)
        val valueAfterFailure = screen.fieldText(screen.platformFeeLabel)
        screen.discardForm(screen.editFormTitle)
        screen.editRow(SeedFixtures.Lookups.SHOPEE)

        // Then
        assertEquals("6", valueAfterFailure)
        assertConfiguration(screen, SeedFixtures.Lookups.SHOPEE, platformFee = "5", creditCardFee = "2")
    }

    /**
     * 開啟 App 的訂單來源管理
     *
     * @param faults 帳本的讀取與寫入要發生的失敗
     * @return 已經列出訂單來源的畫面，測試結束時關閉
     */
    private fun launch(faults: LedgerFaults = LedgerFaults()): ScreenDriver {
        val screen = app.launch(SeedProfile.LOOKUPS_ONLY, faults = faults)
        screen.openLookups(LookupKind.ORDER_SOURCE)
        screen.waitForText(screen.itemCountTitle(4))
        return screen
    }

    /**
     * 確認表單的名稱、平台手續費，以及信用卡與它的金流手續費
     *
     * @param screen 開著編輯表單的畫面
     * @param name 訂單來源的名稱
     * @param platformFee 平台手續費的百分比
     * @param creditCardFee 信用卡的金流手續費百分比
     */
    private fun assertConfiguration(
        screen: ScreenDriver,
        name: String,
        platformFee: String,
        creditCardFee: String,
    ) {
        val paymentLabel = screen.string(R.string.orders_list_label_payment_method)
        val paymentRow = hasText(paymentLabel) and hasClickAction()
        assertEquals(name, screen.fieldText(screen.nameLabel))
        assertEquals(platformFee, screen.fieldText(screen.platformFeeLabel))
        composeRule.onAllNodes(paymentRow).assertCountEquals(1)
        composeRule.onAllNodes(paymentRow and hasText(SeedFixtures.Lookups.CREDIT_CARD)).assertCountEquals(1)
        assertEquals(creditCardFee, screen.fieldText(screen.creditCardFeeLabel))
    }
}
