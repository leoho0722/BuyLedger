@file:UseSerializers(CampaignStatusSerializer::class)

package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.domain.evaluatingAutoClose
import kotlin.time.Instant
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseSerializers

/** 過了結單日的開團自動停止收單 */
internal object CampaignAutoCloseParity :
    ParitySubject<CampaignAutoCloseParity.Input, CampaignAutoCloseParity.Expected>(
        Input.serializer(),
        Expected.serializer(),
    ) {

    override fun compute(input: Input): Expected {
        val campaign = input.campaign.toCampaign().evaluatingAutoClose(
            now = Instant.fromEpochMilliseconds(input.nowEpochMillis),
            calendar = parityCalendar(input.timeZone, input.firstWeekday),
        )
        return Expected(campaign.status)
    }

    @Serializable
    class Input(
        val campaign: ParityCampaign,
        val firstWeekday: Int,
        val nowEpochMillis: Long,
        val timeZone: String,
    )

    @Serializable
    class Expected(private val status: CampaignStatus)
}
