package com.leoho.buyledger.shared.presentation.statistics

import com.leoho.buyledger.shared.capabilities.LedgerCalendarSettings
import com.leoho.buyledger.shared.presentation.ResidentTabActivity

/**
 * 總覽與分析計算統計使用的內容，保留在狀態裡，時間或選項改變時不必重新讀取帳本
 *
 * @property ledger 最近一次讀到的訂單與開團；還沒讀到時為 `null`
 * @property isReloadNeeded 最近一次讀取訂單或開團是否失敗，畫面出現或重試時要再讀一次
 * @property calendarSettings 最近一次計算採用的曆法設定；還沒計算過時為 `null`
 * @property tab 所在的分頁是否在畫面上，以及離開期間是否略過了計算
 */
internal data class StatisticsInputs(
    val ledger: StatisticsLedger? = null,
    val isReloadNeeded: Boolean = false,
    val calendarSettings: LedgerCalendarSettings? = null,
    val tab: ResidentTabActivity = ResidentTabActivity(),
)
