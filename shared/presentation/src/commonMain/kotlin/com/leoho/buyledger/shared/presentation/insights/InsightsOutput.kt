package com.leoho.buyledger.shared.presentation.insights

import com.leoho.buyledger.shared.presentation.Destination

/** 分析頁交給父層的輸出 */
public sealed interface InsightsOutput {

    /** 畫面出現或使用者重試，父層要讓其他畫面共用的資料也重新載入；分析頁自己的內容不靠它更新 */
    public data object RefreshRequested : InsightsOutput

    /**
     * 開啟另一個畫面
     *
     * @property destination 要開啟的畫面
     */
    public data class Navigate(val destination: Destination) : InsightsOutput
}
