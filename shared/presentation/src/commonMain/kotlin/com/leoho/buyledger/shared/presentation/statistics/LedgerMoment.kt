package com.leoho.buyledger.shared.presentation.statistics

import com.leoho.buyledger.shared.capabilities.LedgerCalendarSettings
import com.leoho.buyledger.shared.capabilities.LedgerCalendarSource
import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import com.leoho.buyledger.shared.presentation.EffectScope
import kotlin.time.Clock
import kotlin.time.Instant

/**
 * 一次計算採用的時間與曆法
 *
 * @property now 現在時間
 * @property calendarSettings 平台回報的曆法設定，時區識別碼照平台的寫法
 * @property calendar 由 [calendarSettings] 建立的日曆
 */
internal class LedgerMoment(
    val now: Instant,
    val calendarSettings: LedgerCalendarSettings,
    val calendar: LedgerCalendar,
)

/**
 * 讀取現在時間與曆法，每次計算前呼叫
 *
 * 平台回報的時區查不到或週起始日無效時記錄一次，沿用上一次有效的設定，不改用 UTC
 *
 * @param clock 現在時間的來源
 * @param calendarSource 曆法設定的來源
 * @param lastValidSettings 上一次計算採用的設定；還沒計算過時為 `null`
 * @return 這次計算採用的時間與曆法；沒有任何有效的設定時為 `null`
 */
internal fun EffectScope<*>.readLedgerMoment(
    clock: Clock,
    calendarSource: LedgerCalendarSource,
    lastValidSettings: LedgerCalendarSettings?,
): LedgerMoment? {
    val now = clock.now()
    val current = calendarSource.current()
    val currentCalendar = current.makeCalendar()
    if (currentCalendar != null) return LedgerMoment(now, current, currentCalendar)

    reportLoadFailure("InvalidCalendar")
    if (lastValidSettings == null) return null
    val lastValidCalendar = lastValidSettings.makeCalendar() ?: return null
    return LedgerMoment(now, lastValidSettings, lastValidCalendar)
}

/**
 * 由平台的設定建立日曆
 *
 * @return 建立好的日曆；設定無效時為 `null`
 */
private fun LedgerCalendarSettings.makeCalendar(): LedgerCalendar? = LedgerCalendar.from(timeZoneId, firstWeekday)
