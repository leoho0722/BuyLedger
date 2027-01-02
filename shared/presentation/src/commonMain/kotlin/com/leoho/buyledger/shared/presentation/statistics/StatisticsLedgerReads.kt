package com.leoho.buyledger.shared.presentation.statistics

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.data.LedgerQueryResult
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.presentation.EffectScope
import com.leoho.buyledger.shared.presentation.faultCode
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.onEach

/**
 * 一次開團讀取
 *
 * @property result 這次讀取的結果，用來判斷同一次失敗是否已經處理過
 * @property campaigns 這次讀到的開團；這次失敗時是上一次讀到的，一次都沒有成功時為 `null`
 */
internal class CampaignRead(val result: LedgerQueryResult<List<Campaign>>, val campaigns: List<Campaign>?) {

    /** 這次讀取是否失敗 */
    val isFailed: Boolean
        get() = result.content is PersistenceResult.Failure
}

/**
 * 持續讀取訂單與開團，兩者讀到同一個變更序號時交給 [onRead]，讀取失敗時記錄下來
 *
 * 開團改名同時改訂單與開團，只用其中一份新結果計算會混到舊內容。帳本改變後兩個查詢都重讀，序號一定追得上
 *
 * @param orders 全部訂單的查詢
 * @param campaigns 全部開團的查詢
 * @param onRead 處理同一個變更序號的兩份結果；重試時其中一份可能先到，另一份仍是上一次的結果
 */
internal suspend fun EffectScope<*>.collectLedgerReads(
    orders: LedgerQuerySource<List<LedgerOrder>>,
    campaigns: LedgerQuerySource<List<Campaign>>,
    onRead: suspend (orderRead: LedgerQueryResult<List<LedgerOrder>>, campaignRead: CampaignRead) -> Unit,
) {
    var lastCampaigns: List<Campaign>? = null
    // 在合併之前記錄，序號不同而略過的失敗才不會漏掉
    val orderReads = orders.results.onEach { reportReadFailure("orders", it) }
    val campaignReads = campaigns.results
        .onEach { reportReadFailure("campaigns", it) }
        .map { result ->
            val content = result.content
            if (content is PersistenceResult.Success) lastCampaigns = content.value
            CampaignRead(result, lastCampaigns)
        }
    combine(orderReads, campaignReads) { orderRead, campaignRead -> orderRead to campaignRead }
        .collect { (orderRead, campaignRead) ->
            if (orderRead.changeSequence == campaignRead.result.changeSequence) onRead(orderRead, campaignRead)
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
    if (content is PersistenceResult.Failure) reportLoadFailure("$query，${content.failure.faultCode}")
}
