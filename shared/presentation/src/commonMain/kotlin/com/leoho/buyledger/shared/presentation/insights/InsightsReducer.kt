package com.leoho.buyledger.shared.presentation.insights

import com.leoho.buyledger.shared.capabilities.AppEnvironmentEventBus
import com.leoho.buyledger.shared.capabilities.LedgerCalendarSource
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.Next
import com.leoho.buyledger.shared.presentation.Reducer
import com.leoho.buyledger.shared.presentation.reloadLedger
import com.leoho.buyledger.shared.presentation.statistics.StatisticsInputs
import com.leoho.buyledger.shared.presentation.statistics.StatisticsLedger
import com.leoho.buyledger.shared.presentation.statistics.observeEnvironment
import com.leoho.buyledger.shared.presentation.statistics.observeStatisticsLedger
import com.leoho.buyledger.shared.presentation.statistics.readLedgerMoment
import kotlin.time.Clock

/** 分析頁副作用的鍵 */
internal enum class InsightsEffectKey : EffectKey {

    /** 訂閱訂單與開團的查詢，直到 Store 關閉 */
    OBSERVE_LEDGER,

    /** 訂閱 App 的環境事件，直到 Store 關閉 */
    OBSERVE_ENVIRONMENT,

    /** 計算統計；內容、期間或時間改變時取消上一次 */
    CALCULATE,

    /** 要求查詢重新讀取 */
    RELOAD,
}

/**
 * 分析頁的邏輯：訂閱帳本與環境事件，任何一項或趨勢期間改變時以當時的時間與曆法重新計算
 *
 * 所在的分頁離開畫面時，已經顯示的統計等回到畫面才重新計算
 *
 * 訂閱與計算是不同的副作用：計算失敗時訂閱還在，之後的變更照常更新畫面
 *
 * @property orders 全部訂單的查詢
 * @property campaigns 全部開團的查詢
 * @property environmentEvents App 共用的環境事件
 * @property clock 現在時間的來源
 * @property calendarSource 裝置曆法設定的來源
 * @property nameCollator 名稱的排序規則
 */
internal class InsightsReducer(
    private val orders: LedgerQuerySource<List<LedgerOrder>>,
    private val campaigns: LedgerQuerySource<List<Campaign>>,
    private val environmentEvents: AppEnvironmentEventBus,
    private val clock: Clock,
    private val calendarSource: LedgerCalendarSource,
    private val nameCollator: NameCollator,
) : Reducer<InsightsState, InsightsIntent, InsightsOutput> {

    /**
     * 還沒有讀到帳本的狀態，期間是過去 12 個月
     *
     * @return 載入中
     */
    override fun initialState(): InsightsState = InsightsState(
        selectedRange = InsightsRange.TWELVE_MONTHS,
        content = InsightsContent.Loading,
        inputs = StatisticsInputs(),
    )

    /**
     * 處理一個意圖
     *
     * @param state 目前的狀態
     * @param intent 要處理的意圖
     * @return 新的狀態、要啟動的副作用與要送出的輸出
     */
    override fun reduce(
        state: InsightsState,
        intent: InsightsIntent,
    ): Next<InsightsState, InsightsIntent, InsightsOutput> = when (intent) {
        Started -> Next(state, effects = observeEverything())

        is LedgerReceived -> recalculate(
            state.copy(
                inputs = state.inputs.copy(ledger = intent.ledger, isReloadNeeded = intent.isCampaignReadFailed),
            ),
        )

        EnvironmentChanged -> recalculate(state)

        is AnalyticsCalculated -> Next(
            state.copy(
                content = intent.analytics,
                inputs = state.inputs.copy(
                    calendarSettings = intent.calendarSettings,
                    tab = state.inputs.tab.finishingCatchUp(),
                ),
            ),
        )

        InsightsLoadFailed -> Next(afterFailure(state.copy(inputs = state.inputs.copy(isReloadNeeded = true))))

        InsightsCalculationFailed ->
            Next(afterFailure(state.copy(inputs = state.inputs.copy(tab = state.inputs.tab.finishingCatchUp()))))

        InsightsIntent.ScreenAppeared -> refresh(state, isCatchUpRunning = state.inputs.tab.isCatchingUp)

        InsightsIntent.RetryRequested -> refresh(state, isCatchUpRunning = false)

        is InsightsIntent.TabVisibilityChanged -> changeVisibility(state, intent.isVisible)

        is InsightsIntent.RangeSelected -> selectRange(state, intent.range)

        is InsightsIntent.CampaignTapped -> navigate(
            state,
            state.inputs.ledger?.destinationOfCampaign(intent.name) ?: Destination.CampaignList,
        )

        is InsightsIntent.CategoryTapped -> navigate(state, Destination.OrdersOfCategory(intent.name))
    }

    /**
     * 以目前的帳本內容重新計算
     *
     * @param state 目前的狀態
     * @return 還沒讀到訂單時不計算；沒有任何訂單時直接換成空狀態；不在畫面上而且已經有統計時取消進行中的計算並
     * 記下略過
     */
    private fun recalculate(state: InsightsState): Next<InsightsState, InsightsIntent, InsightsOutput> {
        val ledger = state.inputs.ledger ?: return Next(state)
        if (ledger.orders.isEmpty()) {
            return Next(
                state.copy(
                    content = InsightsContent.Empty,
                    inputs = state.inputs.copy(tab = state.inputs.tab.finishingCatchUp()),
                ),
                effects = listOf(Effect.Cancel(InsightsEffectKey.CALCULATE)),
            )
        }
        if (!state.inputs.tab.isVisible && state.content is InsightsContent.Analytics) {
            return Next(
                state.copy(inputs = state.inputs.copy(tab = state.inputs.tab.deferringCalculation())),
                effects = listOf(Effect.Cancel(InsightsEffectKey.CALCULATE)),
            )
        }
        return Next(state, effects = listOf(calculate(ledger, state)))
    }

    /**
     * 所在的分頁顯示或離開畫面
     *
     * @param state 目前的狀態
     * @param isVisible 分頁是否在畫面上
     * @return 回到畫面而且離開期間略過了計算時重新計算
     */
    private fun changeVisibility(
        state: InsightsState,
        isVisible: Boolean,
    ): Next<InsightsState, InsightsIntent, InsightsOutput> {
        val tab = state.inputs.tab
        val changed = state.copy(inputs = state.inputs.copy(tab = tab.changingVisibility(isVisible)))
        return if (isVisible && tab.isCalculationDeferred) recalculate(changed) else Next(changed)
    }

    /**
     * 換成使用者選擇的期間；算完之前保留原本期間的統計
     *
     * @param state 目前的狀態
     * @param range 選擇的期間
     * @return 重新計算的結果；期間沒有改變時不計算
     */
    private fun selectRange(
        state: InsightsState,
        range: InsightsRange,
    ): Next<InsightsState, InsightsIntent, InsightsOutput> =
        if (range == state.selectedRange) Next(state) else recalculate(state.copy(selectedRange = range))

    /**
     * 畫面出現或使用者重試：上次讀取失敗時重新讀取訂單與開團，讀到過的內容以目前的時間重新計算
     *
     * @param state 目前的狀態
     * @param isCatchUpRunning 補算是否還在進行；是的話不重新啟動計算
     * @return 顯示讀取失敗時回到載入中，否則保留原本的內容
     */
    private fun refresh(
        state: InsightsState,
        isCatchUpRunning: Boolean,
    ): Next<InsightsState, InsightsIntent, InsightsOutput> {
        val content = if (state.content == InsightsContent.Failed) InsightsContent.Loading else state.content
        val shown = state.copy(
            content = content,
            inputs = state.inputs.copy(
                isReloadNeeded = false,
                tab = state.inputs.tab.changingVisibility(isVisible = true),
            ),
        )
        val next: Next<InsightsState, InsightsIntent, InsightsOutput> =
            if (isCatchUpRunning) Next(shown) else recalculate(shown)
        val reloads = if (state.inputs.isReloadNeeded) {
            listOf(
                reloadLedger<InsightsIntent>(
                    key = InsightsEffectKey.RELOAD,
                    sources = listOf(orders, campaigns),
                    loadFailed = InsightsLoadFailed,
                ),
            )
        } else {
            emptyList()
        }
        return Next(next.state, effects = next.effects + reloads)
    }

    /**
     * 開啟另一個畫面，狀態不變
     *
     * @param state 目前的狀態
     * @param destination 要開啟的畫面
     * @return 帶有導覽輸出的結果
     */
    private fun navigate(
        state: InsightsState,
        destination: Destination,
    ): Next<InsightsState, InsightsIntent, InsightsOutput> =
        Next(state, outputs = listOf(InsightsOutput.Navigate(destination)))

    /**
     * 讀取訂單或計算失敗後的狀態
     *
     * @param state 目前的狀態
     * @return 已經有內容時保持不變，否則是讀取失敗
     */
    private fun afterFailure(state: InsightsState): InsightsState = when (state.content) {
        is InsightsContent.Analytics, InsightsContent.Empty -> state
        InsightsContent.Loading, InsightsContent.Failed -> state.copy(content = InsightsContent.Failed)
    }

    /**
     * 訂閱會改變統計的全部來源
     *
     * @return 兩個訂閱的副作用
     */
    private fun observeEverything(): List<Effect<InsightsIntent>> = listOf(
        observeStatisticsLedger<InsightsIntent>(
            key = InsightsEffectKey.OBSERVE_LEDGER,
            orders = orders,
            campaigns = campaigns,
            loadFailed = InsightsLoadFailed,
            received = ::LedgerReceived,
        ),
        observeEnvironment<InsightsIntent>(
            key = InsightsEffectKey.OBSERVE_ENVIRONMENT,
            events = environmentEvents,
            changed = EnvironmentChanged,
        ),
    )

    /**
     * 在計算用的派送器計算統計；上一次還沒完成時取消它，畫面只會收到最新內容與期間的結果
     *
     * @param ledger 要計算的訂單與開團
     * @param state 提供期間與上一次曆法的狀態
     * @return 計算的副作用；沒有有效的曆法時回報失敗
     */
    private fun calculate(ledger: StatisticsLedger, state: InsightsState): Effect<InsightsIntent> =
        Effect.Run<InsightsIntent>(
            key = InsightsEffectKey.CALCULATE,
            cancelInFlight = true,
            failureIntent = InsightsCalculationFailed,
        ) {
            val moment = readLedgerMoment(clock, calendarSource, state.inputs.calendarSettings)
            if (moment == null) {
                emit(InsightsCalculationFailed)
            } else {
                val analytics = compute {
                    calculateAnalytics(ledger.orders, ledger.campaigns, state.selectedRange, moment, nameCollator)
                }
                emit(AnalyticsCalculated(analytics, moment.calendarSettings))
            }
        }
}
