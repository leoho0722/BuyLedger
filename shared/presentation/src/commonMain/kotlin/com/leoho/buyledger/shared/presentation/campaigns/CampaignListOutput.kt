package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.presentation.Destination

/** 開團清單交給父層處理的事 */
public sealed interface CampaignListOutput {

    /**
     * 開啟另一個畫面
     *
     * @property destination 要開啟的畫面
     */
    public data class Navigate(val destination: Destination) : CampaignListOutput

    /**
     * 開團已刪除，訂單上的名稱已一併移除；依名稱篩選訂單的畫面要跟著清掉
     *
     * @property name 資料庫實際移除的開團名稱
     */
    public data class CampaignDeleted(val name: String) : CampaignListOutput
}
