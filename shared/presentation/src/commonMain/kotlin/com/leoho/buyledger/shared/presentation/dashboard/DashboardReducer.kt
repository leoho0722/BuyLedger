package com.leoho.buyledger.shared.presentation.dashboard

import com.leoho.buyledger.shared.capabilities.AppEnvironmentEventBus
import com.leoho.buyledger.shared.capabilities.LedgerCalendarSource
import com.leoho.buyledger.shared.capabilities.PreferencesRepository
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.domain.activeOrderCount
import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.Next
import com.leoho.buyledger.shared.presentation.Reducer
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditSeed
import com.leoho.buyledger.shared.presentation.reloadLedger
import com.leoho.buyledger.shared.presentation.statistics.StatisticsInputs
import com.leoho.buyledger.shared.presentation.statistics.StatisticsLedger
import com.leoho.buyledger.shared.presentation.statistics.observeEnvironment
import com.leoho.buyledger.shared.presentation.statistics.observeStatisticsLedger
import com.leoho.buyledger.shared.presentation.statistics.readLedgerMoment
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.dropWhile
import kotlinx.coroutines.flow.map
import kotlin.time.Clock

/** 總覽頁副作用的鍵 */
internal enum class DashboardEffectKey : EffectKey {

    /** 訂閱訂單與開團的查詢，直到 Store 關閉 */
    OBSERVE_LEDGER,

    /** 訂閱月目標，直到 Store 關閉 */
    OBSERVE_MONTHLY_GOAL,

    /** 訂閱 App 的環境事件，直到 Store 關閉 */
    OBSERVE_ENVIRONMENT,

    /** 計算統計；內容、月目標或時間改變時取消上一次 */
    CALCULATE,

    /** 要求查詢重新讀取 */
    RELOAD,
}

/**
 * 總覽頁的邏輯：訂閱帳本、月目標與環境事件，任何一項改變時以當時的時間與曆法重新計算
 *
 * 所在的分頁離開畫面時，已經顯示的統計等回到畫面才重新計算；進行中的訂單筆數照常更新
 *
 * 訂閱與計算是不同的副作用：計算失敗時訂閱還在，之後的變更照常更新畫面
 *
 * @property orders 全部訂單的查詢
 * @property campaigns 全部開團的查詢
 * @property preferences 月目標的來源
 * @property environmentEvents App 共用的環境事件
 * @property clock 現在時間的來源
 * @property calendarSource 裝置曆法設定的來源
 * @property nameCollator 名稱的排序規則
 */
internal class DashboardReducer(
    private val orders: LedgerQuerySource<List<LedgerOrder>>,
    private val campaigns: LedgerQuerySource<List<Campaign>>,
    private val preferences: PreferencesRepository,
    private val environmentEvents: AppEnvironmentEventBus,
    private val clock: Clock,
    private val calendarSource: LedgerCalendarSource,
    private val nameCollator: NameCollator,
) : Reducer<DashboardState, DashboardIntent, DashboardOutput> {

    /**
     * 還沒有讀到帳本的狀態，月目標已經是保存的值
     *
     * @return 載入中
     */
    override fun initialState(): DashboardState = DashboardState(
        content = DashboardContent.Loading,
        activeOrderCount = 0,
        inputs = StatisticsInputs(),
        monthlyGoalTwd = preferences.current().monthlyProfitGoalTwd,
    )

    /**
     * 處理一個意圖
     *
     * @param state 目前的狀態
     * @param intent 要處理的意圖
     * @return 新的狀態、要啟動的副作用與要送出的輸出
     */
    override fun reduce(
        state: DashboardState,
        intent: DashboardIntent,
    ): Next<DashboardState, DashboardIntent, DashboardOutput> = when (intent) {
        Started -> Next(state, effects = observeEverything(state.monthlyGoalTwd))

        is LedgerReceived -> recalculate(
            state.copy(
                activeOrderCount = intent.ledger.orders.activeOrderCount(),
                inputs = state.inputs.copy(ledger = intent.ledger, isReloadNeeded = intent.isCampaignReadFailed),
            ),
        )

        is MonthlyGoalChanged -> recalculate(state.copy(monthlyGoalTwd = intent.goalTwd))

        EnvironmentChanged -> recalculate(state)

        is OverviewCalculated -> Next(
            state.copy(
                content = intent.overview,
                inputs = state.inputs.copy(
                    calendarSettings = intent.calendarSettings,
                    tab = state.inputs.tab.finishingCatchUp(),
                ),
            ),
        )

        DashboardLoadFailed -> Next(afterFailure(state.copy(inputs = state.inputs.copy(isReloadNeeded = true))))

        DashboardCalculationFailed ->
            Next(afterFailure(state.copy(inputs = state.inputs.copy(tab = state.inputs.tab.finishingCatchUp()))))

        DashboardIntent.ScreenAppeared -> refresh(state, isCatchUpRunning = state.inputs.tab.isCatchingUp)

        DashboardIntent.RetryRequested -> refresh(state, isCatchUpRunning = false)

        is DashboardIntent.TabVisibilityChanged -> changeVisibility(state, intent.isVisible)

        is DashboardIntent.CampaignTapped -> navigate(
            state,
            state.inputs.ledger?.destinationOfCampaign(intent.name) ?: Destination.AllCampaigns,
        )

        DashboardIntent.NewOrderTapped ->
            navigate(state, Destination.OrderForm(OrderEditSeed.New(campaignName = null)))

        DashboardIntent.AllOrdersTapped -> navigate(state, Destination.AllOrders)
    }

    /**
     * 以目前的帳本內容重新計算
     *
     * @param state 目前的狀態
     * @return 還沒讀到訂單時不計算；沒有任何訂單時直接換成首次使用的內容；不在畫面上而且已經有統計時取消進行中的
     * 計算並記下略過
     */
    private fun recalculate(state: DashboardState): Next<DashboardState, DashboardIntent, DashboardOutput> {
        val ledger = state.inputs.ledger ?: return Next(state)
        if (ledger.orders.isEmpty()) {
            return Next(
                state.copy(
                    content = DashboardContent.Onboarding,
                    inputs = state.inputs.copy(tab = state.inputs.tab.finishingCatchUp()),
                ),
                effects = listOf(Effect.Cancel(DashboardEffectKey.CALCULATE)),
            )
        }
        if (!state.inputs.tab.isVisible && state.content is DashboardContent.Overview) {
            return Next(
                state.copy(inputs = state.inputs.copy(tab = state.inputs.tab.deferringCalculation())),
                effects = listOf(Effect.Cancel(DashboardEffectKey.CALCULATE)),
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
        state: DashboardState,
        isVisible: Boolean,
    ): Next<DashboardState, DashboardIntent, DashboardOutput> {
        val tab = state.inputs.tab
        val changed = state.copy(inputs = state.inputs.copy(tab = tab.changingVisibility(isVisible)))
        return if (isVisible && tab.isCalculationDeferred) recalculate(changed) else Next(changed)
    }

    /**
     * 畫面出現或使用者重試：上次讀取失敗時重新讀取訂單與開團，讀到過的內容以目前的時間重新計算
     *
     * @param state 目前的狀態
     * @param isCatchUpRunning 補算是否還在進行；是的話不重新啟動計算
     * @return 顯示讀取失敗時回到載入中，否則保留原本的內容
     */
    private fun refresh(
        state: DashboardState,
        isCatchUpRunning: Boolean,
    ): Next<DashboardState, DashboardIntent, DashboardOutput> {
        val content = if (state.content == DashboardContent.Failed) DashboardContent.Loading else state.content
        val shown = state.copy(
            content = content,
            inputs = state.inputs.copy(
                isReloadNeeded = false,
                tab = state.inputs.tab.changingVisibility(isVisible = true),
            ),
        )
        val next: Next<DashboardState, DashboardIntent, DashboardOutput> =
            if (isCatchUpRunning) Next(shown) else recalculate(shown)
        val reloads = if (state.inputs.isReloadNeeded) {
            listOf(
                reloadLedger<DashboardIntent>(
                    key = DashboardEffectKey.RELOAD,
                    sources = listOf(orders, campaigns),
                    loadFailed = DashboardLoadFailed,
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
        state: DashboardState,
        destination: Destination,
    ): Next<DashboardState, DashboardIntent, DashboardOutput> =
        Next(state, outputs = listOf(DashboardOutput.Navigate(destination)))

    /**
     * 讀取訂單或計算失敗後的狀態
     *
     * @param state 目前的狀態
     * @return 已經有內容時保持不變，否則是讀取失敗
     */
    private fun afterFailure(state: DashboardState): DashboardState = when (state.content) {
        is DashboardContent.Overview, DashboardContent.Onboarding -> state
        DashboardContent.Loading, DashboardContent.Failed -> state.copy(content = DashboardContent.Failed)
    }

    /**
     * 訂閱會改變統計的全部來源
     *
     * @param monthlyGoalTwd 狀態裡目前的月目標
     * @return 三個訂閱的副作用
     */
    private fun observeEverything(monthlyGoalTwd: String): List<Effect<DashboardIntent>> = listOf(
        observeStatisticsLedger<DashboardIntent>(
            key = DashboardEffectKey.OBSERVE_LEDGER,
            orders = orders,
            campaigns = campaigns,
            loadFailed = DashboardLoadFailed,
            received = ::LedgerReceived,
        ),
        observeMonthlyGoal(monthlyGoalTwd),
        observeEnvironment<DashboardIntent>(
            key = DashboardEffectKey.OBSERVE_ENVIRONMENT,
            events = environmentEvents,
            changed = EnvironmentChanged,
        ),
    )

    /**
     * 訂閱月目標，其他設定改變時不回報
     *
     * @param knownGoalTwd 狀態裡目前的月目標，和它相同的第一個值不回報
     * @return 訂閱的副作用
     */
    private fun observeMonthlyGoal(knownGoalTwd: String): Effect<DashboardIntent> = Effect.Run<DashboardIntent>(
        key = DashboardEffectKey.OBSERVE_MONTHLY_GOAL,
        cancelInFlight = false,
        failureIntent = null,
    ) {
        preferences.preferences
            .map { it.monthlyProfitGoalTwd }
            .distinctUntilChanged()
            .dropWhile { it == knownGoalTwd }
            .collect { emit(MonthlyGoalChanged(it)) }
    }

    /**
     * 在計算用的派送器計算統計；上一次還沒完成時取消它，畫面只會收到最新內容的結果
     *
     * @param ledger 要計算的訂單與開團
     * @param state 提供月目標與上一次曆法的狀態
     * @return 計算的副作用；沒有有效的曆法時回報失敗
     */
    private fun calculate(ledger: StatisticsLedger, state: DashboardState): Effect<DashboardIntent> =
        Effect.Run<DashboardIntent>(
            key = DashboardEffectKey.CALCULATE,
            cancelInFlight = true,
            failureIntent = DashboardCalculationFailed,
        ) {
            val moment = readLedgerMoment(clock, calendarSource, state.inputs.calendarSettings)
            if (moment == null) {
                emit(DashboardCalculationFailed)
            } else {
                val overview = compute {
                    calculateOverview(ledger.orders, ledger.campaigns, state.monthlyGoalTwd, moment, nameCollator)
                }
                emit(OverviewCalculated(overview, moment.calendarSettings))
            }
        }
}
