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

    /**
     * 依目前時間套用結單日的自動停止收單，計算開團的狀態
     *
     * @param input 案例的輸入
     * @return 只含開團狀態的計算結果
     */
    override fun compute(input: Input): Expected {
        val campaign = input.campaign.toCampaign().evaluatingAutoClose(
            now = Instant.fromEpochMilliseconds(input.nowEpochMillis),
            calendar = parityCalendar(input.timeZone, input.firstWeekday),
        )
        return Expected(campaign.status)
    }

    /**
     * 案例的輸入
     *
     * @property campaign 要判斷的開團
     * @property firstWeekday 一週的第一天，1 是週日，2 是週一；判斷結單日時不讀取，只傳給 `LedgerCalendar`
     * @property nowEpochMillis 目前時間，Unix 紀元起算的毫秒數
     * @property timeZone 時區名稱，例如 `Asia/Taipei`，用來判斷結單日是哪一天
     */
    @Serializable
    class Input(
        val campaign: ParityCampaign,
        val firstWeekday: Int,
        val nowEpochMillis: Long,
        val timeZone: String,
    )

    /**
     * 計算結果，只有開團的狀態
     *
     * @property status 套用自動停止收單後的開團狀態
     */
    @Serializable
    class Expected(private val status: CampaignStatus)
}
