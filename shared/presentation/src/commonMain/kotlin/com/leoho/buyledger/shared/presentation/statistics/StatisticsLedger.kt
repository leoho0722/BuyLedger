package com.leoho.buyledger.shared.presentation.statistics

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.presentation.Destination

/**
 * 同一個帳本變更序號讀到的訂單與開團
 *
 * 狀態每次改變都逐欄比對，所以只比較清單是不是同一個實例；文字只寫筆數，不帶客戶資料
 *
 * @property orders 全部訂單
 * @property campaigns 全部開團，依開團清單的順序；一次都沒有讀到時是空清單
 */
internal class StatisticsLedger(val orders: List<LedgerOrder>, val campaigns: List<Campaign>) {

    /**
     * 點選開團之後要開啟的畫面
     *
     * @param name 畫面上的開團名稱，以 [nameKey] 比對
     * @return 這個開團的詳情；帳本已經沒有這個名稱的開團時為開團清單
     */
    fun destinationOfCampaign(name: String): Destination {
        val key = nameKey(name)
        val campaign = campaigns.firstOrNull { nameKey(it.name) == key } ?: return Destination.AllCampaigns
        return Destination.CampaignDetail(campaign.id)
    }

    /**
     * 兩個清單都是同一個實例時相等
     *
     * @param other 比較的對象
     * @return 相等時為 `true`
     */
    override fun equals(other: Any?): Boolean =
        other is StatisticsLedger && orders === other.orders && campaigns === other.campaigns

    /**
     * 由兩個清單的筆數算出，不走訪清單
     *
     * @return 雜湊值
     */
    override fun hashCode(): Int = 31 * orders.size + campaigns.size

    /**
     * 只寫出兩個清單的筆數
     *
     * @return 不含訂單與開團內容的文字
     */
    override fun toString(): String = "StatisticsLedger(orders=${orders.size}, campaigns=${campaigns.size})"
}
