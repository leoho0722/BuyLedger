package com.leoho.buyledger.ui.lookups

import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsOff
import androidx.compose.ui.test.assertIsOn
import androidx.compose.ui.test.getUnclippedBoundsInRoot
import androidx.compose.ui.test.hasStateDescription
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isToggleable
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
import com.leoho.buyledger.testing.openOrders
import com.leoho.buyledger.ui.components.BLTestTags
import com.leoho.buyledger.ui.format.AmountSign
import com.leoho.buyledger.ui.format.formatConjunction
import com.leoho.buyledger.ui.format.formatTwd
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試付款方式的刪除、分類、儲存失敗與既有訂單的更正；帳本有 6 個付款方式 */
class PaymentMethodFlowTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "PaymentMethodFlowTest")

    /** 名稱欄位朗讀的名稱 */
    private val ScreenDriver.nameLabel: String
        get() = string(R.string.orders_detail_label_payment_method_name)

    /** 無卡分類的開關 */
    private val ScreenDriver.cardlessSwitch: String
        get() = string(R.string.common_ui_label_mark_as_cardless)

    /** 銀行匯款分類的開關 */
    private val ScreenDriver.bankTransferSwitch: String
        get() = string(R.string.common_ui_label_mark_as_bank)

    /** 更正會重算 1 筆訂單的說明 */
    private val ScreenDriver.correctionMessage: String
        get() = activity.resources.getQuantityString(R.plurals.orders_lookup_message_confirm_recalculate_notice, 1, "1")

    /** 編輯表單的標題 */
    private val ScreenDriver.editFormTitle: String
        get() = string(R.string.orders_lookup_label_edit_payment_method)

    // spectra-scenario: lookup-management / Cardless payment method shows badge and note
    /** 驗證清單讀到之後，無卡的列標示無卡，而且清單下方顯示無卡付款的說明 */
    @Test
    fun openLookups_讀到付款方式_無卡的列有標籤而且下方有說明() {
        // Given
        val screen = launch()
        val guide = screen.string(R.string.orders_lookup_message_payment_method_guide)
        val cardlessRow = hasText(SeedFixtures.Lookups.CARDLESS) and
            hasStateDescription(screen.string(R.string.orders_detail_label_cardless))

        // When
        screen.scrollListTo(guide)
        val guideTop = composeRule.onNodeWithText(guide).getUnclippedBoundsInRoot().top
        val rowBottom = composeRule.onNode(cardlessRow).getUnclippedBoundsInRoot().bottom

        // Then
        composeRule.onNodeWithText(guide).assertIsDisplayed()
        assertTrue(rowBottom <= guideTop, "說明沒有排在清單下方")
    }

    /** 驗證取消刪除時付款方式還在，確認之後才移除 */
    @Test
    fun confirmDelete_先取消再確認_確認後才移除() {
        // Given
        val screen = launch()
        val dialogTitle = screen.string(R.string.orders_detail_label_delete_item)
        screen.requestDeletion(SeedFixtures.Lookups.CARDLESS)
        screen.click(screen.string(R.string.common_action_cancel))
        screen.waitUntilGone(dialogTitle)
        assertTrue(screen.isShown(screen.itemCountTitle(6)), "取消之後筆數改變了")

        // When
        screen.deleteRow(SeedFixtures.Lookups.CARDLESS)

        // Then
        screen.waitUntilGone(SeedFixtures.Lookups.CARDLESS)
        screen.waitForText(screen.itemCountTitle(5))
    }

    // spectra-scenario: lookup-management / Bank-transfer payment method shows the badge
    /** 驗證信用卡開啟銀行匯款的分類並儲存後，它的列標示銀行匯款 */
    @Test
    fun save_信用卡開啟銀行匯款_列顯示銀行匯款() {
        // Given
        val screen = launch()
        screen.editRow(SeedFixtures.Lookups.CREDIT_CARD)
        composeRule.onNode(isToggleable() and hasText(screen.bankTransferSwitch)).assertIsOff()
        screen.scrollAndClick(screen.bankTransferSwitch)

        // When
        screen.click(screen.string(R.string.orders_edit_button_save))

        // Then
        screen.waitUntilGone(screen.editFormTitle)
        composeRule.waitForRow(
            name = SeedFixtures.Lookups.CREDIT_CARD,
            description = screen.string(R.string.orders_edit_label_bank_transfer),
        )
    }

    // spectra-scenario: lookup-management / A method flagged both cardless and bank transfer shows both badges
    /** 驗證新增時可以同時設定名稱與兩種分類，清單的列標示兩種 */
    @Test
    fun save_新增時開啟兩種分類_列標示兩種分類() {
        // Given
        val screen = launch()
        screen.openAddForm(R.string.orders_edit_label_add_payment_method)
        screen.scrollAndClick(screen.cardlessSwitch)
        screen.scrollAndClick(screen.bankTransferSwitch)
        screen.type(screen.nameLabel, "無卡分期匯款")

        // When
        screen.click(screen.string(R.string.orders_list_button_add))

        // Then
        screen.waitForText(screen.itemCountTitle(7))
        screen.scrollListTo("無卡分期匯款")
        val badges = listOf(R.string.orders_detail_label_cardless, R.string.orders_edit_label_bank_transfer)
        composeRule.waitForRow(
            name = "無卡分期匯款",
            description = formatConjunction(badges.map { screen.string(it) }, screen.locale),
        )
    }

    // spectra-scenario: android-app / Saving a payment method fails
    // spectra-scenario: shared-presentation-store / A failed write on an open form
    /** 驗證儲存失敗時表單保留輸入，原因顯示在表單上並朗讀 */
    @Test
    fun save_寫入失敗_表單保留輸入並朗讀原因() {
        // Given
        val fault = ScriptedWriteFault(LedgerWriteTarget.OTHER_LOOKUP)
        val screen = launch(faults = LedgerFaults(write = fault))
        screen.editRow(SeedFixtures.Lookups.CREDIT_CARD)
        screen.replaceText(screen.nameLabel, "信用卡一次付清")

        // When
        screen.click(screen.string(R.string.orders_edit_button_save))

        // Then
        val message = screen.string(R.string.orders_lookup_message_payment_method_update_failed)
        screen.waitForText(message)
        val isSpoken = SemanticsMatcher.expectValue(SemanticsProperties.LiveRegion, LiveRegionMode.Polite)
        composeRule.onAllNodes(hasText(message) and isSpoken).assertCountEquals(1)
        assertEquals("信用卡一次付清", screen.fieldText(screen.nameLabel))
        assertTrue(screen.isShown(screen.editFormTitle))
    }

    // spectra-scenario: sheet-dismissal-safeguard / Dirty edit sheet resists swipe-to-dismiss
    // spectra-scenario: sheet-dismissal-safeguard / Keep editing returns to the form
    /** 驗證改了分類之後，下滑不關閉也不詢問，返回鍵會先詢問，選擇繼續編輯後分類仍是修改的結果 */
    @Test
    fun goBack_有修改_詢問後可以繼續編輯() {
        // Given
        val screen = launch()
        val question = screen.string(R.string.common_ui_message_payment_method_has)
        screen.editRow(SeedFixtures.Lookups.CREDIT_CARD)
        // 切換分類不會開啟鍵盤，返回鍵直接交給表單
        screen.scrollAndClick(screen.bankTransferSwitch)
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
        composeRule.onNode(isToggleable() and hasText(screen.bankTransferSwitch)).assertIsOn()
    }

    // spectra-scenario: lookup-management / Confirmation states the blast radius
    // spectra-scenario: lookup-management / Declining leaves everything unchanged
    /** 驗證關閉無卡分類時說明會重算的訂單筆數，取消之後表單保留輸入，訂單與分類都不變 */
    @Test
    fun clearCardless_取消更正_說明筆數而且訂單與分類不變() {
        // Given
        val screen = launch(SeedProfile.PAYMENT_METHOD_CORRECTION)
        requestCorrection(screen)

        // When
        screen.click(screen.string(R.string.common_action_cancel))
        screen.waitUntilGone(screen.correctionMessage)
        composeRule.onNode(isToggleable() and hasText(screen.cardlessSwitch)).assertIsOff()
        screen.discardForm(screen.editFormTitle)

        // Then
        composeRule.waitForRow(
            name = SeedFixtures.Lookups.CARDLESS,
            description = screen.string(R.string.orders_detail_label_cardless),
        )
        screen.openOrders()
        assertOrderProfit(screen, "453")
    }

    // spectra-scenario: lookup-management / Clearing the cardless flag clears dependent amounts
    /** 驗證確認更正之後既有訂單的折抵與補款歸零，重新啟動後獲利仍是重算的結果 */
    @Test
    fun clearCardless_確認更正後重新啟動_訂單獲利已重算並保存() {
        // Given
        val screen = launch(SeedProfile.PAYMENT_METHOD_CORRECTION)
        requestCorrection(screen)
        screen.click(screen.string(R.string.orders_detail_label_confirm_correction))
        screen.waitUntilGone(screen.editFormTitle)

        // When
        val reopened = app.reopen()

        // Then
        reopened.openOrders()
        assertOrderProfit(reopened, "523")
    }

    /**
     * 開啟 App 的付款方式管理
     *
     * @param seed 種子的組合
     * @param faults 帳本的讀取與寫入要發生的失敗
     * @return 已經列出付款方式的畫面，測試結束時關閉
     */
    private fun launch(
        seed: SeedProfile = SeedProfile.LOOKUPS_ONLY,
        faults: LedgerFaults = LedgerFaults(),
    ): ScreenDriver {
        val screen = app.launch(seed, faults = faults)
        screen.openLookups(LookupKind.PAYMENT_METHOD)
        screen.waitForText(screen.itemCountTitle(6))
        return screen
    }

    /**
     * 關閉無卡的分類並儲存，等到更正的確認出現
     *
     * @param screen 顯示著付款方式清單的畫面
     */
    private fun requestCorrection(screen: ScreenDriver) {
        screen.editRow(SeedFixtures.Lookups.CARDLESS)
        composeRule.onNode(isToggleable() and hasText(screen.cardlessSwitch)).assertIsOn()
        screen.scrollAndClick(screen.cardlessSwitch)
        screen.click(screen.string(R.string.orders_edit_button_save))
        screen.waitForText(screen.correctionMessage)
    }

    /**
     * 確認訂單清單裡使用無卡付款的訂單獲利
     *
     * @param screen 顯示著訂單清單的畫面
     * @param profit 新台幣金額
     */
    private fun assertOrderProfit(screen: ScreenDriver, profit: String) {
        val tag = BLTestTags.order(SeedFixtures.Orders.PAYMENT_METHOD_CORRECTION)
        val profitText = formatTwd(profit, screen.locale, AmountSign.ALWAYS)
        val showsProfit = SemanticsMatcher("狀態以 $profitText 結尾") {
            it.config.getOrNull(SemanticsProperties.StateDescription)?.endsWith(profitText) == true
        }
        screen.scrollListToTag(tag)
        composeRule.onNode(hasTestTag(tag)).assert(showsProfit)
    }
}
