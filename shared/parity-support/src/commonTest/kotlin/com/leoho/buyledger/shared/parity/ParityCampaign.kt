@file:UseSerializers(CampaignStatusSerializer::class)

package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import kotlin.time.Instant
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseSerializers

/** 開團在對照檔的形式，欄位意義見 [Campaign] */
@Serializable
internal class ParityCampaign(
    private val id: String,
    private val name: String,
    private val openDateEpochMillis: Long,
    private val closeDateEpochMillis: Long?,
    private val status: CampaignStatus,
    private val settledDateEpochMillis: Long?,
    private val notes: String,
) {

    /** 轉成公式使用的開團 */
    fun toCampaign() = Campaign(
        id = id,
        name = name,
        openDate = Instant.fromEpochMilliseconds(openDateEpochMillis),
        closeDate = closeDateEpochMillis?.let(Instant::fromEpochMilliseconds),
        status = status,
        settledDate = settledDateEpochMillis?.let(Instant::fromEpochMilliseconds),
        notes = notes,
    )
}
