package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import kotlin.time.Instant
import kotlinx.datetime.DateTimeUnit

/** 結單日過了就把收單中的開團改為已停止收單；結單日當天仍在收單，沒有結單日時不變 */
public fun Campaign.evaluatingAutoClose(now: Instant, calendar: LedgerCalendar): Campaign {
    val lastDay = closeDate?.let(calendar::localDate)
    if (status != CampaignStatus.ONGOING || lastDay == null) return this

    val closingTime = calendar.adding(1, DateTimeUnit.DAY, calendar.startOfDay(lastDay))
    return if (now >= closingTime) copy(status = CampaignStatus.CLOSED) else this
}
