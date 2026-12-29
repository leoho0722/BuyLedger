package com.leoho.buyledger.ui.orders

import androidx.annotation.StringRes
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isRoot
import androidx.compose.ui.test.junit4.ComposeTestRule
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailContent
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailIntent
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditEditor
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditIntent
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditPhase
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditSeed
import com.leoho.buyledger.shared.presentation.orderlist.OrderListLoadState
import com.leoho.buyledger.shared.presentation.orderlist.OrderListRow
import com.leoho.buyledger.shared.presentation.orderlist.OrderListState
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.TestProcess
import com.leoho.buyledger.testing.openNewOrder
import com.leoho.buyledger.ui.app.coordinator
import com.leoho.buyledger.ui.navigation.AppScreenKey
import com.leoho.buyledger.ui.navigation.AppTab
import com.leoho.buyledger.ui.navigation.OrderFormOpening
import kotlinx.coroutines.runBlocking

/*
 * 訂單表單的測試共用的步驟；App 要已經開啟
 */

/** 客戶名稱欄位朗讀的名稱 */
internal val ScreenDriver.customerNameLabel: String
    get() = string(R.string.orders_list_label_customer_name)

/** 客戶實付欄位朗讀的名稱 */
internal val ScreenDriver.chargedAmountLabel: String
    get() = string(R.string.orders_edit_label_customer_payment)

/** 無卡折抵欄位朗讀的名稱 */
internal val ScreenDriver.deductionLabel: String
    get() = string(R.string.orders_detail_label_cardless_deduction)

/** 備註欄位朗讀的名稱 */
internal val ScreenDriver.notesLabel: String
    get() = string(R.string.orders_edit_placeholder_enter_notes_optional)

/** 目前分頁最上層的畫面 */
internal val ScreenDriver.topScreen: AppScreenKey
    get() {
        val navigation = coordinator.navigation
        return onMain {
            navigation.selectedBackStack.entries
                .last()
                .key
        }
    }

/**
 * 從訂單清單的新增鍵開啟空白的表單，等到可以輸入
 *
 * @receiver 開著正式 App 的畫面
 */
internal fun ScreenDriver.openBlankForm() {
    openNewOrder()
    waitForFocusedForm()
}

/**
 * 等到新訂單或合併的表單可以輸入；客戶名稱會自動取得焦點，鍵盤升起時畫面還會移動
 *
 * @receiver 正在開啟表單的畫面
 */
internal fun ScreenDriver.waitForFocusedForm() {
    waitForDescription(customerNameLabel)
    waitUntilFocused(customerNameLabel)
    waitForKeyboard(customerNameLabel)
}

/**
 * 開啟一筆訂單的詳情；直接使用導覽，不經過清單
 *
 * @receiver 開著正式 App 的畫面，沒有開著表單
 * @param orderId 訂單編號
 */
internal fun ScreenDriver.openOrderDetail(orderId: String) {
    waitForText(R.string.dashboard_overview_title_overview)
    val current = coordinator
    onMain {
        current.select(AppTab.ORDERS)
        current.orders.openDetail(orderId)
    }
    waitForDescription(string(R.string.action_back))
}

/**
 * 在詳情之上開啟同一筆訂單的編輯表單，等到可以輸入；直接使用導覽，不經過詳情的按鈕
 *
 * @receiver 開著正式 App 的畫面，沒有開著表單
 * @param orderId 訂單編號
 */
internal fun ScreenDriver.openOrderForm(orderId: String) {
    openOrderDetail(orderId)
    present(AppScreenKey.OrderForm(OrderFormOpening.Existing(orderId)))
    waitForDescription(customerNameLabel)
}

/**
 * 在目前的畫面上開啟表單或合併流程，不等內容讀好；直接使用導覽
 *
 * @receiver 開著正式 App 的畫面，停在訂單分頁而且沒有開著表單
 * @param key 要開啟的畫面
 */
internal fun ScreenDriver.present(key: AppScreenKey) {
    val orders = coordinator.orders
    onMain { orders.present(key) }
}

/**
 * 開啟表單上的一個選擇器
 *
 * @receiver 顯示著訂單表單的畫面
 * @param rowId 那一列的名稱
 * @param titleId 選擇器的標題
 * @return 選擇器的標題
 */
internal fun ScreenDriver.openFormPicker(@StringRes rowId: Int, @StringRes titleId: Int): String {
    scrollAndClick(string(rowId))
    return string(titleId).also { waitForSheet(it) }
}

/**
 * 從選擇器選一個選項，等到選擇器關閉
 *
 * @receiver 顯示著訂單表單的畫面
 * @param rowId 那一列的名稱
 * @param titleId 選擇器的標題
 * @param option 要選的選項，不可以是目前的選擇
 */
internal fun ScreenDriver.selectOption(
    @StringRes rowId: Int,
    @StringRes titleId: Int,
    option: String,
) {
    val title = openFormPicker(rowId, titleId)
    revealAndClick(option)
    waitUntilSheetClosed(title)
}

/**
 * 選擇訂單來源
 *
 * @receiver 顯示著訂單表單的畫面
 * @param source 訂單來源的名稱
 */
internal fun ScreenDriver.selectSource(source: String) {
    selectOption(R.string.orders_detail_label_order_source, R.string.orders_edit_label_select_order_source, source)
}

/**
 * 選擇商品類別
 *
 * @receiver 顯示著訂單表單的畫面
 * @param category 商品類別的名稱
 */
internal fun ScreenDriver.selectCategory(category: String) {
    selectOption(R.string.orders_list_label_item_category, R.string.orders_list_label_category1, category)
}

/**
 * 選擇付款方式
 *
 * @receiver 顯示著訂單表單的畫面
 * @param paymentMethod 付款方式的名稱
 */
internal fun ScreenDriver.selectPaymentMethod(paymentMethod: String) {
    selectOption(
        R.string.orders_list_label_payment_method,
        R.string.orders_list_label_select_payment_method,
        paymentMethod,
    )
}

/**
 * 點擊標題列的關閉鍵
 *
 * @receiver 顯示著訂單表單的畫面
 */
internal fun ScreenDriver.closeForm() {
    clickDescription(string(R.string.common_action_cancel))
}

/**
 * 等到表單關閉
 *
 * @receiver 剛送出關閉或儲存的畫面
 */
internal fun ScreenDriver.waitUntilFormClosed() {
    val navigation = coordinator.navigation
    waitUntil {
        navigation.selectedBackStack.entries
            .last()
            .key !is AppScreenKey.OrderForm
    }
}

/**
 * 儲存並等到表單關閉
 *
 * @receiver 顯示著可以儲存的表單的畫面
 */
internal fun ScreenDriver.saveForm() {
    click(string(R.string.orders_edit_button_save))
    waitUntilFormClosed()
}

/**
 * 捲動到輸入欄位並點它
 *
 * @receiver 讀取畫面內容的規則
 * @param label 欄位朗讀的名稱
 */
internal fun ComposeTestRule.tapField(label: String) {
    onNode(hasSetTextAction() and hasContentDescription(label)).performScrollTo().performClick()
    waitForIdle()
}

/**
 * 目前的視窗數；畫面本身算一個，每個對話框、sheet 與彈出的選單各多一個
 *
 * @receiver 讀取畫面內容的規則
 * @return 視窗數
 */
internal fun ComposeTestRule.countWindows(): Int = onAllNodes(isRoot()).fetchSemanticsNodes().size

/**
 * 表單上顯示著指定名稱與內容的一列
 *
 * @receiver 讀取畫面內容的規則
 * @param label 那一列的名稱
 * @param value 那一列顯示的內容，要完全相同
 * @return 那一列；沒有時，之後的操作或斷言會失敗
 */
internal fun ComposeTestRule.formRow(label: String, value: String): SemanticsNodeInteraction =
    onNode(hasText(label) and hasText(value) and hasClickAction())

/**
 * 表單上目前有沒有顯示著指定名稱與內容的一列
 *
 * @receiver 讀取畫面內容的規則
 * @param label 那一列的名稱
 * @param value 那一列顯示的內容，要完全相同
 * @return 有這一列時為 `true`
 */
internal fun ComposeTestRule.hasFormRow(label: String, value: String): Boolean =
    onAllNodes(hasText(label) and hasText(value) and hasClickAction()).fetchSemanticsNodes().isNotEmpty()

/**
 * 儲存按鈕目前可不可以點
 *
 * @receiver 讀取畫面內容的規則
 * @param screen 顯示著訂單表單的畫面
 * @return 可以點時為 `true`
 */
internal fun ComposeTestRule.isSaveEnabled(screen: ScreenDriver): Boolean {
    val button = hasText(screen.string(R.string.orders_edit_button_save)) and hasClickAction()
    return SemanticsProperties.Disabled !in onNode(button).fetchSemanticsNode().config
}

/**
 * 在別處修改同一筆訂單並儲存，不經過畫面
 *
 * @receiver 開著正式 App 的畫面
 * @param process 提供帳本的行程
 * @param orderId 訂單編號
 * @param change 要做的修改
 */
internal fun ScreenDriver.changeOrderElsewhere(
    process: TestProcess,
    orderId: String,
    change: OrderEditIntent,
) {
    val store = onMain { process.dependencies.environment.makeOrderEditStore(OrderEditSeed.Existing(orderId)) }
    waitUntil { store.state.value.content.phase == OrderEditPhase.Editing }
    onMain {
        store.send(change)
        store.send(OrderEditIntent.SaveTapped)
    }
    waitUntil { store.state.value.content.phase == OrderEditPhase.Saved }
    onMain { store.close() }
}

/**
 * 讀取帳本裡一筆訂單的內容，不經過畫面
 *
 * @receiver 開著正式 App 的畫面
 * @param process 提供帳本的行程
 * @param orderId 訂單編號，要存在
 * @return 重新開啟編輯表單會看到的內容
 */
internal fun ScreenDriver.readOrder(process: TestProcess, orderId: String): OrderEditEditor {
    val store = onMain { process.dependencies.environment.makeOrderEditStore(OrderEditSeed.Existing(orderId)) }
    waitUntil { store.state.value.content.phase == OrderEditPhase.Editing }
    return onMain {
        store.close()
        checkNotNull(store.state.value.content.editor)
    }
}

/**
 * 讀取帳本裡的全部訂單，不經過畫面
 *
 * @receiver 開著正式 App 的畫面
 * @param process 提供帳本的行程
 * @return 訂單清單沒有篩選時的每一列
 */
internal fun ScreenDriver.readOrderRows(process: TestProcess): List<OrderListRow> {
    val orderIds = runBlocking { process.orderIds() }
    val store = onMain { process.dependencies.environment.makeOrderListStore() }
    waitUntil { store.state.value.loadState == OrderListLoadState.LOADED && store.state.value.hasOrders(orderIds) }
    return onMain {
        store.close()
        store.state.value.rows
    }
}

/**
 * 清單是否剛好有這些訂單
 *
 * @receiver 沒有篩選的訂單清單
 * @param ids 訂單編號
 * @return 編號都相同時為 `true`
 */
private fun OrderListState.hasOrders(ids: Set<String>): Boolean = rows.mapTo(mutableSetOf()) { it.id } == ids

/**
 * 在別處刪除一筆訂單，不經過畫面
 *
 * @receiver 開著正式 App 的畫面
 * @param process 提供帳本的行程
 * @param orderId 訂單編號
 */
internal fun ScreenDriver.deleteOrderElsewhere(process: TestProcess, orderId: String) {
    val store = onMain { process.dependencies.environment.makeOrderDetailStore(orderId) }
    waitUntil { store.state.value.content is OrderDetailContent.Loaded }
    onMain {
        store.send(OrderDetailIntent.DeleteTapped)
        store.send(OrderDetailIntent.DeletionConfirmed)
    }
    // 刪除成功才會關閉
    waitUntil { store.state.value.isClosing }
    onMain { store.close() }
}
