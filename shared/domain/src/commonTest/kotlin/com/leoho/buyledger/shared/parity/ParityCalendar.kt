package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import kotlinx.datetime.TimeZoneContext

/** 對照檔指定的時區與一週起始日 */
internal fun parityCalendar(timeZone: String, firstWeekday: Int) =
    LedgerCalendar(timeZone = TimeZoneContext.System.get(timeZone), firstWeekday = firstWeekday)
