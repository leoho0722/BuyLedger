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
}
