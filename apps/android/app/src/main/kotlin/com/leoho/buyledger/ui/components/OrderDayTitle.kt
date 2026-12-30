package com.leoho.buyledger.ui.components

import androidx.compose.runtime.Composable
import androidx.compose.ui.res.stringResource
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.OrderDayKind
import com.leoho.buyledger.ui.format.DateStyle
import com.leoho.buyledger.ui.format.currentLocale
import com.leoho.buyledger.ui.format.formatDate
import java.time.ZoneId

/**
 * 一段訂單的日期標題；今天與昨天由 Store 判斷
 *
 * @param dayKind 這一天和今天的關係
 * @param dayStartEpochMillis 這一天開始的時間 (Unix 毫秒)
 * @param timeZone 顯示日期的時區；不認得時為 `null`，日期顯示「—」
 * @return 例如「今天」或「12月24日週四」
 */
@Composable
fun orderDayTitle(
    dayKind: OrderDayKind,
    dayStartEpochMillis: Long,
    timeZone: ZoneId?,
): String = when (dayKind) {
    OrderDayKind.TODAY -> stringResource(R.string.common_date_today)
    OrderDayKind.YESTERDAY -> stringResource(R.string.common_date_yesterday)
    OrderDayKind.SAME_YEAR -> formatDate(dayStartEpochMillis, DateStyle.DAY_TITLE, timeZone, currentLocale)
    OrderDayKind.OTHER_YEAR -> formatDate(dayStartEpochMillis, DateStyle.DAY_TITLE_WITH_YEAR, timeZone, currentLocale)
}
