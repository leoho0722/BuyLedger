package com.leoho.buyledger.testing

import androidx.annotation.StringRes
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.domain.LookupKind
import com.leoho.buyledger.ui.components.BLTestTags
import com.leoho.buyledger.ui.navigation.AppTab

/*
 * 在正式的 App 裡走到各個畫面的步驟；帳本要已經開啟，而且要走的分頁停在第一個畫面
 */

/**
 * 切換到一個分頁
 *
 * @receiver 開著正式 App 的畫面
 * @param tab 要顯示的分頁
 */
fun ScreenDriver.openTab(tab: AppTab) {
    val title = string(tab.titleId)
    waitForText(title)
    selectTab(title)
}

/**
 * 開啟訂單清單
 *
 * @receiver 開著正式 App 的畫面
 */
fun ScreenDriver.openOrders() {
    openTab(AppTab.ORDERS)
}

/**
 * 從訂單清單開啟一筆訂單的詳情；同名的客戶有多筆訂單，所以以編號指定
 *
 * @receiver 開著正式 App 的畫面
 * @param orderId 訂單編號，清單目前的篩選要包含它
 */
fun ScreenDriver.openOrder(orderId: String) {
    openOrders()
    openRow(BLTestTags.order(orderId))
}

/**
 * 從訂單清單開啟新增訂單的表單
 *
 * @receiver 開著正式 App 的畫面
 */
fun ScreenDriver.openNewOrder() {
    openOrders()
    openForm(R.string.orders_edit_label_add_order)
}

/**
 * 開啟開團清單
 *
 * @receiver 開著正式 App 的畫面
 */
fun ScreenDriver.openCampaigns() {
    openTab(AppTab.CAMPAIGNS)
}

/**
 * 從開團清單開啟一個開團的詳情
 *
 * @receiver 開著正式 App 的畫面
 * @param campaignId 開團的識別碼，清單目前的篩選要包含它
 */
fun ScreenDriver.openCampaign(campaignId: String) {
    openCampaigns()
    openRow(BLTestTags.campaign(campaignId))
}

/**
 * 從開團清單開啟新增開團的表單
 *
 * @receiver 開著正式 App 的畫面
 */
fun ScreenDriver.openNewCampaign() {
    openCampaigns()
    openForm(R.string.campaigns_list_label_add_campaign)
}

/**
 * 從更多分頁開啟設定
 *
 * @receiver 開著正式 App 的畫面
 */
fun ScreenDriver.openSettings() {
    openTool(R.string.orders_edit_title_settings)
}

/**
 * 從更多分頁開啟客戶名單
 *
 * @receiver 開著正式 App 的畫面
 */
fun ScreenDriver.openCustomers() {
    openTool(R.string.settings_more_label_customers)
}

/**
 * 從更多分頁開啟匯率工具
 *
 * @receiver 開著正式 App 的畫面
 */
fun ScreenDriver.openExchangeRates() {
    openTool(R.string.settings_more_label_exchange_rates)
}

/**
 * 從更多分頁開啟報價試算
 *
 * @receiver 開著正式 App 的畫面
 */
fun ScreenDriver.openQuote() {
    openTool(R.string.settings_more_label_quote_calculator)
}

/**
 * 從更多分頁開啟一種主檔的管理畫面
 *
 * @receiver 開著正式 App 的畫面
 * @param kind 主檔的種類；費用項目使用 [openFeeItems]
 */
fun ScreenDriver.openLookups(kind: LookupKind) {
    openTool(
        when (kind) {
            LookupKind.ORDER_SOURCE -> R.string.orders_detail_label_order_source
            LookupKind.CATEGORY -> R.string.orders_list_label_item_category
            LookupKind.PAYMENT_METHOD -> R.string.orders_list_label_payment_method
            LookupKind.RECONCILIATION_STATUS -> R.string.orders_edit_label_reconciliation_status
        },
    )
}

/**
 * 從更多分頁開啟費用項目的管理畫面
 *
 * @receiver 開著正式 App 的畫面
 */
fun ScreenDriver.openFeeItems() {
    openTool(R.string.orders_lookup_label_fee_item)
}

/**
 * 從更多分頁開啟一個工具，等到它的返回鍵出現
 *
 * @receiver 開著正式 App 的畫面
 * @param titleId 更多分頁上那一列的字串資源
 */
private fun ScreenDriver.openTool(@StringRes titleId: Int) {
    openTab(AppTab.MORE)
    revealAndClick(string(titleId))
    waitForDescription(string(R.string.action_back))
}

/**
 * 點擊清單的一列，等到詳情的返回鍵出現
 *
 * @receiver 顯示著清單的畫面
 * @param tag 那一列的 `testTag`
 */
private fun ScreenDriver.openRow(tag: String) {
    scrollListToTag(tag)
    clickTag(tag)
    waitForDescription(string(R.string.action_back))
}

/**
 * 點擊標題列的新增鍵，等到表單的關閉鍵出現
 *
 * @receiver 顯示著清單的畫面
 * @param actionId 新增鍵朗讀的字串資源
 */
private fun ScreenDriver.openForm(@StringRes actionId: Int) {
    clickDescription(string(actionId))
    waitForDescription(string(R.string.common_action_cancel))
}
