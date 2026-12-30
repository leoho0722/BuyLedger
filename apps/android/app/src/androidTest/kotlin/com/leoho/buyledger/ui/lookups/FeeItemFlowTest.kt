package com.leoho.buyledger.ui.lookups

import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsOn
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasAnyDescendant
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.isToggleable
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithText
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.debugsupport.LedgerWriteTarget
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.testing.LedgerFaults
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.ScriptedWriteFault
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.openFeeItems
import com.leoho.buyledger.ui.format.formatPercent
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試費用項目的新增、編輯、同名合併與刪除；帳本有 4 個費用項目 */
class FeeItemFlowTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "FeeItemFlowTest")

    /** 名稱欄位朗讀的名稱 */
    private val ScreenDriver.nameLabel: String
        get() = string(R.string.orders_edit_label_fee_item_name)

    /** 預設值欄位朗讀的名稱 */
    private val ScreenDriver.valueLabel: String
        get() = string(R.string.orders_lookup_label_fee_item_default_value)

    /** 新增表單的標題 */
    private val ScreenDriver.newFormTitle: String
        get() = string(R.string.orders_edit_label_add_fee_item)

    /** 編輯表單的標題 */
    private val ScreenDriver.editFormTitle: String
        get() = string(R.string.orders_lookup_label_edit_fee_item)

    // spectra-scenario: lookup-management / Add a fee item
    /** 驗證新增比例的費用項目後，清單顯示算法與百分比，筆數加一 */
    @Test
    fun save_新增比例費用_清單顯示算法與數值() {
        // Given
        val screen = launch()
        screen.openAddForm(R.string.orders_edit_label_add_fee_item)
        chooseRate(screen)
        screen.replaceText(screen.valueLabel, "30")
        screen.type(screen.nameLabel, "代付運費")

        // When
        submitNewItem(screen)

        // Then
        composeRule.waitForRow("代付運費", screen.rateSubtitle("0.3"))
        assertTrue(screen.isShown(screen.itemCountTitle(5)), "筆數沒有增加：${screen.texts}")
    }

    /** 驗證重新開啟剛新增的項目時，名稱、固定金額與自動帶入都是儲存的設定 */
    @Test
    fun open_重新開啟剛新增的項目_帶出儲存的設定() {
        // Given
        val screen = launch()
        val appliesLabel = screen.string(R.string.orders_lookup_label_fee_item_applies_to_new_orders)
        screen.openAddForm(R.string.orders_edit_label_add_fee_item)
        screen.replaceText(screen.valueLabel, "30")
        screen.scrollAndClick(appliesLabel)
        screen.type(screen.nameLabel, "代付運費")
        submitNewItem(screen)

        // When
        screen.waitForText("代付運費")
        screen.editRow("代付運費")

        // Then
        assertEquals("代付運費", screen.fieldText(screen.nameLabel))
        assertEquals("30", screen.fieldText(screen.valueLabel))
        assertTrue(screen.isShown(screen.string(R.string.orders_lookup_label_calculation_fixed_amount)))
        composeRule.onNode(isToggleable() and hasText(appliesLabel)).assertIsOn()
    }

    // spectra-scenario: lookup-management / A rate with three percentage decimals
    /** 驗證比例輸入三位小數時存成兩位，重新開啟後沒有修改，取消直接關閉 */
    @Test
    fun open_比例輸入三位小數_重開顯示兩位而且直接關閉() {
        // Given
        val screen = launch()
        screen.openAddForm(R.string.orders_edit_label_add_fee_item)
        chooseRate(screen)
        screen.replaceText(screen.valueLabel, "3.666")
        screen.type(screen.nameLabel, "海外手續費")
        submitNewItem(screen)
        composeRule.waitForRow("海外手續費", screen.rateSubtitle("0.0367"))

        // When
        screen.editRow("海外手續費")
        val reopenedValue = screen.fieldText(screen.valueLabel)
        screen.cancelForm()

        // Then
        screen.waitUntilGone(screen.string(R.string.orders_lookup_label_edit_fee_item))
        assertEquals("3.67", reopenedValue)
        assertFalse(screen.isShown(screen.string(R.string.orders_list_label_discard_changes)))
    }

    // spectra-scenario: lookup-management / Invalid values keep the editor open
    /** 驗證比例超過 100% 時沒有儲存，表單保持開啟並說明可以輸入的範圍 */
    @Test
    fun save_比例超出範圍_表單保持開啟並說明範圍() {
        // Given
        val screen = launch()
        screen.openAddForm(R.string.orders_edit_label_add_fee_item)
        chooseRate(screen)
        screen.replaceText(screen.valueLabel, "120")
        screen.type(screen.nameLabel, "跨境手續費")

        // When
        screen.click(screen.string(R.string.orders_list_button_add))

        // Then
        screen.waitForText(screen.string(R.string.orders_lookup_message_fee_item_rate_range, "0%", "100%"))
        assertTrue(screen.isShown(screen.newFormTitle), "表單關閉了")
        assertEquals("跨境手續費", screen.fieldText(screen.nameLabel))
    }

    // spectra-scenario: shared-presentation-store / The save of a lookup form fails at a large text size
    /** 驗證系統字級兩倍而且寫入失敗時，表單自動捲到最下方的原因，輸入的內容還在 */
    @Test
    fun save_字級兩倍而且寫入失敗_捲到失敗的原因() {
        // Given
        val screen = launch(LedgerFaults(write = ScriptedWriteFault(LedgerWriteTarget.OTHER_LOOKUP)))
        val message = screen.string(R.string.orders_lookup_message_item_addition_failed)
        screen.setFontScale(2f)
        // 橫向的高度在每種裝置上都放不下整張表單
        screen.rotate()
        screen.waitForText(screen.itemCountTitle(4))
        screen.openAddForm(R.string.orders_edit_label_add_fee_item)
        screen.type(screen.nameLabel, "代付運費")
        // 先收起鍵盤，表單的高度之後才不會改變
        screen.finishTyping(screen.nameLabel)
        val (initialOffset, initialMaximum) = readFormScroll(screen)

        // When
        screen.click(screen.string(R.string.orders_list_button_add))
        screen.waitForText(message)
        composeRule.waitForIdle()

        // Then
        composeRule.onNodeWithText(message).assertIsDisplayed()
        assertTrue(initialMaximum > 0f, "表單放得下，不需要捲動")
        assertTrue(readFormScroll(screen).first > initialOffset, "表單沒有往下捲")
        assertEquals("代付運費", screen.fieldText(screen.nameLabel))
    }

    // spectra-scenario: lookup-management / A referenced fee item keeps its calculation
    /** 驗證被訂單來源使用的費用項目不能改變算法，並列出使用它的來源 */
    @Test
    fun save_使用中的項目改變算法_表單保持開啟並列出訂單來源() {
        // Given
        val screen = launch()
        screen.editRow(SeedFixtures.Lookups.PLATFORM_FEE)
        composeRule.chooseInMenuRow(
            label = screen.string(R.string.orders_lookup_label_fee_item_calculation),
            option = screen.string(R.string.orders_lookup_label_calculation_fixed_amount),
        )

        // When
        screen.click(screen.string(R.string.orders_edit_button_save))

        // Then
        screen.waitForText(
            screen.string(R.string.orders_lookup_message_fee_item_calculation_locked, SeedFixtures.Lookups.SHOPEE),
        )
        screen.discardForm(screen.editFormTitle)
        composeRule.waitForRow(SeedFixtures.Lookups.PLATFORM_FEE, screen.rateSubtitle("0"))
    }

    /** 驗證改成已經有的名稱時只出現一個確認框，可以保留既有設定、改用新設定或取消 */
    @Test
    fun save_改名撞名_只出現一個確認框與三個動作() {
        // When
        val screen = launch()
        requestMerge(screen)

        // Then
        val notice = screen.string(R.string.orders_lookup_message_fee_item_merge_notice)
        val isInDialog = hasAnyAncestor(isDialog() and hasAnyDescendant(hasText(notice)))
        composeRule.onAllNodes(hasText(notice)).assertCountEquals(1)
        composeRule.onAllNodes(hasClickAction() and isInDialog).assertCountEquals(3)
        listOf(
            R.string.orders_lookup_label_merge_keep_existing,
            R.string.orders_lookup_label_merge_use_edited,
            R.string.common_action_cancel,
        ).forEach {
            composeRule.onAllNodes(hasText(screen.string(it)) and hasClickAction() and isInDialog).assertCountEquals(1)
        }
    }

    // spectra-scenario: lookup-management / Declining the merge changes nothing
    /** 驗證取消合併後表單保留輸入，捨棄之後兩個項目都還在 */
    @Test
    fun save_撞名確認選取消_表單與兩筆項目都保留() {
        // Given
        val screen = launch()
        requestMerge(screen)

        // When
        screen.click(screen.string(R.string.common_action_cancel))
        screen.waitUntilGone(screen.string(R.string.orders_lookup_message_fee_item_merge_notice))
        val nameAfterCancel = screen.fieldText(screen.nameLabel)
        screen.discardForm(screen.editFormTitle)

        // Then
        assertEquals(SeedFixtures.Lookups.PLATFORM_FEE, nameAfterCancel)
        composeRule.waitForRow(SeedFixtures.Lookups.PLATFORM_FEE, screen.rateSubtitle("0"))
        composeRule.waitForRow(SeedFixtures.Lookups.PAYMENT_FEE, screen.rateSubtitle("0"))
        assertTrue(screen.isShown(screen.itemCountTitle(4)))
    }

    /** 驗證合併並保留既有設定後只剩一個項目，預設值沒有改變 */
    @Test
    fun merge_保留既有設定_只剩一筆而且預設值不變() {
        // Given
        val screen = launch()
        requestMerge(screen, value = "5")

        // When
        screen.click(screen.string(R.string.orders_lookup_label_merge_keep_existing))

        // Then
        assertMerged(screen, ratio = "0")
    }

    /** 驗證合併並改用新設定後只剩一個項目，預設值是輸入的值 */
    @Test
    fun merge_改用新設定_只剩一筆而且採用輸入的值() {
        // Given
        val screen = launch()
        requestMerge(screen, value = "5")

        // When
        screen.click(screen.string(R.string.orders_lookup_label_merge_use_edited))

        // Then
        assertMerged(screen, ratio = "0.05")
    }

    /** 驗證改了預設值之後，下滑不關閉也不詢問，返回鍵會先詢問，選擇繼續編輯後輸入還在 */
    @Test
    fun goBack_有修改_詢問後可以繼續編輯() {
        // Given
        val screen = launch()
        val question = screen.string(R.string.orders_lookup_message_item_has_unsaved)
        screen.editRow(SeedFixtures.Lookups.PAYMENT_FEE)
        screen.replaceText(screen.valueLabel, "5")
        screen.finishTyping(screen.valueLabel)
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
        assertEquals("5", screen.fieldText(screen.valueLabel))
    }

    // spectra-scenario: lookup-management / Delete a lookup item
    /** 驗證確認刪除沒有被引用的費用項目後，清單移除它而且筆數減一 */
    @Test
    fun confirmDelete_沒有被引用的費用項目_清單移除而且筆數減少() {
        // Given
        val screen = launch()

        // When
        screen.deleteRow(SeedFixtures.Lookups.PACKAGING_FEE)

        // Then
        screen.waitUntilGone(SeedFixtures.Lookups.PACKAGING_FEE)
        screen.waitForText(screen.itemCountTitle(3))
    }

    /**
     * 開啟 App 的費用項目管理
     *
     * @param faults 帳本的讀取與寫入要發生的失敗
     * @return 已經列出費用項目的畫面，測試結束時關閉
     */
    private fun launch(faults: LedgerFaults = LedgerFaults()): ScreenDriver {
        val screen = app.launch(SeedProfile.LOOKUPS_ONLY, faults = faults)
        screen.openFeeItems()
        screen.waitForText(screen.itemCountTitle(4))
        return screen
    }

    /**
     * 等捲動停止，再讀取表單捲動的位置；表單隨內容變高時位置不會改變
     *
     * @param screen 顯示著費用項目表單的畫面
     * @return 目前的位置，以及最多可以捲動的距離
     */
    private fun readFormScroll(screen: ScreenDriver): Pair<Float, Float> {
        composeRule.waitForIdle()
        val isForm = SemanticsMatcher.keyIsDefined(SemanticsProperties.VerticalScrollAxisRange) and
            hasAnyDescendant(hasSetTextAction() and hasContentDescription(screen.nameLabel))
        val range = composeRule.onNode(isForm).fetchSemanticsNode().config[SemanticsProperties.VerticalScrollAxisRange]
        return range.value() to range.maxValue()
    }

    /**
     * 把算法改成比例
     *
     * @param screen 開著新增表單的畫面
     */
    private fun chooseRate(screen: ScreenDriver) {
        composeRule.chooseInMenuRow(
            label = screen.string(R.string.orders_lookup_label_fee_item_calculation),
            option = screen.string(R.string.orders_lookup_label_calculation_rate),
        )
    }

    /**
     * 送出新增表單並等到它關閉
     *
     * @param screen 開著新增表單的畫面
     */
    private fun submitNewItem(screen: ScreenDriver) {
        screen.click(screen.string(R.string.orders_list_button_add))
        screen.waitUntilGone(screen.newFormTitle)
    }

    /**
     * 把金流手續費改名為平台手續費並儲存，等到合併的確認出現
     *
     * @param screen 顯示著費用項目清單的畫面
     * @param value 同時改成的預設值；不改時為 `null`
     */
    private fun requestMerge(screen: ScreenDriver, value: String? = null) {
        screen.editRow(SeedFixtures.Lookups.PAYMENT_FEE)
        if (value != null) screen.replaceText(screen.valueLabel, value)
        screen.replaceText(screen.nameLabel, SeedFixtures.Lookups.PLATFORM_FEE)
        screen.click(screen.string(R.string.orders_edit_button_save))
        screen.waitForText(R.string.orders_lookup_message_fee_item_merge_notice)
    }

    /**
     * 確認表單關閉，而且金流手續費已經併入平台手續費
     *
     * @param screen 剛選了合併方式的畫面
     * @param ratio 合併後的預設值
     */
    private fun assertMerged(screen: ScreenDriver, ratio: String) {
        screen.waitUntilGone(screen.editFormTitle)
        screen.waitUntilGone(SeedFixtures.Lookups.PAYMENT_FEE)
        composeRule.waitForRow(SeedFixtures.Lookups.PLATFORM_FEE, screen.rateSubtitle(ratio))
        assertTrue(screen.isShown(screen.itemCountTitle(3)))
    }

    /**
     * 比例的費用項目在清單的補充
     *
     * @receiver 開著正式 App 的畫面
     * @param ratio 比值，例如 `0.05`
     * @return 畫面會朗讀的文字
     */
    private fun ScreenDriver.rateSubtitle(ratio: String): String =
        string(R.string.orders_lookup_label_fee_item_rate_subtitle, formatPercent(ratio, fractionDigits = 0..2))
}
