package com.leoho.buyledger.shared.presentation.statistics

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.data.LedgerQueryResult
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.EffectKey

/**
 * 訂閱訂單與開團的查詢直到 Store 關閉，兩者讀到同一個變更序號時回報成一個意圖
 *
 * @param I 意圖的型別
 * @param key 訂閱的鍵
 * @param orders 全部訂單的查詢
 * @param campaigns 全部開團的查詢
 * @param loadFailed 訂單讀取失敗時要處理的意圖，同一份失敗結果只回報一次
 * @param received 由讀到的內容建立意圖；開團讀取失敗時帶著上一次讀到的開團
 * @return 訂閱的副作用
 */
internal fun <I : Any> observeStatisticsLedger(
    key: EffectKey,
    orders: LedgerQuerySource<List<LedgerOrder>>,
    campaigns: LedgerQuerySource<List<Campaign>>,
    loadFailed: I,
    received: (ledger: StatisticsLedger, isCampaignReadFailed: Boolean) -> I,
): Effect<I> = Effect.Run<I>(key = key, cancelInFlight = false, failureIntent = loadFailed) {
    var reportedFailure: LedgerQueryResult<List<LedgerOrder>>? = null
    collectLedgerReads(orders, campaigns) { orderRead, campaignRead ->
        when (val content = orderRead.content) {
            is PersistenceResult.Success ->
                emit(received(StatisticsLedger(content.value, campaignRead.campaigns.orEmpty()), campaignRead.isFailed))

            // 重試時開團可能先到，舊的訂單失敗不可以再回報一次
            is PersistenceResult.Failure -> if (orderRead !== reportedFailure) {
                reportedFailure = orderRead
                emit(loadFailed)
            }
        }
    }
}
