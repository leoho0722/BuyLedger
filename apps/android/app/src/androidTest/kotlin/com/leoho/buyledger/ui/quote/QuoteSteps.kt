package com.leoho.buyledger.ui.quote

import androidx.annotation.StringRes
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.ComposeTestRule
import com.leoho.buyledger.R
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.ui.format.formatTwd

/*
 * 報價試算的測試共用的步驟
 */

/** 等待畫面更新的上限 */
internal const val QUOTE_TIMEOUT_MILLIS = 10_000L

/** 商品定價欄位朗讀的名稱 */
internal val ScreenDriver.itemPriceLabel: String
    get() = string(R.string.quote_calculator_label_item_price)

/**
 * 點選一列並等到選擇器出現
 *
 * @receiver 顯示著報價試算的畫面
 * @param rowId 那一列的名稱
 * @param titleId 選擇器的標題
 * @return 選擇器的標題
 */
internal fun ScreenDriver.openQuotePicker(@StringRes rowId: Int, @StringRes titleId: Int): String {
    scrollAndClick(string(rowId))
    return string(titleId).also { waitForText(it) }
}

/**
 * 等到建議售價變成一個金額
 *
 * @receiver 讀取畫面內容的規則
 * @param screen 顯示著報價試算的畫面
 * @param price 新台幣金額；`null` 代表算不出來，顯示「—」
 */
internal fun ComposeTestRule.waitForSuggestedPrice(screen: ScreenDriver, price: String?) {
    val locale = screen.locale
    val label = screen.string(R.string.quote_calculator_label_suggested_price).uppercase(locale)
    // 卡片朗讀成一個元素，所以名稱與金額在同一個節點
    val card = hasText(label) and hasText(formatTwd(price, locale))
    waitUntil("建議售價是 $price", QUOTE_TIMEOUT_MILLIS) { onAllNodes(card).fetchSemanticsNodes().isNotEmpty() }
}
