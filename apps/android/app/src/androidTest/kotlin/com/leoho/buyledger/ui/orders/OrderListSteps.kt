package com.leoho.buyledger.ui.orders

import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasScrollToNodeAction
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.junit4.ComposeTestRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performScrollToNode
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.presentation.orderlist.OrderListState
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.ui.app.coordinator
import com.leoho.buyledger.ui.components.BLTestTags
import com.leoho.buyledger.ui.components.titleId
import com.leoho.buyledger.ui.format.formatCount

/*
 * 訂單清單、篩選與多選的測試共用的步驟
 */

/** 等待篩選面板內容的上限 */
private const val TIMEOUT_MILLIS = 10_000L

/** 篩選面板的內容；清單仍在面板後面，所以只看有面板名稱的視窗裡的清單 */
private val isFilterSheetList =
    hasScrollToNodeAction() and hasAnyAncestor(SemanticsMatcher.keyIsDefined(SemanticsProperties.PaneTitle))

/** 清單搜尋欄朗讀的名稱 */
internal val ScreenDriver.orderSearchLabel: String
    get() = string(R.string.orders_list_placeholder_search_customers_order)

/** 訂單清單目前的狀態 */
internal val ScreenDriver.orderListState: OrderListState
    get() {
        val stores = coordinator.rootStores
        return checkNotNull(stores) { "帳本還沒有開啟" }.orderList.state.value
    }

/**
 * 等到訂單清單的狀態符合條件，用在寫入完成的時間不確定時
 *
 * @receiver 開著正式 App 的畫面
 * @param condition 在主執行緒檢查的條件
 */
internal fun ScreenDriver.waitForOrderList(condition: (OrderListState) -> Boolean) {
    val store = checkNotNull(coordinator.rootStores) { "帳本還沒有開啟" }.orderList
    waitUntil { condition(store.state.value) }
}

/**
 * 捲動到一筆訂單再點擊；一般時開啟詳情，多選時勾選或取消
 *
 * @receiver 顯示著訂單清單的畫面
 * @param orderId 訂單編號
 */
internal fun ScreenDriver.tapOrder(orderId: String) {
    val tag = BLTestTags.order(orderId)
    scrollListToTag(tag)
    clickTag(tag)
}

/**
 * 標題列朗讀的訂單筆數
 *
 * @receiver 開著正式 App 的畫面
 * @param count 筆數
 * @return 例如「3 單」
 */
internal fun ScreenDriver.orderCountText(count: Int): String =
    activity.resources.getQuantityString(R.plurals.dashboard_overview_label_order_count, count, formatCount(count))

/**
 * 等到清單讀完，而且列出指定的筆數
 *
 * @receiver 顯示著訂單清單的畫面
 * @param count 筆數
 */
internal fun ScreenDriver.waitForOrderCount(count: Int) {
    waitForDescription(orderCountText(count))
}

/**
 * 篩選入口的文字
 *
 * @receiver 開著正式 App 的畫面
 * @param conditions 依序是日期、類別與付款方式；沒有條件時是「全部」
 * @return 例如「篩選：本月 · 美妝」
 */
internal fun ScreenDriver.filterEntryText(vararg conditions: String): String {
    val summary = conditions.joinToString(" · ").ifEmpty { string(R.string.common_action_label_all) }
    return string(R.string.orders_filter_label_filter_summary, summary)
}

/**
 * 篩選入口上類別的數量
 *
 * @receiver 開著正式 App 的畫面
 * @param count 類別的數量，至少 2
 * @return 例如「2 項類別」
 */
internal fun ScreenDriver.categoryCountText(count: Int): String =
    activity.resources.getQuantityString(R.plurals.orders_filter_label_category_count, count, formatCount(count))

/**
 * 找出清單上方的一個狀態，還沒看到時先捲動過去
 *
 * @receiver 讀取畫面內容的規則
 * @param screen 顯示著訂單清單的畫面
 * @param status 訂單狀態
 * @return 那個狀態的按鈕
 */
internal fun ComposeTestRule.statusFilter(screen: ScreenDriver, status: OrderStatus): SemanticsNodeInteraction =
    onNodeWithTag(BLTestTags.filterOption(screen.string(status.titleId))).performScrollTo()

/**
 * 開啟篩選面板，等到內容出現
 *
 * @receiver 顯示著訂單清單的畫面
 * @param conditions 入口目前顯示的條件
 */
internal fun ScreenDriver.openFilterSheet(vararg conditions: String) {
    val entry = filterEntryText(*conditions)
    waitForText(entry)
    click(entry)
    waitForText(R.string.orders_filter_label_conditions)
}

/**
 * 在篩選面板裡捲動到一個元素，等到它出現；類別很多時，面板先開啟，類別稍後才顯示
 *
 * @receiver 讀取畫面內容的規則，篩選面板開著
 * @param matcher 要找的元素
 * @return 找到的元素
 */
internal fun ComposeTestRule.revealInFilterSheet(matcher: SemanticsMatcher): SemanticsNodeInteraction {
    waitUntil("篩選面板裡有 ${matcher.description}", TIMEOUT_MILLIS) {
        try {
            onNode(isFilterSheetList).performScrollToNode(matcher)
            true
        } catch (_: AssertionError) {
            // 還在讀取，那一個元素還沒出現
            false
        }
    }
    return onNode(matcher)
}

/**
 * 在篩選面板裡捲動到一個類別
 *
 * @receiver 讀取畫面內容的規則，篩選面板開著
 * @param category 類別名稱，所屬的分組要已經展開
 * @return 那個類別的格子
 */
internal fun ComposeTestRule.categoryCell(category: String): SemanticsNodeInteraction =
    revealInFilterSheet(hasTestTag(BLTestTags.filterOption(category)))

/**
 * 勾選或取消篩選面板裡的類別
 *
 * @receiver 讀取畫面內容的規則，篩選面板開著
 * @param categories 依序點選的類別
 */
internal fun ComposeTestRule.toggleCategories(vararg categories: String) {
    categories.forEach { categoryCell(it).performClick() }
}

/**
 * 從篩選面板的選單選擇日期區間或付款方式
 *
 * @receiver 開著篩選面板的畫面
 * @param row 那一列的名稱
 * @param option 選項的文字
 */
internal fun ScreenDriver.pickFilterOption(row: String, option: String) {
    click(row)
    waitForText(option)
    click(option)
}

/**
 * 套用篩選，等到面板關閉
 *
 * @receiver 開著篩選面板的畫面
 */
internal fun ScreenDriver.applyFilters() {
    val label = string(R.string.orders_list_button_apply)
    click(label)
    waitUntilGone(label)
}

/**
 * 從清單的更多選單進入多選
 *
 * @receiver 開著正式 App 的畫面，訂單分頁停在清單
 */
internal fun ScreenDriver.enterOrderSelection() {
    clickDescription(string(R.string.orders_detail_label_more_actions))
    click(string(R.string.orders_list_label_select_orders))
    waitForText(R.string.orders_edit_label_select_orders)
}

/**
 * 多選時標題顯示的筆數
 *
 * @receiver 開著正式 App 的畫面
 * @param count 已選的筆數，至少 1
 * @return 例如「已選 2 筆」
 */
internal fun ScreenDriver.selectedCountText(count: Int): String =
    activity.resources.getQuantityString(R.plurals.orders_batch_message_selected_count, count, formatCount(count))
