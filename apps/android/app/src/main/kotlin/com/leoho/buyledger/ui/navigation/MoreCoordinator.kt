package com.leoho.buyledger.ui.navigation

import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.shared.presentation.customers.CustomersOutput
import com.leoho.buyledger.shared.presentation.settings.SettingsOutput

/**
 * 更多分頁的導覽，入口清單之上最多一個工具
 *
 * @property backStack 這個分頁的返回堆疊
 * @property navigate 開啟其他分頁也會用到的目的地
 */
class MoreCoordinator(
    private val backStack: TabBackStack<AppScreenKey>,
    private val navigate: (Destination) -> Unit,
) {

    /**
     * 開啟一個工具，取代目前的工具；已經開著時保留
     *
     * @param tool 主檔、工具或設定的畫面
     */
    fun open(tool: AppScreenKey) {
        backStack.showAboveRoot(tool)
    }

    /** 開啟設定；已經開著時收掉它上面的畫面 */
    fun showSettings() {
        open(AppScreenKey.Settings)
    }

    /**
     * 處理客戶名單的輸出
     *
     * @param output 客戶名單的 Store 送出的輸出
     */
    fun handle(output: CustomersOutput) {
        when (output) {
            is CustomersOutput.Navigate -> navigate(output.destination)
        }
    }

    /**
     * 處理設定的輸出
     *
     * 語言與外觀由平台直接讀設定，不需要轉達；離開設定之後才送達的目的地不開啟
     *
     * @param output 設定的 Store 送出的輸出
     */
    fun handle(output: SettingsOutput) {
        when (output) {
            is SettingsOutput.Navigate ->
                if (backStack.entries.any { it.key == AppScreenKey.Settings }) navigate(output.destination)
        }
    }

    /** 資料不能再使用：回到入口清單 */
    internal fun reset() {
        backStack.popToRoot()
    }
}
