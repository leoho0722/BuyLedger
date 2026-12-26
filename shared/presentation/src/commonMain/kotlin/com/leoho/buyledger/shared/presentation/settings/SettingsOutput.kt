package com.leoho.buyledger.shared.presentation.settings

import com.leoho.buyledger.shared.capabilities.Preferences
import com.leoho.buyledger.shared.presentation.Destination

/** 設定頁交給父層的輸出 */
public sealed interface SettingsOutput {

    /**
     * 開啟另一個畫面
     *
     * @property destination 要開啟的畫面
     */
    public data class Navigate(val destination: Destination) : SettingsOutput

    /**
     * 使用者修改了設定
     *
     * 和修改同時送出，寫入接著進行，設定頁關閉也會完成
     *
     * @property preferences 修改後的整份設定
     */
    public data class PreferencesChanged(val preferences: Preferences) : SettingsOutput
}
