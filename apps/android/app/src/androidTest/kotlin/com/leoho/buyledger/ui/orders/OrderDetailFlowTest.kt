package com.leoho.buyledger.ui.orders

import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.text.TextLayoutResult
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.debugsupport.LedgerWriteTarget
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditIntent
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditPhase
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditSeed
import com.leoho.buyledger.testing.LedgerFaults
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.ScriptedWriteFault
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.TestGate
import com.leoho.buyledger.testing.isTruncated
import com.leoho.buyledger.testing.openOrder
import com.leoho.buyledger.ui.components.BLTestTags
import com.leoho.buyledger.ui.components.titleId
import com.leoho.buyledger.ui.format.AmountSign
import com.leoho.buyledger.ui.format.formatTwd
import com.leoho.buyledger.ui.navigation.AppScreenKey
import kotlinx.coroutines.runBlocking
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotEquals
import kotlin.test.assertTrue

/** 測試訂單詳情：從清單開啟與返回、摘要的金額、從更多選單編輯與合併、更新狀態與刪除、在別處合併或刪除，以及切換語言 */
class OrderDetailFlowTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "OrderDetailFlowTest")

    // spectra-scenario: android-app / Opening an order from the list
    /** 驗證點選清單的訂單後顯示這位客戶與這筆訂單的收款，按返回鍵回到清單 */
    @Test
    fun open_點選訂單_顯示該筆的客戶與營收而且可以返回清單() {
        // Given
        val screen = app.launch(SeedProfile.FULL_ORDERS)

        // When
        screen.openOrder(MIKA_ORDER)

        // Then
        screen.waitForText("Mika 周")
        assertTrue(screen.isShown(formatTwd("4980", screen.locale)), "畫面上的文字：${screen.texts}")
        assertEquals(AppScreenKey.OrderDetail(MIKA_ORDER), screen.topScreen)
        screen.clickDescription(screen.string(R.string.action_back))
        screen.waitForOrderCount(8)
        assertEquals(AppScreenKey.OrderList, screen.topScreen)
    }

    // spectra-scenario: android-app / Going back inside a tab
    /** 驗證以系統的返回操作離開詳情後回到清單，App 仍開著 */
    @Test
    fun goBack_顯示訂單詳情_回到清單() {
        // Given
        val screen = app.launch(SeedProfile.FULL_ORDERS)
        screen.openOrder(MIKA_ORDER)

        // When
        screen.goBack()

        // Then
        screen.waitForOrderCount(8)
        assertEquals(AppScreenKey.OrderList, screen.topScreen)
    }

    /** 驗證標題是客戶名稱，更新狀態與更多兩個選單都有內容 */
    @Test
    fun open_訂單詳情_標題是客戶而且有狀態與更多選單() {
        // Given
        val screen = app.launch(SeedProfile.MERGE_CANDIDATES)

        // When
        screen.openOrder(SeedFixtures.Orders.MERGE_PRIMARY)
        screen.waitForText("林書宇")

        // Then
        screen.clickDescription(screen.string(R.string.orders_detail_label_update_status))
        screen.waitForText(OrderStatus.PURCHASED.titleId)
        screen.goBack()
        screen.waitUntilGone(screen.string(OrderStatus.PURCHASED.titleId))
        openMoreMenu(screen)
        assertTrue(screen.isShown(screen.string(R.string.orders_detail_label_merge_orders)))
        assertTrue(screen.isShown(screen.string(R.string.common_action_button_edit)))
        assertTrue(screen.isShown(screen.string(R.string.common_action_button_delete)))
    }

    /** 驗證摘要的總收款、總成本與獲利和帳本的內容相同 */
    @Test
    fun open_完整資料的訂單_摘要顯示營收成本與獲利() {
        // Given
        val screen = app.launch(SeedProfile.FULL_ORDERS)

        // When
        screen.openOrder(SeedFixtures.Orders.FULL_LATEST)
        screen.waitForText("林書宇")

        // Then
        val locale = screen.locale
        listOf(
            R.string.orders_detail_label_total_payment to formatTwd("11800", locale),
            R.string.orders_detail_label_total_cost to formatTwd("9425", locale),
            R.string.orders_detail_label_profit to formatTwd("2375", locale, AmountSign.ALWAYS),
        ).forEach { (labelId, amount) ->
            val label = screen.string(labelId)
            // 名稱與金額是同一個朗讀元素；總成本在成本拆解的圖上也會出現一次
            val nodes = composeRule.onAllNodes(hasText(label) and hasText(amount)).fetchSemanticsNodes()
            assertTrue(nodes.isNotEmpty(), "$label 不是 $amount，畫面上的文字：${screen.texts}")
        }
    }

    // spectra-scenario: order-financial-formula / Zero revenue shows no margin figure
    /** 驗證沒有收款的訂單，詳情的毛利率顯示沒有數值的「—」而不是 0% */
    @Test
    fun open_沒有收款的訂單_毛利率沒有數值() {
        // Given
        val screen = app.launch(SeedProfile.FULL_ORDERS)

        // When
        screen.openOrder(UNPAID_ORDER)
        screen.waitForText("Joyce 黃")

        // Then
        // 名稱與數值是同一個朗讀元素
        composeRule.onNode(hasText(screen.string(R.string.orders_detail_label_gross_margin))).assert(hasText("—"))
    }

    // spectra-scenario: android-app / Font scale 200 percent
    /** 驗證系統字級放大到兩倍時，摘要的金額與狀態都沒有被截斷 */
    @Test
    fun layout_字級兩倍_金額與狀態沒有被截斷() {
        // Given
        val screen = app.launch(SeedProfile.FULL_ORDERS)
        screen.openOrder(SeedFixtures.Orders.FULL_LATEST)

        // When
        screen.setFontScale(2f)
        screen.waitForText("林書宇")

        // Then
        val locale = screen.locale
        listOf(
            screen.string(OrderStatus.SHIPPING.titleId),
            formatTwd("2375", locale, AmountSign.ALWAYS),
            formatTwd("11800", locale),
        ).forEach { text ->
            val node = composeRule.onNodeWithText(text, useUnmergedTree = true).performScrollTo().assertIsDisplayed()
            assertFalse(textLayout(node).isTruncated, "$text 被截斷")
        }
    }

    // spectra-scenario: sheet-dismissal-safeguard / Cancel without changes dismisses directly
    /** 驗證從更多選單選編輯會開啟這筆訂單的表單，沒有修改就取消時直接回到同一筆詳情，總收款不變 */
    @Test
    fun edit_從更多選單開啟後取消_回到同一筆訂單而且總收款不變() {
        // Given
        val orderId = SeedFixtures.Orders.MERGE_PRIMARY
        val screen = app.launch(SeedProfile.MERGE_CANDIDATES)
        screen.openOrder(orderId)
        openMoreMenu(screen)

        // When
        screen.click(screen.string(R.string.common_action_button_edit))
        screen.waitForDescription(screen.customerNameLabel)
        val customerName = screen.fieldText(screen.customerNameLabel)
        val chargedAmount = screen.fieldText(screen.chargedAmountLabel)
        screen.cancelForm()

        // Then
        screen.waitUntilFormClosed()
        assertEquals("林書宇", customerName)
        // 其他候選訂單是同一位客戶，要以實付分辨
        assertEquals("1200", chargedAmount)
        assertShowsPrimaryOrder(screen)
    }

    // spectra-scenario: order-merge / Entry from the order detail page
    /** 驗證從更多選單選合併訂單會以這筆訂單開啟候選清單，取消後回到同一筆詳情，總收款不變 */
    @Test
    fun merge_從更多選單開啟後取消_回到同一筆訂單而且總收款不變() {
        // Given
        val orderId = SeedFixtures.Orders.MERGE_PRIMARY
        val screen = app.launch(SeedProfile.MERGE_CANDIDATES)
        screen.openOrder(orderId)
        openMoreMenu(screen)

        // When
        screen.click(screen.string(R.string.orders_detail_label_merge_orders))
        screen.waitForTag(BLTestTags.order(SeedFixtures.Orders.MERGE_CANDIDATES.first()))
        val mergeScreen = screen.topScreen
        val isPrimaryListed = screen.isTagged(BLTestTags.order(orderId))
        screen.cancelForm()

        // Then
        screen.waitUntilGone(screen.string(R.string.orders_detail_label_merge_orders))
        assertEquals(AppScreenKey.OrderMerge(orderId), mergeScreen)
        assertFalse(isPrimaryListed, "候選清單列出來源訂單")
        assertShowsPrimaryOrder(screen)
    }

    /** 驗證更新狀態之後，詳情與清單都顯示新的狀態 */
    @Test
    fun updateStatus_選已下單_詳情與清單都是新狀態() {
        // Given
        val orderId = SeedFixtures.Orders.MERGE_PRIMARY
        val screen = app.launch(SeedProfile.MERGE_CANDIDATES)
        screen.openOrder(orderId)
        screen.waitForText(OrderStatus.CONFIRMED.titleId)

        // When
        screen.clickDescription(screen.string(R.string.orders_detail_label_update_status))
        screen.click(screen.string(OrderStatus.PURCHASED.titleId))

        // Then
        screen.waitUntilGone(screen.string(OrderStatus.CONFIRMED.titleId))
        screen.waitForText(OrderStatus.PURCHASED.titleId)
        screen.waitForOrderList { list -> list.rows.single { it.id == orderId }.status == OrderStatus.PURCHASED }
    }

    // spectra-scenario: order-write-ordering / Changing the status of an order that was merged in another window
    /** 驗證更新狀態的寫入開始之前訂單在別處合併時說明沒有儲存，訂單仍是已合併，合併出的新訂單也還在 */
    @Test
    fun updateStatus_訂單剛在別處合併_說明原因而且保留合併的結果() {
        // Given
        val primaryId = SeedFixtures.Orders.MERGE_PRIMARY
        val secondaryId = SeedFixtures.Orders.MERGE_CANDIDATES.first()
        val gate = TestGate().apply { hold() }
        val fault = ScriptedWriteFault(LedgerWriteTarget.ORDER_STATUS_UPDATE, times = 0, gate = gate)
        val screen = app.launch(SeedProfile.MERGE_CANDIDATES, faults = LedgerFaults(write = fault))
        screen.openOrder(primaryId)
        screen.waitForText(OrderStatus.CONFIRMED.titleId)
        screen.clickDescription(screen.string(R.string.orders_detail_label_update_status))
        screen.click(screen.string(OrderStatus.PURCHASED.titleId))
        screen.waitUntil { gate.waitingCount == 1 }
        mergeElsewhere(screen, primaryId, secondaryId)

        // When
        gate.release()

        // Then
        val notice = screen.string(R.string.orders_general_message_order_changed_elsewhere)
        screen.waitForText(notice)
        screen.click(screen.string(R.string.orders_merge_label_ok))
        screen.waitUntilGone(notice)
        assertEquals(AppScreenKey.OrderDetail(primaryId), screen.topScreen)
        assertTrue(screen.isShown(screen.string(OrderStatus.MERGED.titleId)), "畫面上的文字：${screen.texts}")
        assertFalse(screen.isShown(screen.string(OrderStatus.PURCHASED.titleId)), "詳情顯示沒有儲存的狀態")
        val rows = screen.readOrderRows(app.process)
        val sources = rows.filter { it.id == primaryId || it.id == secondaryId }
        assertEquals(listOf(OrderStatus.MERGED, OrderStatus.MERGED), sources.map { it.status })
        val result = rows.single { it.id !in SeedFixtures.Orders.MERGE_CANDIDATES + primaryId }
        screen.goBack()
        screen.scrollListToTag(BLTestTags.order(result.id))
    }

    /** 驗證在刪除的確認選擇取消後留在原本的訂單，訂單沒有刪除 */
    @Test
    fun cancelDelete_刪除確認選取消_留在原訂單() {
        // Given
        val orderId = SeedFixtures.Orders.MERGE_PRIMARY
        val screen = app.launch(SeedProfile.MERGE_CANDIDATES)
        screen.openOrder(orderId)
        askToDelete(screen)

        // When
        screen.click(screen.string(R.string.common_action_cancel))

        // Then
        screen.waitUntilGone(deletionMessage(screen))
        assertEquals(AppScreenKey.OrderDetail(orderId), screen.topScreen)
        assertTrue(runBlocking { app.process.hasOrder(orderId) })
    }

    // spectra-scenario: navigation-path-integrity / Deletion invalidates the destination without replacement
    /** 驗證確認刪除之後回到清單，清單與帳本都沒有這筆訂單，也沒有開啟另一筆 */
    @Test
    fun confirmDelete_刪除成功_回到清單而且沒有這筆訂單() {
        // Given
        val orderId = SeedFixtures.Orders.MERGE_PRIMARY
        val screen = app.launch(SeedProfile.MERGE_CANDIDATES)
        screen.openOrder(orderId)
        askToDelete(screen)

        // When
        screen.click(screen.string(R.string.common_action_button_delete))

        // Then
        screen.waitForOrderCount(2)
        assertEquals(AppScreenKey.OrderList, screen.topScreen)
        assertFalse(runBlocking { app.process.hasOrder(orderId) })
    }

    /** 驗證刪除寫入失敗時說明原因並留在詳情，之後可以再刪除一次 */
    @Test
    fun confirmDelete_寫入失敗_留在詳情而且可以再刪除() {
        // Given
        val orderId = SeedFixtures.Orders.MERGE_PRIMARY
        val faults = LedgerFaults(write = ScriptedWriteFault(LedgerWriteTarget.ORDER_REMOVAL, times = 1))
        val screen = app.launch(SeedProfile.MERGE_CANDIDATES, faults = faults)
        screen.openOrder(orderId)
        askToDelete(screen)

        // When
        screen.click(screen.string(R.string.common_action_button_delete))

        // Then
        val failure = screen.string(R.string.orders_general_message_order_deletion_failed)
        screen.waitForText(failure)
        assertEquals(AppScreenKey.OrderDetail(orderId), screen.topScreen)
        screen.click(screen.string(R.string.orders_merge_label_ok))
        screen.waitUntilGone(failure)
        askToDelete(screen)
        screen.click(screen.string(R.string.common_action_button_delete))
        screen.waitForOrderCount(2)
    }

    /** 驗證訂單在別處刪除後詳情自行關閉，回到清單 */
    @Test
    fun deleteElsewhere_正在看這筆訂單_關閉詳情並回到清單() {
        // Given
        val orderId = SeedFixtures.Orders.MERGE_PRIMARY
        val screen = app.launch(SeedProfile.MERGE_CANDIDATES)
        screen.openOrder(orderId)
        screen.waitForText("林書宇")

        // When
        screen.deleteOrderElsewhere(app.process, orderId)

        // Then
        screen.waitForOrderCount(2)
        assertEquals(AppScreenKey.OrderList, screen.topScreen)
    }

    /** 驗證旋轉之後仍顯示同一筆訂單 */
    @Test
    fun rotate_顯示訂單詳情_仍是同一筆訂單() {
        // Given
        val screen = app.launch(SeedProfile.FULL_ORDERS)
        screen.openOrder(MIKA_ORDER)
        screen.waitForText("Mika 周")

        // When
        screen.rotate()

        // Then
        screen.waitForText("Mika 周")
        composeRule.onNode(hasText(formatTwd("4980", screen.locale))).performScrollTo().assertIsDisplayed()
        assertEquals(AppScreenKey.OrderDetail(MIKA_ORDER), screen.topScreen)
    }

    // spectra-scenario: android-app / Changing the language while a detail is open
    /** 驗證開著訂單詳情時把 App 語言從正體中文改成英文，仍是同一筆訂單並以英文顯示，返回後是清單 */
    @Test
    fun setAppLanguage_顯示訂單詳情_以英文顯示同一筆而且返回清單() {
        // Given
        val screen = app.launch(SeedProfile.FULL_ORDERS)
        screen.setAppLanguage("zh-Hant-TW")
        screen.openOrder(MIKA_ORDER)
        val chineseLabel = screen.string(R.string.orders_detail_label_total_payment)
        screen.waitForText(chineseLabel)

        // When
        screen.setAppLanguage("en")

        // Then
        val englishLabel = screen.string(R.string.orders_detail_label_total_payment)
        screen.waitForText(englishLabel)
        assertNotEquals(chineseLabel, englishLabel)
        assertFalse(screen.isShown(chineseLabel), "詳情仍有正體中文")
        assertTrue(screen.isShown("Mika 周"), "畫面上的文字：${screen.texts}")
        assertEquals(AppScreenKey.OrderDetail(MIKA_ORDER), screen.topScreen)
        screen.goBack()
        screen.waitForOrderCount(8)
        assertEquals(AppScreenKey.OrderList, screen.topScreen)
    }

    /**
     * 確認畫面顯示 `MERGE_PRIMARY` 的詳情，總收款仍是 1,200
     *
     * @param screen 剛關閉表單或合併流程的畫面
     */
    private fun assertShowsPrimaryOrder(screen: ScreenDriver) {
        val label = screen.string(R.string.orders_detail_label_total_payment)
        screen.waitForText(label)
        assertEquals(AppScreenKey.OrderDetail(SeedFixtures.Orders.MERGE_PRIMARY), screen.topScreen)
        composeRule
            .onNode(hasText(label) and hasText(formatTwd("1200", screen.locale)))
            .assertExists("總收款不是 1,200，畫面上的文字：${screen.texts}")
    }

    /**
     * 在別處合併兩筆訂單，不經過畫面
     *
     * @param screen 開著正式 App 的畫面
     * @param primaryId 主訂單編號
     * @param secondaryId 副訂單編號，要能併入主訂單
     */
    private fun mergeElsewhere(
        screen: ScreenDriver,
        primaryId: String,
        secondaryId: String,
    ) {
        val seed = OrderEditSeed.Merge(primaryId, secondaryId, keptPhotoHashes = emptyList())
        val store = screen.onMain {
            app.process.dependencies.environment
                .makeOrderEditStore(seed)
        }
        screen.waitUntil { store.state.value.content.phase == OrderEditPhase.Editing }
        screen.onMain { store.send(OrderEditIntent.SaveTapped) }
        screen.waitUntil { store.state.value.content.phase == OrderEditPhase.Saved }
        screen.onMain { store.close() }
    }

    /**
     * 從更多選單選擇刪除，等到確認框出現
     *
     * @param screen 顯示著林書宇的訂單詳情的畫面
     */
    private fun askToDelete(screen: ScreenDriver) {
        openMoreMenu(screen)
        screen.click(screen.string(R.string.common_action_button_delete))
        screen.waitForText(deletionMessage(screen))
    }

    /**
     * 展開詳情的更多選單
     *
     * @param screen 顯示著訂單詳情的畫面
     */
    private fun openMoreMenu(screen: ScreenDriver) {
        val label = screen.string(R.string.orders_detail_label_more_actions)
        screen.waitForDescription(label)
        screen.clickDescription(label)
        screen.waitForText(R.string.common_action_button_edit)
    }

    /**
     * 刪除林書宇的訂單時的說明
     *
     * @param screen 讀取字串的畫面
     * @return 確認框的內容
     */
    private fun deletionMessage(screen: ScreenDriver): String =
        screen.string(R.string.orders_detail_message_delete_cannot_be_undone, "林書宇")

    /**
     * 讀取一段文字實際的排版
     *
     * @param node 顯示文字的元素
     * @return 排版的結果，包含有沒有超出範圍
     */
    private fun textLayout(node: SemanticsNodeInteraction): TextLayoutResult {
        val results = mutableListOf<TextLayoutResult>()
        node.performSemanticsAction(SemanticsActions.GetTextLayoutResult) { read -> assertTrue(read(results)) }
        return results.single()
    }

    /** 測試共用的訂單 */
    private companion object {

        /** `FULL_ORDERS` 裡 Mika 周 收款 4,980 元的訂單 */
        const val MIKA_ORDER = "BL-2604-017"

        /** `FULL_ORDERS` 客戶實付是 0 的訂單：Joyce 黃、詢價中 */
        const val UNPAID_ORDER = "BL-2604-015"
    }
}
