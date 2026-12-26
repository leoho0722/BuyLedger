package com.leoho.buyledger.shared.data.records

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.data.RawCampaign
import com.leoho.buyledger.shared.data.toRawCampaign
import kotlin.time.Duration
import kotlin.time.Instant

/**
 * 比對資料庫的開團和呼叫端編輯前讀到的內容，兩者不同代表開團已經在別處改過
 *
 * @param dateTolerance 日期相差在這個範圍內視為相同；平台的日期換算會有誤差時才大於 0
 */
internal class CampaignBaseComparison(dateTolerance: Duration) {

    /** 視為相同的日期最多相差多少毫秒 */
    private val toleranceMillis = dateTolerance.inWholeMilliseconds

    /**
     * 檢查開團是否還是呼叫端讀到的內容；名稱以 [nameKey] 比對
     *
     * @param stored 資料庫目前的開團
     * @param base 呼叫端編輯前讀到的開團
     * @return 全部欄位都相同時為 `true`
     */
    fun isUnchanged(stored: Campaign, base: Campaign): Boolean =
        isSameDate(stored.openDate, base.openDate) &&
            isSameDate(stored.closeDate, base.closeDate) &&
            isSameDate(stored.settledDate, base.settledDate) &&
            stored.comparableContent() == base.comparableContent()

    /**
     * 使用者沒有改的日期沿用資料庫的值，原樣存回時內容才不會變
     *
     * @param campaign 要寫入的開團
     * @param stored 資料庫目前的開團
     * @return 可以取代 [stored] 的開團
     */
    fun preservingStoredForm(campaign: Campaign, stored: Campaign): Campaign = campaign.copy(
        openDate = if (isSameDate(campaign.openDate, stored.openDate)) stored.openDate else campaign.openDate,
        closeDate = if (isSameDate(campaign.closeDate, stored.closeDate)) stored.closeDate else campaign.closeDate,
        settledDate = if (isSameDate(campaign.settledDate, stored.settledDate)) {
            stored.settledDate
        } else {
            campaign.settledDate
        },
    )

    /**
     * 比對兩個日期
     *
     * @param first 其中一個日期
     * @param second 另一個日期
     * @return 兩者都沒有，或相差在容許的範圍內時為 `true`
     */
    private fun isSameDate(first: Instant?, second: Instant?): Boolean =
        if (first == null || second == null) {
            first == second
        } else {
            (first - second).absoluteValue.inWholeMilliseconds <= toleranceMillis
        }

    /**
     * 轉成可以直接比較的內容
     *
     * @return 日期以外的內容，名稱換成比對用的寫法；日期另外比對
     */
    private fun Campaign.comparableContent(): RawCampaign = toRawCampaign().copy(
        name = nameKey(name),
        openDateEpochMillis = 0,
        closeDateEpochMillis = null,
        settledDateEpochMillis = null,
    )
}
