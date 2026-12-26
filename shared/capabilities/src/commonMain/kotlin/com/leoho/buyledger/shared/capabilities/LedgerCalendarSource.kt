package com.leoho.buyledger.shared.capabilities

/**
 * 裝置目前的曆法設定
 *
 * @property timeZoneId 時區識別碼，例如 `Asia/Taipei`
 * @property firstWeekday 一週的第一天，1 是週日到 7 是週六
 */
public data class LedgerCalendarSettings(val timeZoneId: String, val firstWeekday: Int)

/** 平台回報曆法設定的能力 */
public interface LedgerCalendarSource {

    /**
     * 讀取目前的設定；使用者可能在 App 執行中更改，每次計算時重新讀取
     *
     * 可能在任何執行緒呼叫，包含主執行緒，實作不可等待或切換 actor
     *
     * @return 目前的時區與週起始日
     */
    public fun current(): LedgerCalendarSettings
}
