package com.leoho.buyledger.ui.navigation

import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.shared.presentation.dashboard.DashboardOutput

/**
 * 總覽分頁的導覽，目的地都在其他分頁
 *
 * @property navigate 開啟其他分頁也會用到的目的地
 */
class DashboardCoordinator(private val navigate: (Destination) -> Unit) {

    /**
     * 處理總覽的輸出
     *
     * @param output 總覽的 Store 送出的輸出
     */
    fun handle(output: DashboardOutput) {
        when (output) {
            is DashboardOutput.Navigate -> navigate(output.destination)
        }
    }
}
