package com.leoho.buyledger.shared.presentation

/**
 * 常駐分頁的 Store 要不要立刻計算畫面內容
 *
 * 分頁離開畫面之後仍收下新的帳本內容，但不計算；回到畫面時才以最新的內容計算一次，稱為補算
 *
 * @property isVisible 所在的分頁是否在畫面上；平台沒有告知之前視為在畫面上
 * @property isCalculationDeferred 離開畫面的期間是否略過了計算
 * @property isCatchingUp 補算是否還沒完成；這段期間畫面出現時不重新啟動計算
 */
internal data class ResidentTabActivity(
    val isVisible: Boolean = true,
    val isCalculationDeferred: Boolean = false,
    val isCatchingUp: Boolean = false,
) {

    /**
     * 分頁顯示或離開畫面，包含平台告知與畫面出現
     *
     * @param isVisible 分頁是否在畫面上
     * @return 顯示時不再有略過的計算，略過過的改記為補算中；離開時保留先前的紀錄
     */
    fun changingVisibility(isVisible: Boolean): ResidentTabActivity = if (isVisible) {
        ResidentTabActivity(isCatchingUp = isCalculationDeferred || isCatchingUp)
    } else {
        copy(isVisible = false)
    }

    /**
     * 離開畫面時略過一次計算
     *
     * 呼叫端同時取消進行中的計算，所以補算也不再進行
     *
     * @return 記下略過的紀錄
     */
    fun deferringCalculation(): ResidentTabActivity = copy(isCalculationDeferred = true, isCatchingUp = false)

    /**
     * 計算有了結果、失敗，或不必再算
     *
     * @return 沒有進行中的補算
     */
    fun finishingCatchUp(): ResidentTabActivity = copy(isCatchingUp = false)
}
