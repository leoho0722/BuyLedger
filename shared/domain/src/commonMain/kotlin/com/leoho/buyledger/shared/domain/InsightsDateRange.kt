package com.leoho.buyledger.shared.domain

import kotlinx.datetime.DateTimeUnit

/**
 * 分析頁的趨勢期間
 *
 * @property length 期間長度，以 [unit] 計，也是走勢圖的段數
 * @property unit 期間長度與走勢圖每一段的單位
 */
public enum class InsightsDateRange(internal val length: Int, internal val unit: DateTimeUnit.DateBased) {

    /** 過去 30 天，逐日 */
    THIRTY_DAYS(length = 30, unit = DateTimeUnit.DAY),

    /** 過去 6 個月，逐月 */
    SIX_MONTHS(length = 6, unit = DateTimeUnit.MONTH),

    /** 過去 12 個月，逐月 */
    TWELVE_MONTHS(length = 12, unit = DateTimeUnit.MONTH),
}
