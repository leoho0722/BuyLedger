package com.leoho.buyledger.shared.domain

import kotlinx.datetime.DateTimeUnit

/** 分析頁的趨勢期間 */
public enum class InsightsDateRange(internal val length: Int, internal val unit: DateTimeUnit.DateBased) {

    /** 過去 30 天，逐日 */
    THIRTY_DAYS(length = 30, unit = DateTimeUnit.DAY),

    /** 過去 6 個月，逐月 */
    SIX_MONTHS(length = 6, unit = DateTimeUnit.MONTH),

    /** 過去 12 個月，逐月 */
    TWELVE_MONTHS(length = 12, unit = DateTimeUnit.MONTH),
}
