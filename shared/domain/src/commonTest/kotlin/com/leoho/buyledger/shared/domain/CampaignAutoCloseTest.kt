package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Instant
import kotlinx.datetime.TimeZoneContext

/** 開團自動停止收單的單元測試；其他時區與狀態由 `campaign-auto-close` 對照檔驗證 */
class CampaignAutoCloseTest {

    // spectra-scenario: kmp-shared-module / A campaign on the day after its close date
    /** 驗證結單日當天的最後一秒仍在收單，台北時間隔天 00:00 停止收單 */
    @Test
    fun evaluatingAutoClose_結單日當天與隔天零點_隔天才停止收單() {
        // Given
        val campaign = Campaign(
            id = "1",
            name = "Spring",
            openDate = Instant.parse("2026-11-01T04:00:00Z"),
            closeDate = Instant.parse("2026-12-01T04:00:00Z"),
            status = CampaignStatus.ONGOING,
            settledDate = null,
            notes = "",
        )
        val calendar = LedgerCalendar(TimeZoneContext.System.get("Asia/Taipei"), firstWeekday = 1)
        val times = listOf("2026-12-01T15:59:59Z", "2026-12-01T16:00:00Z").map(Instant::parse)

        // When
        val statuses = times.map { campaign.evaluatingAutoClose(now = it, calendar).status }

        // Then
        assertEquals(listOf(CampaignStatus.ONGOING, CampaignStatus.CLOSED), statuses)
    }

    // spectra-scenario: campaign-management / Previously mis-closed campaign does not auto-revert / transition evaluation at day granularity
    /** 驗證只有收單中而且結單日已過的開團改為停止收單，已停止收單的不會改回收單中 */
    @Test
    fun evaluatingAutoClose_各種狀態與結單日_只停止結單日已過的開團() {
        // Given：台北時間 2026-05-12 12:00
        val now = Instant.parse("2026-05-12T04:00:00Z")
        val calendar = LedgerCalendar(TimeZoneContext.System.get("Asia/Taipei"), firstWeekday = 1)
        val cases = listOf(
            Triple(CampaignStatus.ONGOING, "2026-05-11T15:59:59Z", CampaignStatus.CLOSED),
            Triple(CampaignStatus.ONGOING, "2026-05-11T16:00:00Z", CampaignStatus.ONGOING),
            Triple(CampaignStatus.ONGOING, "2026-05-12T15:00:00Z", CampaignStatus.ONGOING),
            Triple(CampaignStatus.ONGOING, "2026-05-12T16:00:00Z", CampaignStatus.ONGOING),
            Triple(CampaignStatus.ONGOING, null, CampaignStatus.ONGOING),
            Triple(CampaignStatus.CLOSED, "2026-05-11T15:59:59Z", CampaignStatus.CLOSED),
            Triple(CampaignStatus.CLOSED, "2026-05-12T04:00:00Z", CampaignStatus.CLOSED),
        )

        for ((before, closeDate, expected) in cases) {
            val campaign = makeCampaign(before, closeDate?.let(Instant::parse))

            // When
            val evaluated = campaign.evaluatingAutoClose(now, calendar)

            // Then
            assertEquals(campaign.copy(status = expected), evaluated, "$before $closeDate")
        }
    }

    /**
     * 建立指定狀態與結單日的開團
     *
     * @param status 開團狀態
     * @param closeDate 結單日
     * @return 開團
     */
    private fun makeCampaign(status: CampaignStatus, closeDate: Instant?): Campaign = Campaign(
        id = "1",
        name = "Spring",
        openDate = Instant.parse("2026-05-01T04:00:00Z"),
        closeDate = closeDate,
        status = status,
        settledDate = null,
        notes = "",
    )
}
