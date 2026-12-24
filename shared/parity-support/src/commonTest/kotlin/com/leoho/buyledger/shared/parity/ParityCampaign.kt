@file:UseSerializers(CampaignStatusSerializer::class)

package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import kotlin.time.Instant
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseSerializers

/**
 * 開團在對照檔的形式，欄位意義見 [Campaign]
 *
 * 列舉寫成保存值，日期寫成 Unix 紀元起算的毫秒數
 *
 * @property id 開團的識別碼
 * @property name 開團名稱
 * @property openDateEpochMillis 開團日期
 * @property closeDateEpochMillis 結單日期；`null` 表示持續收單
 * @property status 收單狀態
 * @property settledDateEpochMillis 結團日期；`null` 表示尚未結團
 * @property notes 備註；沒有時為空字串
 */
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

    /**
     * 轉成公式使用的開團
     *
     * @return 欄位相同的 [Campaign]，日期由毫秒轉成 `Instant`，`null` 維持 `null`
     */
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
