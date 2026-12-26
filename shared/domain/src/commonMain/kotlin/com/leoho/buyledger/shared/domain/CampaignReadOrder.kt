package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.compareCodePoints

/** 開團的顯示順序，讀取開團時也用它：開團日期由新到舊，日期相同時依編號 */
public object CampaignReadOrder : Comparator<Campaign> {

    /**
     * 比較兩個開團的排列順序
     *
     * @param a 一個開團
     * @param b 另一個開團
     * @return [a] 排在前面時為負數、排在後面時為正數，日期與編號都相同時為 0
     */
    override fun compare(a: Campaign, b: Campaign): Int {
        val dateOrder = b.openDate.compareTo(a.openDate)
        return if (dateOrder != 0) dateOrder else compareCodePoints(a.id, b.id)
    }
}
