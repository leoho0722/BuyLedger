package com.leoho.buyledger.ui.navigation

import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.shared.presentation.insights.InsightsOutput

/**
 * 分析分頁的導覽，目的地都在其他分頁
 *
 * @property navigate 開啟其他分頁也會用到的目的地
 */
class InsightsCoordinator(private val navigate: (Destination) -> Unit) {

    /**
     * 處理分析的輸出
     *
     * @param output 分析的 Store 送出的輸出
     */
    fun handle(output: InsightsOutput) {
        when (output) {
            is InsightsOutput.Navigate -> navigate(output.destination)
        }
    }
}
