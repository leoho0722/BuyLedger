package com.leoho.buyledger.platform

import com.leoho.buyledger.shared.capabilities.LedgerCalendarSettings
import com.leoho.buyledger.shared.capabilities.LedgerCalendarSource
import java.time.ZoneId
import kotlinx.coroutines.flow.StateFlow

/**
 * 裝置目前的時區與一週的第一天；使用者可能在 App 執行中更改，所以每次重新讀取
 *
 * @property timeZone 裝置目前的時區，和畫面顯示日期時使用同一個
 * @property firstWeekday 讀取裝置的一週第一天，1 是週日到 7 是週六，不可等待
 */
class DeviceCalendarSource(
    private val timeZone: StateFlow<ZoneId>,
    private val firstWeekday: () -> Int,
) : LedgerCalendarSource {

    /**
     * 重新讀取設定
     *
     * @return 目前的時區與週起始日
     */
    override fun current(): LedgerCalendarSettings = LedgerCalendarSettings(timeZone.value.id, firstWeekday())
}
