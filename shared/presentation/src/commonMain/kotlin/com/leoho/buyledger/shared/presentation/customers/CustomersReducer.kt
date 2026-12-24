package com.leoho.buyledger.shared.presentation.customers

import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.domain.CustomerRow
import com.leoho.buyledger.shared.domain.CustomerRows
import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.Next
import com.leoho.buyledger.shared.presentation.Reducer
import com.leoho.buyledger.shared.presentation.observeLedger
import com.leoho.buyledger.shared.presentation.reloadLedger

/** 客戶頁副作用的鍵 */
internal enum class CustomersEffectKey : EffectKey {

    /** 訂閱訂單的查詢，直到 Store 關閉 */
    OBSERVE_ORDERS,

    /** 把訂單彙總成客戶列；新的訂單到達時取消上一次 */
    BUILD_CUSTOMERS,

    /** 要求查詢重新讀取 */
    RELOAD_ORDERS,
}

/**
 * 客戶頁的邏輯：訂閱訂單的查詢，把訂單彙總成客戶列
 *
 * 訂閱與彙總是兩個副作用：彙總失敗時訂閱還在，重試與之後的帳本變更照常更新畫面
 *
 * @property orders 全部訂單的查詢
 * @property nameCollator 客戶名稱的排序規則
 */
internal class CustomersReducer(
    private val orders: LedgerQuerySource<List<LedgerOrder>>,
    private val nameCollator: NameCollator,
) : Reducer<CustomersState, CustomersIntent, CustomersOutput> {

    /**
     * 還沒有讀到訂單的狀態
     *
     * @return 載入中
     */
    override fun initialState(): CustomersState = CustomersState(CustomersContent.Loading)

    /**
     * 處理一個意圖
     *
     * @param state 目前的狀態
     * @param intent 要處理的意圖
     * @return 新的狀態、要啟動的副作用與要送出的輸出
     */
    override fun reduce(
        state: CustomersState,
        intent: CustomersIntent,
    ): Next<CustomersState, CustomersIntent, CustomersOutput> = when (intent) {
        Started -> Next(
            state,
            effects = listOf(
                observeLedger<List<LedgerOrder>, CustomersIntent>(
                    key = CustomersEffectKey.OBSERVE_ORDERS,
                    source = orders,
                    loadFailed = CustomersLoadFailed,
                    received = ::OrdersReceived,
                ),
            ),
        )
        is OrdersReceived -> Next(state, effects = listOf(buildCustomers(intent.orders)))
        is CustomersLoaded -> Next(CustomersState(CustomersContent.Loaded(intent.customers)))
        CustomersLoadFailed -> Next(afterLoadFailure(state))
        CustomersIntent.RetryRequested -> Next(
            // 按下重試之前可能已經讀到新的內容，這時保留它
            if (state.content is CustomersContent.Loaded) state else CustomersState(CustomersContent.Loading),
            effects = listOf(
                reloadLedger<CustomersIntent>(CustomersEffectKey.RELOAD_ORDERS, listOf(orders), CustomersLoadFailed),
            ),
        )
        is CustomersIntent.CustomerTapped -> Next(
            state,
            outputs = listOf(CustomersOutput.Navigate(Destination.OrdersOfCustomer(intent.name))),
        )
    }

    /**
     * 讀取或彙總失敗後的狀態
     *
     * @param state 目前的狀態
     * @return 已經有內容時保持不變，否則是讀取失敗
     */
    private fun afterLoadFailure(state: CustomersState): CustomersState =
        if (state.content is CustomersContent.Loaded) state else CustomersState(CustomersContent.Failed)

    /**
     * 在計算用的派送器彙總客戶列；上一次還沒完成時取消它，畫面只會收到最新訂單的結果
     *
     * @param snapshot 要彙總的訂單
     * @return 彙總的副作用
     */
    private fun buildCustomers(snapshot: List<LedgerOrder>): Effect<CustomersIntent> = Effect.Run<CustomersIntent>(
        key = CustomersEffectKey.BUILD_CUSTOMERS,
        cancelInFlight = true,
        failureIntent = CustomersLoadFailed,
    ) {
        val customers = compute { CustomerRows.build(snapshot, nameCollator).map { it.toItem() } }
        emit(CustomersLoaded(customers))
    }
}

/**
 * 轉成畫面狀態的一列
 *
 * @return 金額是正規化字串、日期是毫秒的 [CustomerItem]
 */
private fun CustomerRow.toItem(): CustomerItem = CustomerItem(
    name = name,
    initials = initials,
    tier = tier,
    orderCount = orderCount,
    totalSpent = CanonicalDecimal.format(totalSpent),
    lastOrderEpochMillis = lastOrderDate.toEpochMilliseconds(),
)
