package com.leoho.buyledger.ui.orders

import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotSelected
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.getUnclippedBoundsInRoot
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasScrollToNodeAction
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.longClick
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performTouchInput
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.openCustomers
import com.leoho.buyledger.testing.openOrders
import com.leoho.buyledger.ui.app.coordinator
import com.leoho.buyledger.ui.components.BLTestTags
import com.leoho.buyledger.ui.components.titleId
import com.leoho.buyledger.ui.format.formatTwd
import com.leoho.buyledger.ui.navigation.AppScreenKey
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing
import kotlinx.coroutines.runBlocking
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** 測試訂單清單：內容與分組、空狀態、搜尋、狀態篩選、長按選單，以及旋轉與放大字級 */
class OrderListFlowTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "OrderListFlowTest")

    /** 驗證沒有任何訂單時說明沒有符合的訂單，並建議調整條件 */
    @Test
    fun launch_沒有訂單_顯示空狀態() {
        // Given
        val screen = app.launch(SeedProfile.EMPTY)

        // When
        screen.openOrders()

        // Then
        screen.waitForText(R.string.orders_list_label_no_matching_orders)
        assertTrue(screen.isShown(screen.string(R.string.orders_list_message_try_changing_search)))
        assertTrue(screen.isDescribed(screen.orderCountText(0)))
    }

    // spectra-scenario: interface-consistency / Order list empty state is centered
    /** 驗證沒有訂單時空狀態在篩選下方看得到的範圍中間，篩選仍看得到 */
    @Test
    fun emptyState_沒有訂單_在篩選下方置中() {
        // Given
        val screen = app.launch(SeedProfile.EMPTY)

        // When
        screen.openOrders()
        screen.waitForText(R.string.orders_list_label_no_matching_orders)

        // Then
        val entry = composeRule.onNode(hasText(screen.filterEntryText()) and hasClickAction())
        entry.assertIsDisplayed()
        assertEmptyStateCentered(screen, controlsBottomButton = entry)
    }

    /** 驗證字級兩倍、橫向放不下空狀態時，捲動後標題與說明都完整顯示 */
    @Test
    fun emptyState_字級兩倍的橫向_可以捲動到完整的說明() {
        // Given
        val screen = app.launch(SeedProfile.EMPTY)
        screen.openOrders()
        screen.waitForText(R.string.orders_list_label_no_matching_orders)

        // When
        screen.setFontScale(2f)
        screen.rotate()
        screen.waitForText(screen.filterEntryText())

        // Then
        screen.assertNotTruncated(screen.string(R.string.orders_list_label_no_matching_orders))
        screen.assertNotTruncated(screen.string(R.string.orders_list_message_try_changing_search))
    }

    /** 驗證帳本的三筆訂單都列在清單 */
    @Test
    fun launch_三筆訂單_清單列出三筆() {
        // Given
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)

        // When
        screen.openOrders()

        // Then
        screen.waitForOrderCount(3)
        listOf(
            SeedFixtures.Orders.MINIMAL_TODAY,
            SeedFixtures.Orders.MINIMAL_YESTERDAY,
            SeedFixtures.Orders.MINIMAL_LAST_WEEK,
        ).forEach { screen.scrollListToTag(BLTestTags.order(it)) }
    }

    /** 驗證還沒有任何篩選時，狀態選取的是全部，清單列出每一筆訂單 */
    @Test
    fun launch_沒有篩選_狀態選取全部() {
        // Given
        val screen = app.launch(SeedProfile.CATEGORY_FILTER)

        // When
        screen.openOrders()

        // Then
        screen.waitForOrderCount(10)
        allStatusesFilter(screen).assertIsSelected()
    }

    // spectra-scenario: android-app / Reading the order list with TalkBack
    /** 驗證一筆訂單是一個朗讀元素，包含客戶、狀態與金額 */
    @Test
    fun row_一筆訂單_一次朗讀客戶狀態與金額() {
        // Given
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)

        // When
        screen.openOrders()
        screen.scrollListToTag(BLTestTags.order(SeedFixtures.Orders.MINIMAL_TODAY))

        // Then
        val revenue = formatTwd("4200", screen.locale)
        orderRow(SeedFixtures.Orders.MINIMAL_TODAY)
            .assert(hasText("林書宇"))
            .assert(hasText(screen.string(OrderStatus.CONFIRMED.titleId)))
            .assert(
                SemanticsMatcher("朗讀的狀態包含 $revenue") {
                    revenue in it.config[SemanticsProperties.StateDescription]
                },
            )
    }

    /** 驗證今天與昨天的訂單各在自己的日期標題下方，較新的在上面 */
    @Test
    fun sections_今天與昨天的訂單_分在今天與昨天區段() {
        // Given
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)

        // When
        screen.openOrders()
        screen.waitForOrderCount(3)

        // Then
        val tops = listOf(
            screen.bounds(screen.string(R.string.common_date_today)).top,
            rowTop(SeedFixtures.Orders.MINIMAL_TODAY),
            screen.bounds(screen.string(R.string.common_date_yesterday)).top,
            rowTop(SeedFixtures.Orders.MINIMAL_YESTERDAY),
        )
        assertEquals(tops.sorted(), tops, "標題與訂單的順序不對")
    }

    /** 驗證輸入客戶名稱後，只列出這位客戶的訂單 */
    @Test
    fun search_輸入客戶名稱_只留下該客戶的訂單() {
        // Given
        val screen = app.launch(SeedProfile.FULL_ORDERS)
        screen.openOrders()
        screen.waitForOrderCount(8)

        // When
        screen.type(screen.orderSearchLabel, "Mika")

        // Then
        screen.waitForOrderCount(2)
        assertEquals(
            setOf("Mika 周"),
            screen.orderListState.rows
                .map { it.customerName }
                .toSet(),
        )
        assertFalse(screen.isShown("林書宇"))
    }

    // spectra-scenario: system-component-preference / Searching the order list on Android
    /** 驗證套了狀態篩選時按搜尋鍵收起鍵盤並保留文字與結果，清除文字後列出符合其餘篩選的訂單 */
    @Test
    fun search_按搜尋鍵再清除_保留結果而且清除後依其他篩選() {
        // Given
        val screen = app.launch(SeedProfile.FULL_ORDERS)
        screen.openOrders()
        screen.waitForOrderCount(8)
        composeRule.statusFilter(screen, OrderStatus.SHIPPING).performClick()
        screen.waitForOrderCount(2)
        screen.type(screen.orderSearchLabel, "Mika")
        screen.waitForOrderCount(1)

        // When
        screen.finishTyping(screen.orderSearchLabel)
        val isFocusedAfterSearch = screen.isFocused(screen.orderSearchLabel)
        val textAfterSearch = screen.fieldText(screen.orderSearchLabel)
        val ordersAfterSearch = readShownOrders(screen)
        screen.clickDescription(screen.string(R.string.orders_filter_button_clear_search))
        screen.waitForOrderCount(2)

        // Then
        assertFalse(isFocusedAfterSearch, "按搜尋鍵之後搜尋欄仍有焦點")
        assertEquals("Mika", textAfterSearch)
        assertEquals(listOf(MIKA_SHIPPING_ORDER), ordersAfterSearch)
        assertEquals("", screen.fieldText(screen.orderSearchLabel))
        assertEquals(listOf(OTHER_SHIPPING_ORDER, MIKA_SHIPPING_ORDER), readShownOrders(screen))
    }

    /** 驗證沒有訂單符合搜尋的文字時顯示空狀態，搜尋欄保有焦點與文字 */
    @Test
    fun search_沒有符合的訂單_顯示空狀態() {
        // Given
        val screen = app.launch(SeedProfile.FULL_ORDERS)
        screen.openOrders()

        // When
        screen.type(screen.orderSearchLabel, "沒有這位客戶")

        // Then
        screen.waitForText(R.string.orders_list_label_no_matching_orders)
        assertEquals("沒有這位客戶", screen.fieldText(screen.orderSearchLabel))
        assertTrue(screen.isFocused(screen.orderSearchLabel), "空狀態出現後搜尋欄失去焦點")
    }

    /** 驗證選擇已確認後只列出已確認的訂單，選取狀態由全部換到已確認 */
    @Test
    fun selectStatus_選已確認_只留下已確認的訂單() {
        // Given
        val screen = app.launch(SeedProfile.FULL_ORDERS)
        screen.openOrders()
        screen.waitForOrderCount(8)

        // When
        composeRule.statusFilter(screen, OrderStatus.CONFIRMED).performClick()

        // Then
        screen.waitForOrderCount(1)
        assertTrue(screen.isTagged(BLTestTags.order(ONLY_CONFIRMED_ORDER)))
        composeRule.statusFilter(screen, OrderStatus.CONFIRMED).assertIsSelected()
        allStatusesFilter(screen).assertIsNotSelected()
    }

    /** 驗證最後面的狀態捲動後看得到、在分頁列的上方，而且可以點選 */
    @Test
    fun selectStatus_捲到後面的狀態_可以點選而且不被分頁列遮住() {
        // Given
        val screen = app.launch(SeedProfile.FULL_ORDERS)
        screen.openOrders()
        screen.waitForOrderCount(8)

        // When
        val option = composeRule.statusFilter(screen, OrderStatus.MERGED).assertIsDisplayed()
        val optionBottom = option.fetchSemanticsNode().boundsInRoot.bottom
        option.performClick()

        // Then
        assertTrue(optionBottom <= tabBarTop(), "狀態被分頁列遮住")
        screen.waitForText(R.string.orders_list_label_no_matching_orders)
        composeRule.statusFilter(screen, OrderStatus.MERGED).assertIsSelected()
    }

    /** 驗證還沒點選訂單就旋轉時，仍停在清單，沒有開啟任何詳情 */
    @Test
    fun rotate_還沒點選訂單_停在清單而且不開啟詳情() {
        // Given
        val screen = app.launch(SeedProfile.FULL_ORDERS)
        screen.openOrders()
        screen.waitForOrderCount(8)

        // When
        screen.rotate()

        // Then
        screen.waitForOrderCount(8)
        assertFalse(screen.isDescribed(screen.string(R.string.action_back)))
        assertNull(screen.coordinator.orders.openDetailId)
    }

    // spectra-scenario: text-input-ergonomics / An outside value change replaces the field text
    /** 驗證從客戶名單換掉搜尋文字之後，再輸入的文字接在新的文字後面 */
    @Test
    fun search_文字由客戶取代後再輸入_接在新文字尾端() {
        // Given
        val customer = "Iris 楊"
        val screen = app.launch(SeedProfile.CUSTOMER_RANKING)
        screen.openOrders()
        screen.type(screen.orderSearchLabel, "林")
        screen.openCustomers()
        screen.scrollListTo(customer)
        screen.click(customer)
        screen.waitForOrderCount(1)
        assertEquals(customer, screen.fieldText(screen.orderSearchLabel))

        // When
        screen.type(screen.orderSearchLabel, "x")

        // Then
        assertEquals("${customer}x", screen.fieldText(screen.orderSearchLabel))
        screen.waitForText(R.string.orders_list_label_no_matching_orders)
    }

    /** 驗證橫向時看得到篩選的入口，也可以點選訂單開啟詳情 */
    @Test
    fun rotate_橫向_有可以點的訂單列與篩選入口() {
        // Given
        val screen = app.launch(SeedProfile.CAMPAIGNS_WITH_ORDERS)
        screen.openOrders()

        // When
        screen.rotate()
        screen.waitForOrderCount(8)

        // Then
        screen.scrollListTo(screen.filterEntryText())
        composeRule.onNode(hasText(screen.filterEntryText()) and hasClickAction()).assertIsDisplayed()
        screen.tapOrder(SeedFixtures.Orders.FULL_LATEST)
        screen.waitForDescription(screen.string(R.string.action_back))
    }

    /** 驗證系統字級放大到兩倍時，直向與橫向的搜尋、狀態與篩選入口都由上而下排列，沒有重疊 */
    @Test
    fun layout_字級兩倍_直向與橫向的篩選都不重疊() {
        // Given
        val screen = app.launch(SeedProfile.CATEGORY_FILTER)
        screen.openOrders()
        screen.waitForOrderCount(10)

        // When／Then
        screen.setFontScale(2f)
        screen.waitForText(screen.filterEntryText())
        assertControlsDoNotOverlap(screen, "直向")
        screen.rotate()
        screen.waitForText(screen.filterEntryText())
        assertControlsDoNotOverlap(screen, "橫向")
    }

    /** 驗證長按可以合併的訂單會展開合併與刪除，選擇合併後以這筆訂單開始合併 */
    @Test
    fun longPress_可以合併的訂單_選合併後開始合併() {
        // Given
        val screen = app.launch(SeedProfile.MERGE_CANDIDATES)
        screen.openOrders()
        openRowMenu(screen, SeedFixtures.Orders.MERGE_PRIMARY)
        assertTrue(screen.isShown(screen.string(R.string.orders_detail_label_delete_order)))

        // When
        screen.click(screen.string(R.string.orders_detail_label_merge_orders))

        // Then
        assertEquals(AppScreenKey.OrderMerge(SeedFixtures.Orders.MERGE_PRIMARY), screen.topScreen)
    }

    /** 驗證從長按選單刪除訂單要先確認，確認之後清單與帳本都沒有這筆訂單 */
    @Test
    fun longPress_選刪除並確認_清單與帳本都沒有這筆訂單() {
        // Given
        val orderId = SeedFixtures.Orders.MERGE_PRIMARY
        val screen = app.launch(SeedProfile.MERGE_CANDIDATES)
        screen.openOrders()
        openRowMenu(screen, orderId)
        screen.click(screen.string(R.string.orders_detail_label_delete_order))
        screen.waitForText(screen.string(R.string.orders_detail_message_delete_cannot_be_undone, "林書宇"))
        assertTrue(runBlocking { app.process.hasOrder(orderId) }, "還沒確認就刪除了")

        // When
        screen.click(screen.string(R.string.common_action_button_delete))

        // Then
        screen.waitForOrderCount(2)
        assertFalse(screen.isTagged(BLTestTags.order(orderId)))
        assertFalse(runBlocking { app.process.hasOrder(orderId) })
    }

    // spectra-scenario: ai-order-summary / Activate with AI summary disabled
    /** 驗證還沒啟用 AI 摘要時說明原因，選擇前往開啟後到設定 */
    @Test
    fun aiSummary_還沒啟用_說明原因並可以前往設定() {
        // Given
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)
        screen.openOrders()
        screen.waitForOrderCount(3)

        // When
        screen.clickDescription(screen.string(R.string.orders_detail_label_more_actions))
        screen.click(screen.string(R.string.orders_list_label_ai_summary))

        // Then
        screen.waitForText(R.string.orders_general_message_enable_ai_item)
        screen.click(screen.string(R.string.orders_general_label_open_settings2))
        screen.waitForText(R.string.orders_edit_title_settings)
        assertEquals(AppScreenKey.Settings, screen.topScreen)
    }

    /**
     * 確認空狀態的中心和篩選下方到清單底部的中心相差不超過 [CENTER_TOLERANCE_DP]
     *
     * 空狀態沒有自己的語意節點，上緣由標題往上加圖示與間距推算
     *
     * @param screen 顯示著沒有訂單的清單
     * @param controlsBottomButton 篩選區塊最下面的按鈕
     */
    private fun assertEmptyStateCentered(screen: ScreenDriver, controlsBottomButton: SemanticsNodeInteraction) {
        val density = screen.activity.resources.displayMetrics.density
        // 按鈕下方還有篩選區塊的下邊距
        val top = controlsBottomButton.fetchSemanticsNode().boundsInRoot.bottom + LKSpacing.spacing12.value * density
        val list = hasScrollToNodeAction() and
            SemanticsMatcher.keyIsDefined(SemanticsProperties.VerticalScrollAxisRange)
        val bottom = composeRule
            .onNode(list)
            .fetchSemanticsNode()
            .boundsInRoot.bottom
        val title = screen.bounds(screen.string(R.string.orders_list_label_no_matching_orders))
        val message = screen.bounds(screen.string(R.string.orders_list_message_try_changing_search))
        val iconTop = title.top - (LKSize.iconXl + LKSpacing.spacing12).value * density
        val center = (iconTop + message.bottom) / 2
        assertEquals((top + bottom) / 2, center, CENTER_TOLERANCE_DP * density, "空狀態沒有置中")
    }

    /**
     * 長按一筆訂單，等到選單展開
     *
     * @param screen 顯示著訂單清單的畫面
     * @param orderId 可以合併的訂單編號
     */
    private fun openRowMenu(screen: ScreenDriver, orderId: String) {
        screen.scrollListToTag(BLTestTags.order(orderId))
        orderRow(orderId).performTouchInput { longClick() }
        screen.waitForText(R.string.orders_detail_label_merge_orders)
    }

    /**
     * 找出狀態的「全部」；它沒有標記，只能以文字尋找
     *
     * @param screen 顯示著訂單清單的畫面，沒有開著篩選面板
     * @return 「全部」的按鈕
     */
    private fun allStatusesFilter(screen: ScreenDriver): SemanticsNodeInteraction =
        composeRule.onNode(hasText(screen.string(R.string.common_action_label_all)) and hasClickAction())

    /**
     * 找出一筆訂單的列
     *
     * @param orderId 訂單編號
     * @return 整列，包含裡面的文字
     */
    private fun orderRow(orderId: String): SemanticsNodeInteraction =
        composeRule.onNodeWithTag(BLTestTags.order(orderId))

    /**
     * 搜尋與狀態篩選的測試關心的訂單裡，目前列出哪幾筆
     *
     * @param screen 顯示著訂單清單的畫面
     * @return 列出的訂單編號
     */
    private fun readShownOrders(screen: ScreenDriver): List<String> =
        listOf(OTHER_SHIPPING_ORDER, MIKA_SHIPPING_ORDER, MIKA_PURCHASED_ORDER)
            .filter { screen.isTagged(BLTestTags.order(it)) }

    /**
     * 一筆訂單在畫面上的位置
     *
     * @param orderId 訂單編號
     * @return 上緣的位置 (像素)
     */
    private fun rowTop(orderId: String): Float = orderRow(orderId).fetchSemanticsNode().boundsInRoot.top

    /**
     * 分頁列在畫面上的位置
     *
     * @return 上緣的位置 (像素)
     */
    private fun tabBarTop(): Float = composeRule
        .onAllNodes(SemanticsMatcher.expectValue(SemanticsProperties.Role, Role.Tab))
        .fetchSemanticsNodes()
        .minOf { it.boundsInRoot.top }

    /**
     * 確認搜尋、狀態與篩選入口由上而下，沒有重疊；超出畫面的部分也計算
     *
     * @param screen 顯示著訂單清單的畫面
     * @param orientation 目前的方向，只用在失敗的說明
     */
    private fun assertControlsDoNotOverlap(screen: ScreenDriver, orientation: String) {
        val search = composeRule
            .onNode(hasSetTextAction() and hasContentDescription(screen.orderSearchLabel))
            .getUnclippedBoundsInRoot()
        val status = composeRule.statusFilter(screen, OrderStatus.CONFIRMED).getUnclippedBoundsInRoot()
        val entry = composeRule
            .onNode(hasText(screen.filterEntryText()) and hasClickAction())
            .getUnclippedBoundsInRoot()
        assertTrue(search.bottom <= status.top, "$orientation：搜尋與狀態重疊")
        assertTrue(status.bottom <= entry.top, "$orientation：狀態與篩選入口重疊")
    }

    /** 測試共用的內容 */
    private companion object {

        /** 置中允許的誤差 (dp) */
        const val CENTER_TOLERANCE_DP = 4f

        /** `FULL_ORDERS` 唯一一筆已確認的訂單 */
        const val ONLY_CONFIRMED_ORDER = "BL-2604-014"

        /** `FULL_ORDERS` 裡 Mika 周運送中的訂單 */
        const val MIKA_SHIPPING_ORDER = "BL-2604-011"

        /** `FULL_ORDERS` 裡 Mika 周已下單的訂單 */
        const val MIKA_PURCHASED_ORDER = "BL-2604-017"

        /** `FULL_ORDERS` 裡另一位客戶運送中的訂單 */
        const val OTHER_SHIPPING_ORDER = "BL-2604-018"
    }
}
