package com.leoho.buyledger.shared.presentation.statistics

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.data.LedgerQueryResult
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.EffectScope
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.onEach

/**
 * 訂閱訂單與開團的查詢直到 Store 關閉，兩者讀到同一個變更序號時回報成一個意圖
 *
 * 開團改名同時改訂單與開團，只用其中一份新結果計算會混到舊內容。帳本改變後兩個查詢都重讀，序號一定追得上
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
    var lastCampaigns = emptyList<Campaign>()
    var reportedFailure: LedgerQueryResult<List<LedgerOrder>>? = null
    // 在合併之前記錄，序號不同而略過的失敗才不會漏掉
    val orderReads = orders.results.onEach { reportReadFailure("orders", it) }
    val campaignReads = campaigns.results
        .onEach { reportReadFailure("campaigns", it) }
        .map { result ->
            val content = result.content
            if (content is PersistenceResult.Success) lastCampaigns = content.value
            CampaignRead(result.changeSequence, lastCampaigns, isFailed = content is PersistenceResult.Failure)
        }
    combine(orderReads, campaignReads) { orderRead, campaignRead -> orderRead to campaignRead }
        .collect { (orderRead, campaignRead) ->
            if (orderRead.changeSequence != campaignRead.changeSequence) return@collect
            when (val content = orderRead.content) {
                is PersistenceResult.Success ->
                    emit(received(StatisticsLedger(content.value, campaignRead.campaigns), campaignRead.isFailed))
                // 重試時開團可能先到，舊的訂單失敗不可以再回報一次
                is PersistenceResult.Failure -> if (orderRead !== reportedFailure) {
                    reportedFailure = orderRead
                    emit(loadFailed)
                }
            }
        }
}

/**
 * 讀取失敗時記錄查詢名稱與失敗的種類；失敗的內容可能帶有名稱，不記錄
 *
 * @param query 查詢的名稱
 * @param result 一次讀取結果
 */
private fun EffectScope<*>.reportReadFailure(query: String, result: LedgerQueryResult<*>) {
    val content = result.content
    if (content is PersistenceResult.Failure) reportLoadFailure("$query，${content.failure::class.simpleName}")
}

/**
 * 一次開團讀取
 *
 * @property changeSequence 這次讀取的變更序號
 * @property campaigns 這次讀到的開團；這次失敗時是上一次讀到的，一次都沒有成功時是空清單
 * @property isFailed 這次讀取是否失敗
 */
private class CampaignRead(val changeSequence: Long, val campaigns: List<Campaign>, val isFailed: Boolean)
