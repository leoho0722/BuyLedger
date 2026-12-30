package com.leoho.buyledger.ui.orders

import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertIsOff
import androidx.compose.ui.test.assertIsOn
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.shared.presentation.orderlist.OrderListCategoryGroupKind
import com.leoho.buyledger.shared.presentation.orderlist.OrderListDatePeriod
import com.leoho.buyledger.shared.presentation.orderlist.OrderListIntent
import com.leoho.buyledger.testing.FakeBiometricAuthenticator
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.TestGate
import com.leoho.buyledger.testing.openOrders
import com.leoho.buyledger.ui.app.coordinator
import com.leoho.buyledger.ui.components.BLTestTags
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試訂單的篩選面板：日期、付款方式與類別先記在草稿，套用之後才改變清單 */
class OrderFilterFlowTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "OrderFilterFlowTest")

    // spectra-scenario: order-category-filter / Many categories remain usable
    /** 驗證有 300 個類別時，可以展開已收單、捲動到最後一格，和開團中的類別一起套用 */
    @Test
    fun apply_展開已收單並選到最後一格_入口顯示兩項而且清單兩筆() {
        // Given
        val screen = app.launch(SeedProfile.CATEGORY_FILTER_LARGE)
        screen.openOrders()
        screen.openFilterSheet()

        // When
        composeRule.toggleCategories(SeedFixtures.Lookups.LARGE_FIRST_CATEGORY)
        composeRule.revealInFilterSheet(closedGroupHeader(screen)).performClick()
        composeRule.toggleCategories(SeedFixtures.Lookups.LARGE_LAST_CATEGORY)
        screen.applyFilters()

        // Then
        screen.waitForText(screen.filterEntryText(screen.categoryCountText(2)))
        screen.waitForOrderCount(2)
        assertEquals(
            SeedFixtures.Orders.CATEGORY_FILTER_LARGE_MATCHES.toSet(),
            screen.orderListState.rows
                .map { it.id }
                .toSet(),
        )
    }

    // spectra-scenario: order-category-filter / Select several categories
    /** 驗證同時套用兩個類別時，列出符合任何一個的訂單 */
    @Test
    fun apply_選3C與美妝_入口顯示兩項而且清單六筆() {
        // Given
        val screen = launchWithFilterSheet()

        // When
        composeRule.toggleCategories(DIGITAL, BEAUTY)
        screen.applyFilters()

        // Then
        screen.waitForText(screen.filterEntryText(screen.categoryCountText(2)))
        screen.waitForOrderCount(6)
    }

    // spectra-scenario: sheet-dismissal-safeguard / Filter sheet with pending selections resists swipe-to-dismiss
    // spectra-scenario: irreversible-action-safeguard / Filter sheet resists dismissal with pending changes
    // spectra-scenario: android-app / Swiping down a filter sheet with changes that were not applied
    /** 驗證有還沒套用的變更時，往下滑不會收起面板也不詢問，選取仍在而且清單不變 */
    @Test
    fun dismiss_有還沒套用的變更_不關閉也不詢問而且保留選取() {
        // Given
        val screen = launchWithFilterSheet()
        composeRule.toggleCategories(DIGITAL)

        // When
        screen.swipeDownSheet()

        // Then
        assertTrue(screen.isShown(screen.string(R.string.orders_list_button_apply)), "面板已經關閉")
        assertFalse(screen.isShown(screen.string(R.string.orders_list_message_filters_have_applied)), "下滑之後詢問")
        composeRule.categoryCell(DIGITAL).assertIsOn()
        assertTrue(screen.isDescribed(screen.orderCountText(10)), "還沒套用，清單就改變了")
    }

    // spectra-scenario: irreversible-action-safeguard / Cancelling with pending changes asks first
    // spectra-scenario: sheet-dismissal-safeguard / Keep editing returns to the form
    /** 驗證有變更時按取消會先詢問，選擇繼續編輯後留在面板，選取仍在 */
    @Test
    fun cancel_有變更時選繼續編輯_留在篩選而且保留選取() {
        // Given
        val screen = launchWithFilterSheet()
        composeRule.toggleCategories(DIGITAL)
        screen.clickDescription(screen.string(R.string.common_action_cancel))
        screen.waitForText(R.string.orders_list_message_filters_have_applied)

        // When
        screen.click(screen.string(R.string.orders_list_label_keep_editing))

        // Then
        screen.waitUntilGone(screen.string(R.string.orders_list_message_filters_have_applied))
        composeRule.categoryCell(DIGITAL).assertIsOn()
    }

    /** 驗證有變更時以系統的返回操作離開，選擇捨棄後關閉面板，清單維持原本的條件 */
    @Test
    fun goBack_有變更時選捨棄_關閉而且清單不變() {
        // Given
        val screen = launchWithFilterSheet()
        composeRule.toggleCategories(DIGITAL)
        screen.goBack()
        screen.waitForText(R.string.orders_list_message_filters_have_applied)

        // When
        screen.click(screen.string(R.string.orders_list_label_discard_changes))

        // Then
        screen.waitUntilGone(screen.string(R.string.orders_list_button_apply))
        assertTrue(screen.isShown(screen.filterEntryText()))
        assertTrue(screen.isDescribed(screen.orderCountText(10)))
    }

    // spectra-scenario: order-filter-sheet / Search narrows the category groups and expands them
    /** 驗證搜尋類別時只顯示名稱相符的類別 */
    @Test
    fun search_輸入文字_只顯示相符的類別() {
        // Given
        val screen = launchWithFilterSheet()

        // When
        screen.type(categorySearchLabel(screen), "食")

        // Then
        composeRule.categoryCell(SNACKS).assertIsDisplayed()
        assertFalse(screen.isTagged(BLTestTags.filterOption(BEAUTY)))
        assertFalse(screen.isTagged(BLTestTags.filterOption(BOOKS)))
    }

    // spectra-scenario: order-filter-sheet / Search with no matches shows the all row and an empty state
    /** 驗證沒有相符的類別時說明沒有符合的類別，「全部」仍可以選 */
    @Test
    fun search_沒有相符的類別_顯示空狀態而且全部仍在() {
        // Given
        val screen = launchWithFilterSheet()

        // When
        screen.type(categorySearchLabel(screen), "沒有這個類別")

        // Then
        composeRule.revealInFilterSheet(hasText(screen.string(R.string.orders_list_label_no_matching_categories)))
        composeRule.categoryCell(screen.string(R.string.common_action_label_all)).assertIsSelected()
    }

    // spectra-scenario: order-filter-sheet / The clear button empties the search
    /** 驗證清除類別的搜尋後欄位是空的，恢復顯示全部類別 */
    @Test
    fun clearSearch_有輸入_恢復全部類別並清空欄位() {
        // Given
        val screen = launchWithFilterSheet()
        screen.type(categorySearchLabel(screen), "食")
        composeRule.categoryCell(SNACKS).assertIsDisplayed()

        // When
        screen.clickDescription(screen.string(R.string.orders_filter_button_clear_search))

        // Then
        assertEquals("", screen.fieldText(categorySearchLabel(screen)))
        composeRule.categoryCell(BEAUTY).assertIsDisplayed()
        composeRule.categoryCell(SNACKS).assertIsDisplayed()
    }

    // spectra-scenario: order-category-filter / Cells in one row are tapped independently
    // spectra-scenario: android-app / A selected filter option
    /** 驗證點選兩格再取消其中一格時，只有點選的那一格改變；仍選取的那一格朗讀為已勾選，勾選圖示不是另一個元素 */
    @Test
    fun toggleCategory_點兩格再取消一格_只影響點選的那一格() {
        // Given
        val screen = launchWithFilterSheet()
        val all = screen.string(R.string.common_action_label_all)
        composeRule.categoryCell(all).assertIsSelected()
        composeRule.toggleCategories(DIGITAL, BEAUTY)
        composeRule.categoryCell(DIGITAL).assertIsOn()
        composeRule.categoryCell(BEAUTY).assertIsOn()

        // When
        composeRule.toggleCategories(DIGITAL)

        // Then
        composeRule.categoryCell(DIGITAL).assertIsOff()
        composeRule.categoryCell(SNACKS).assertIsOff()
        val selectedCell = composeRule.categoryCell(BEAUTY).assertIsOn().fetchSemanticsNode()
        assertFalse(SemanticsProperties.ContentDescription in selectedCell.config, "朗讀了勾選圖示")
        val cellParts = composeRule
            .onNodeWithTag(BLTestTags.filterOption(BEAUTY), useUnmergedTree = true)
            .fetchSemanticsNode()
            .children
            .map { part -> part.config.getOrNull(SemanticsProperties.Text)?.map { it.text } }
        assertEquals(listOf(listOf(BEAUTY)), cellParts, "名稱以外還有其他元素")
    }

    // spectra-scenario: order-filter-sheet / Apply commits all three pending selections
    // spectra-scenario: order-filter-sheet / Trigger label summarizes the active filters
    /** 驗證日期、付款方式與類別一次套用，入口依序顯示三種條件 */
    @Test
    fun apply_本月信用卡與兩個類別_入口依序顯示三種條件而且清單四筆() {
        // Given
        val screen = launchWithFilterSheet()

        // When
        pickThisMonth(screen)
        pickCreditCard(screen)
        composeRule.toggleCategories(BEAUTY)
        composeRule.revealInFilterSheet(closedGroupHeader(screen)).performClick()
        composeRule.toggleCategories(BOOKS)
        screen.applyFilters()

        // Then
        screen.waitForText(
            screen.filterEntryText(
                screen.string(R.string.orders_list_label_month),
                screen.categoryCountText(2),
                SeedFixtures.Lookups.CREDIT_CARD,
            ),
        )
        screen.waitForOrderCount(4)
        assertEquals(
            SeedFixtures.Orders.CATEGORY_FILTER_MATCHES.toSet(),
            screen.orderListState.rows
                .map { it.id }
                .toSet(),
        )
    }

    // spectra-scenario: order-filter-sheet / Clearing inside the unified sheet resets pending values only
    /** 驗證清除只改變草稿，套用之後清單才回到全部 */
    @Test
    fun clear_清除後套用_回到全部而且清單十筆() {
        // Given
        val screen = launchWithFilterSheet()
        pickCreditCard(screen)
        composeRule.toggleCategories(BEAUTY)
        screen.applyFilters()
        val conditions = arrayOf(BEAUTY, SeedFixtures.Lookups.CREDIT_CARD)
        screen.waitForOrderCount(4)
        screen.openFilterSheet(*conditions)

        // When
        clearDraft(screen)

        // Then
        composeRule.revealInFilterSheet(clearButton(screen)).assertIsNotEnabled()
        assertTrue(screen.isShown(screen.filterEntryText(*conditions)), "還沒套用，清單的條件就改變了")
        screen.applyFilters()
        screen.waitForText(screen.filterEntryText())
        screen.waitForOrderCount(10)
    }

    // spectra-scenario: order-filter-sheet / The unified sheet control is disabled when the pending values are already default
    /** 驗證沒有任何條件時不能清除，選了條件之後才可以 */
    @Test
    fun open_沒有篩選_清除鈕停用() {
        // Given
        val screen = launchWithFilterSheet()
        composeRule.revealInFilterSheet(clearButton(screen)).assertIsNotEnabled()

        // When
        pickThisMonth(screen)

        // Then
        composeRule.revealInFilterSheet(clearButton(screen)).assertIsEnabled()
    }

    /** 驗證捲動篩選面板之後鎖定 App，解鎖後停在同一個位置；套用後再開啟，清單一樣長但從頭開始 */
    @Test
    fun lock_捲動篩選面板後鎖定_解鎖後位置不變() {
        // Given
        val gate = TestGate()
        val screen = app.launch(
            SeedProfile.CATEGORY_FILTER_LARGE,
            preferences = mapOf(PreferencesCodec.APP_LOCK_KEY to true),
            biometric = FakeBiometricAuthenticator(gate = gate),
        )
        screen.openOrders()
        screen.openFilterSheet()
        composeRule.revealInFilterSheet(closedGroupHeader(screen)).performClick()
        val lastCategory = SeedFixtures.Lookups.LARGE_LAST_CATEGORY
        val lastTag = BLTestTags.filterOption(lastCategory)
        val originalBounds = composeRule.categoryCell(lastCategory).fetchSemanticsNode().boundsInRoot

        // When
        app.lockAndUnlock(gate)

        // Then
        screen.waitForTag(lastTag)
        composeRule.waitForIdle()
        assertEquals(originalBounds, composeRule.onNodeWithTag(lastTag).fetchSemanticsNode().boundsInRoot)
        // 已收單的類別有勾選時，再次開啟就會展開，清單才和剛才一樣長
        composeRule.onNodeWithTag(lastTag).performClick()
        screen.applyFilters()
        screen.openFilterSheet(lastCategory)
        val closedGroup = checkNotNull(screen.orderListState.filterSheet)
            .categoryGroups
            .single { it.kind == OrderListCategoryGroupKind.CLOSED }
        assertTrue(closedGroup.isExpanded, "已收單沒有展開，清單太短")
        assertFalse(screen.isTagged(lastTag), "再次開啟時停在上次的位置")
        composeRule.onNodeWithText(screen.string(R.string.orders_filter_label_conditions)).assertIsDisplayed()
    }

    // spectra-scenario: irreversible-action-safeguard / Unchanged sheet dismisses freely
    /** 驗證沒有變更，或改了又改回原狀時，往下滑與按取消都直接關閉，不詢問 */
    @Test
    fun dismiss_沒有變更或改回原狀_直接關閉() {
        // Given
        val screen = launchWithFilterSheet()
        val applyLabel = screen.string(R.string.orders_list_button_apply)

        // When／Then
        screen.swipeDownSheet()
        screen.waitUntilGone(applyLabel)
        screen.openFilterSheet()
        composeRule.toggleCategories(DIGITAL, DIGITAL)
        screen.swipeDownSheet()
        screen.waitUntilGone(applyLabel)
        screen.openFilterSheet()
        composeRule.toggleCategories(DIGITAL, DIGITAL)
        screen.clickDescription(screen.string(R.string.common_action_cancel))
        screen.waitUntilGone(applyLabel)
        assertFalse(screen.isShown(screen.string(R.string.orders_list_message_filters_have_applied)))
    }

    /** 驗證選擇付款方式後那一列顯示新的值，套用之後只列出使用它的訂單，入口由沒有選取變成已選取 */
    @Test
    fun apply_選信用卡_那一列顯示信用卡而且清單八筆() {
        // Given
        val screen = launchWithFilterSheet()
        assertFalse(isEntrySelected(screen), "還沒套用條件，入口就是選取狀態")

        // When
        pickCreditCard(screen)

        // Then
        val row = hasText(screen.string(R.string.orders_list_label_payment_method)) and
            hasText(SeedFixtures.Lookups.CREDIT_CARD)
        composeRule.revealInFilterSheet(row).assertIsDisplayed()
        screen.applyFilters()
        screen.waitForText(screen.filterEntryText(SeedFixtures.Lookups.CREDIT_CARD))
        screen.waitForOrderCount(8)
        assertTrue(isEntrySelected(screen, SeedFixtures.Lookups.CREDIT_CARD), "套用條件之後，入口不是選取狀態")
    }

    // spectra-scenario: order-category-filter / Accessibility text sizes use one column
    /** 驗證系統字級放大到兩倍時每列只有一格類別，清除仍可以點選 */
    @Test
    fun clear_字級兩倍_可以點清除而且回到全部() {
        // Given
        val screen = app.launch(SeedProfile.CATEGORY_FILTER)
        screen.openOrders()
        screen.setFontScale(2f)
        screen.openFilterSheet()
        val first = composeRule
            .categoryCell(DIGITAL)
            .fetchSemanticsNode()
            .size.width
        val sheetWidth = composeRule
            .categoryCell(screen.string(R.string.common_action_label_all))
            .fetchSemanticsNode()
            .size.width
        assertEquals(sheetWidth, first, "類別沒有佔滿一列")
        composeRule.toggleCategories(BEAUTY)
        screen.applyFilters()
        screen.waitForText(screen.filterEntryText(BEAUTY))
        screen.openFilterSheet(BEAUTY)

        // When
        clearDraft(screen)
        screen.applyFilters()

        // Then
        screen.waitForText(screen.filterEntryText())
        assertTrue(screen.orderListState.selectedCategories.isEmpty())
    }

    /** 驗證系統字級放大到兩倍時，仍可以選擇選單最後面的日期區間 */
    @Test
    fun selectDate_字級兩倍_最後面的日期可以選取() {
        // Given
        val screen = app.launch(SeedProfile.CATEGORY_FILTER)
        screen.openOrders()
        screen.setFontScale(2f)
        screen.openFilterSheet()
        val lastMonth = screen.string(R.string.orders_general_label_last_month)

        // When
        val row = screen.string(R.string.orders_list_label_date_range)
        composeRule.revealInFilterSheet(hasText(row) and hasClickAction()).performClick()
        screen.waitForText(lastMonth)
        screen.scrollAndClick(lastMonth)
        screen.applyFilters()

        // Then
        screen.waitForText(screen.filterEntryText(lastMonth))
        assertEquals(OrderListDatePeriod.LAST_MONTH, screen.orderListState.datePeriod)
        screen.waitForOrderCount(1)
    }

    /** 驗證清除只影響日期、付款方式與類別，清單上方選擇的狀態不變 */
    @Test
    fun clear_有狀態與三種篩選_三種回到預設而且狀態不變() {
        // Given
        val screen = app.launch(SeedProfile.CATEGORY_FILTER)
        screen.openOrders()
        composeRule.statusFilter(screen, OrderStatus.CONFIRMED).performClick()
        val orderList = checkNotNull(screen.coordinator.rootStores).orderList
        screen.onMain { orderList.send(OrderListIntent.DatePeriodSelected(OrderListDatePeriod.THIS_MONTH)) }
        screen.openFilterSheet(screen.string(R.string.orders_list_label_month))
        pickCreditCard(screen)
        composeRule.toggleCategories(BEAUTY)

        // When
        clearDraft(screen)
        screen.applyFilters()

        // Then
        screen.waitForText(screen.filterEntryText())
        screen.waitForOrderCount(10)
        composeRule.statusFilter(screen, OrderStatus.CONFIRMED).assertIsSelected()
    }

    /**
     * 開啟 App 並展開篩選面板，清單有 10 筆訂單
     *
     * @return 操作畫面的物件
     */
    private fun launchWithFilterSheet(): ScreenDriver {
        val screen = app.launch(SeedProfile.CATEGORY_FILTER)
        screen.openOrders()
        screen.waitForOrderCount(10)
        screen.openFilterSheet()
        return screen
    }

    /**
     * 清單上的篩選入口是不是朗讀成已選取；沒有條件時入口不帶選取狀態，所以缺少時視為沒有選取
     *
     * @param screen 顯示著訂單清單的畫面
     * @param conditions 入口目前顯示的條件
     * @return 已選取時為 `true`
     */
    private fun isEntrySelected(screen: ScreenDriver, vararg conditions: String): Boolean = composeRule
        .onNode(hasText(screen.filterEntryText(*conditions)) and hasClickAction())
        .fetchSemanticsNode()
        .config
        .getOrElse(SemanticsProperties.Selected) { false }

    /**
     * 在篩選面板選擇本月
     *
     * @param screen 開著篩選面板的畫面
     */
    private fun pickThisMonth(screen: ScreenDriver) {
        screen.pickFilterOption(
            row = screen.string(R.string.orders_list_label_date_range),
            option = screen.string(R.string.orders_list_label_month),
        )
    }

    /**
     * 在篩選面板選擇信用卡
     *
     * @param screen 開著篩選面板的畫面
     */
    private fun pickCreditCard(screen: ScreenDriver) {
        screen.pickFilterOption(
            row = screen.string(R.string.orders_list_label_payment_method),
            option = SeedFixtures.Lookups.CREDIT_CARD,
        )
    }

    /**
     * 點選篩選面板的清除
     *
     * @param screen 開著篩選面板的畫面，草稿要有條件
     */
    private fun clearDraft(screen: ScreenDriver) {
        composeRule.revealInFilterSheet(clearButton(screen)).performClick()
    }

    /**
     * 篩選面板的清除按鈕
     *
     * @param screen 讀取字串的畫面
     * @return 按鈕的條件
     */
    private fun clearButton(screen: ScreenDriver): SemanticsMatcher =
        hasText(screen.string(R.string.orders_filter_button_clear_filters)) and hasClickAction()

    /**
     * 已收單類別的標題，類別的數量不限
     *
     * @param screen 讀取字串的畫面
     * @return 標題的條件
     */
    private fun closedGroupHeader(screen: ScreenDriver): SemanticsMatcher =
        hasText("${screen.string(R.string.common_general_label_closed)} (", substring = true) and hasClickAction()

    /**
     * 篩選面板的類別搜尋欄
     *
     * @param screen 讀取字串的畫面
     * @return 搜尋欄朗讀的名稱
     */
    private fun categorySearchLabel(screen: ScreenDriver): String =
        screen.string(R.string.orders_filter_placeholder_search_categories)

    /** `CATEGORY_FILTER` 的類別 */
    private companion object {

        /** 進行中的開團使用的類別，1 筆訂單 */
        const val DIGITAL = "3C"

        /** 進行中的開團使用的類別，5 筆訂單，其中 4 筆使用信用卡 */
        const val BEAUTY = "美妝"

        /** 進行中的開團使用的類別 */
        const val SNACKS = "零食"

        /** 只有已收單的開團使用的類別 */
        const val BOOKS = "書籍"
    }
}
