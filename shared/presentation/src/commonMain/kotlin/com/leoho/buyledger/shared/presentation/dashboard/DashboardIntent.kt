package com.leoho.buyledger.shared.presentation.dashboard

import com.leoho.buyledger.shared.capabilities.LedgerCalendarSettings
import com.leoho.buyledger.shared.presentation.statistics.StatisticsLedger

/** 總覽頁處理的意圖；副作用回報用的意圖是 `internal`，Swift 看不到也送不出 */
public sealed interface DashboardIntent {

    /** 總覽頁出現，包含從其他分頁切換回來 */
    public data object ScreenAppeared : DashboardIntent

    /**
     * 所在的分頁顯示或離開畫面
     *
     * 離開期間收下新的內容但不計算，回到畫面時才以最新的內容計算一次
     *
     * 建立 Store 之後，平台要對不在畫面上的分頁先送一次 `false`，沒有送之前視為在畫面上
     *
     * @property isVisible 分頁是否在畫面上
     */
    public data class TabVisibilityChanged(val isVisible: Boolean) : DashboardIntent

    /** 讀取失敗後使用者要求重試 */
    public data object RetryRequested : DashboardIntent

    /**
     * 使用者點選一個進行中的開團
     *
     * @property name 開團名稱
     */
    public data class CampaignTapped(val name: String) : DashboardIntent

    /** 還沒有任何訂單時，使用者點選建立第一筆訂單 */
    public data object NewOrderTapped : DashboardIntent

    /** 使用者點選查看全部訂單 */
    public data object AllOrdersTapped : DashboardIntent
}

/** 開始讀取帳本與訂閱變更，Store 建立後立刻送出一次 */
internal data object Started : DashboardIntent

/**
 * 帳本查詢讀到同一個變更序號的訂單與開團，還沒計算
 *
 * @property ledger 讀到的訂單與開團
 * @property isCampaignReadFailed 這次開團是否讀取失敗，失敗時帶著上一次讀到的開團
 */
internal data class LedgerReceived(val ledger: StatisticsLedger, val isCampaignReadFailed: Boolean) : DashboardIntent

/**
 * 使用者修改了月目標
 *
 * @property goalTwd 新的月目標，正規化十進位字串，單位是新台幣
 */
internal data class MonthlyGoalChanged(val goalTwd: String) : DashboardIntent

/** App 回到前景，或系統回報重大時間變更 */
internal data object EnvironmentChanged : DashboardIntent

/**
 * 統計計算完成
 *
 * @property overview 要顯示的統計
 * @property calendarSettings 這次計算採用的曆法設定
 */
internal data class OverviewCalculated(
    val overview: DashboardContent.Overview,
    val calendarSettings: LedgerCalendarSettings,
) : DashboardIntent

/** 讀取訂單失敗，或無法要求重新讀取 */
internal data object DashboardLoadFailed : DashboardIntent

/** 計算統計失敗，重試時不必重新讀取帳本 */
internal data object DashboardCalculationFailed : DashboardIntent
