package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import kotlin.time.Instant
import kotlinx.datetime.DateTimeUnit

/**
 * 結單日過了就把收單中的開團改為已停止收單
 *
 * 結單日當天仍在收單，[calendar] 的時區到隔天才停止
 *
 * @param now 目前時間
 * @param calendar 判斷結單日是哪一天的時區
 * @return 改為已停止收單的開團；沒有結單日、不是收單中或結單日還沒過時是原本的開團
 */
public fun Campaign.evaluatingAutoClose(now: Instant, calendar: LedgerCalendar): Campaign {
    val lastDay = closeDate?.let(calendar::localDate)
    if (status != CampaignStatus.ONGOING || lastDay == null) return this

    val closingTime = calendar.adding(1, DateTimeUnit.DAY, calendar.startOfDay(lastDay))
    return if (now >= closingTime) copy(status = CampaignStatus.CLOSED) else this
}
