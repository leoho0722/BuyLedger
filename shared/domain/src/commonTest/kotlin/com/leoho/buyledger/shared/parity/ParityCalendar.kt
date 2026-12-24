package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import kotlinx.datetime.TimeZoneContext

/**
 * 依對照檔的設定建立 [LedgerCalendar]
 *
 * @param timeZone 對照檔指定的時區名稱，例如 `Asia/Taipei`
 * @param firstWeekday 對照檔指定的一週起始日，編號同 Swift 的 `Calendar`：1 是週日，2 是週一
 * @return 以 [timeZone] 與 [firstWeekday] 建立的 [LedgerCalendar]
 */
internal fun parityCalendar(timeZone: String, firstWeekday: Int) =
    LedgerCalendar(timeZone = TimeZoneContext.System.get(timeZone), firstWeekday = firstWeekday)
