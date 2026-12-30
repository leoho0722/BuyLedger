package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.capabilities.LedgerCalendarSettings
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.presentation.statistics.LedgerMoment
import com.leoho.buyledger.shared.presentation.statistics.makeCampaign
import com.leoho.buyledger.shared.presentation.statistics.makeLedgerOrder
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Instant

/** 測試開團清單的篩選、分組、排序與列彙總 */
class CampaignListCalculationTest {

    /** 依 UTF-16 的順序比較 */
    private val collator = NameCollator { lhs, rhs -> lhs.compareTo(rhs) }

    /** 驗證依日分組時同一天併成一個區段，區段與區段內都由新到舊 */
    @Test
    fun calculate_日分組_同日併入單一區段且依日期由新到舊() {
        // Given
        val campaigns = listOf(
            campaignOpened("舊團", "2026-05-08T09:00:00Z"),
            campaignOpened("今天早團", "2026-05-12T08:00:00Z"),
            campaignOpened("昨天團", "2026-05-11T23:30:00Z"),
            campaignOpened("今天晚團", "2026-05-12T20:00:00Z"),
        )

        // When
        val content = calculate(campaigns, CampaignGrouping.DAY)

        // Then
        assertEquals(
            listOf(
                title(CampaignSectionTitleKind.DAY, "2026-05-12T00:00:00Z"),
                title(CampaignSectionTitleKind.DAY, "2026-05-11T00:00:00Z"),
                title(CampaignSectionTitleKind.DAY, "2026-05-08T00:00:00Z"),
            ),
            content.sections.map { it.title },
        )
        assertEquals(
            listOf(listOf(listOf("今天晚團", "今天早團")), listOf(listOf("昨天團")), listOf(listOf("舊團"))),
            names(content),
        )
        assertEquals(listOf(null, null, null), content.sections.flatMap { it.subgroups }.map { it.title })
    }

    // spectra-scenario: campaign-management / Switch grouping to month
    /** 驗證依月分組時區段是年月，子群組依日由新到舊 */
    @Test
    fun calculate_月分組_頂層為年月且子群組依日由新到舊() {
        // Given
        val campaigns = listOf(
            campaignOpened("四月底團", "2026-04-30T12:00:00Z"),
            campaignOpened("五月初團", "2026-05-08T09:00:00Z"),
            campaignOpened("五月中團", "2026-05-12T10:00:00Z"),
            campaignOpened("五月中晚團", "2026-05-12T20:00:00Z"),
        )

        // When
        val content = calculate(campaigns, CampaignGrouping.MONTH)

        // Then
        assertEquals(
            listOf(
                title(CampaignSectionTitleKind.YEAR_MONTH, "2026-05-01T00:00:00Z"),
                title(CampaignSectionTitleKind.YEAR_MONTH, "2026-04-01T00:00:00Z"),
            ),
            content.sections.map { it.title },
        )
        assertEquals(
            listOf(
                title(CampaignSectionTitleKind.DAY, "2026-05-12T00:00:00Z"),
                title(CampaignSectionTitleKind.DAY, "2026-05-08T00:00:00Z"),
                title(CampaignSectionTitleKind.DAY, "2026-04-30T00:00:00Z"),
            ),
            content.sections.flatMap { it.subgroups }.map { it.title },
        )
        assertEquals(
            listOf(listOf(listOf("五月中晚團", "五月中團"), listOf("五月初團")), listOf(listOf("四月底團"))),
            names(content),
        )
    }

    // spectra-scenario: campaign-management / Year grouping keeps the open date visible
    /** 驗證依年分組時同一個月併入同一個月子群組 */
    @Test
    fun calculate_年分組_頂層為年且同月併入單一月子群組() {
        // Given
        val campaigns = listOf(
            campaignOpened("去年底團", "2025-12-31T12:00:00Z"),
            campaignOpened("三月團", "2026-03-02T12:00:00Z"),
            campaignOpened("五月初團", "2026-05-08T09:00:00Z"),
            campaignOpened("五月中團", "2026-05-12T10:00:00Z"),
        )

        // When
        val content = calculate(campaigns, CampaignGrouping.YEAR)

        // Then
        assertEquals(
            listOf(
                title(CampaignSectionTitleKind.YEAR, "2026-01-01T00:00:00Z"),
                title(CampaignSectionTitleKind.YEAR, "2025-01-01T00:00:00Z"),
            ),
            content.sections.map { it.title },
        )
        assertEquals(
            listOf(
                title(CampaignSectionTitleKind.MONTH, "2026-05-01T00:00:00Z"),
                title(CampaignSectionTitleKind.MONTH, "2026-03-01T00:00:00Z"),
                title(CampaignSectionTitleKind.MONTH, "2025-12-01T00:00:00Z"),
            ),
            content.sections.flatMap { it.subgroups }.map { it.title },
        )
        assertEquals(
            listOf(listOf(listOf("五月中團", "五月初團"), listOf("三月團")), listOf(listOf("去年底團"))),
            names(content),
        )
        val rows = content.sections.flatMap { it.subgroups }.flatMap { it.campaigns }
        assertEquals(
            campaigns.reversed().map { it.openDate.toEpochMilliseconds() },
            rows.map { it.openDateEpochMillis },
        )
    }

    /** 驗證同一天依開團時間由新到舊，時間相同時依平台的名稱排序 */
    @Test
    fun calculate_同一天的開團_依時間再依名稱排序() {
        // Given
        val reversed = NameCollator { lhs, rhs -> rhs.compareTo(lhs) }
        val campaigns = listOf(
            campaignOpened("A團", "2026-05-12T08:00:00Z"),
            campaignOpened("B團", "2026-05-12T10:00:00Z"),
            campaignOpened("C團", "2026-05-12T10:00:00Z"),
            campaignOpened("D團", "2026-05-12T20:00:00Z"),
        )

        // When
        val content = calculate(campaigns, CampaignGrouping.DAY, nameCollator = reversed)

        // Then
        assertEquals(listOf(listOf(listOf("D團", "C團", "B團", "A團"))), names(content))
    }

    // spectra-scenario: campaign-management / Filter to ongoing campaigns
    // spectra-scenario: campaign-management / Filter matches no campaign
    // spectra-scenario: campaign-management / No campaigns shows an empty state
    /** 驗證狀態篩選只保留符合的開團，沒有符合時區段是空的但仍有開團 */
    @Test
    fun calculate_狀態篩選_只保留該狀態的開團() {
        // Given
        val campaigns = listOf(
            campaignOpened("進行中甲", "2026-05-12T09:00:00Z"),
            campaignOpened("已結束乙", "2026-05-11T09:00:00Z").copy(status = CampaignStatus.CLOSED),
        )

        // When
        val all = calculate(campaigns, CampaignGrouping.DAY)
        val ongoing = calculate(campaigns, CampaignGrouping.DAY, statusFilter = CampaignStatus.ONGOING)
        val closed = calculate(campaigns, CampaignGrouping.DAY, statusFilter = CampaignStatus.CLOSED)
        val none = calculate(campaigns.take(1), CampaignGrouping.DAY, statusFilter = CampaignStatus.CLOSED)
        val empty = calculate(emptyList(), CampaignGrouping.DAY)

        // Then
        assertEquals(listOf(listOf(listOf("進行中甲")), listOf(listOf("已結束乙"))), names(all))
        assertEquals(listOf(listOf(listOf("進行中甲"))), names(ongoing))
        assertEquals(listOf(listOf(listOf("已結束乙"))), names(closed))
        assertEquals(emptyList(), none.sections)
        assertEquals(true, none.hasCampaigns)
        assertEquals(emptyList(), empty.sections)
        assertEquals(false, empty.hasCampaigns)
    }

    // spectra-scenario: app-localization / Campaign month titles use the injected time zone
    /** 驗證同一時刻依時區落在不同的日與月 */
    @Test
    fun calculate_同一時刻不同時區_分桶依時區切換() {
        // Given
        val late = listOf(campaignOpened("跨日團", "2026-05-12T20:00:00Z"))
        val monthEnd = listOf(campaignOpened("月底團", "2026-04-30T20:00:00Z"))

        // When
        val utcDay = calculate(late, CampaignGrouping.DAY)
        val taipeiDay = calculate(late, CampaignGrouping.DAY, timeZoneId = "Asia/Taipei")
        val utcMonth = calculate(monthEnd, CampaignGrouping.MONTH)
        val taipeiMonth = calculate(monthEnd, CampaignGrouping.MONTH, timeZoneId = "Asia/Taipei")

        // Then
        assertEquals(
            millis("2026-05-12T00:00:00Z"),
            utcDay.sections
                .single()
                .title.dateEpochMillis,
        )
        assertEquals(
            millis("2026-05-12T16:00:00Z"),
            taipeiDay.sections
                .single()
                .title.dateEpochMillis,
        )
        assertEquals(
            millis("2026-04-01T00:00:00Z"),
            utcMonth.sections
                .single()
                .title.dateEpochMillis,
        )
        assertEquals(
            millis("2026-04-30T16:00:00Z"),
            taipeiMonth.sections
                .single()
                .title.dateEpochMillis,
        )
        assertEquals("Asia/Taipei", taipeiMonth.timeZoneId)
    }

    // spectra-scenario: campaign-management / List row shows derived progress
    /** 驗證每一列只彙總自己開團的訂單，沒有訂單的開團是零 */
    @Test
    fun calculate_列彙總_只計入該開團的訂單() {
        // Given
        val campaigns = listOf(makeCampaign("進行團"), makeCampaign("空團"))
        val date = Instant.parse("2026-05-03T12:00:00Z")
        val orders = listOf(
            makeLedgerOrder(
                id = "1",
                chargedAmount = "1200",
                date = date,
                campaignNames = listOf("進行團"),
                paymentReceiptStatus = PaymentReceiptStatus.RECEIVED,
            ),
            makeLedgerOrder(id = "2", chargedAmount = "300", date = date, campaignNames = listOf("進行團")),
            makeLedgerOrder(id = "3", chargedAmount = "999", date = date, campaignNames = listOf("別團")),
        )

        // When
        val content = calculate(campaigns, CampaignGrouping.DAY, orders = orders)

        // Then
        val rows = content.sections
            .flatMap { it.subgroups }
            .flatMap { it.campaigns }
            .associateBy { it.name }
        val ongoing = rows.getValue("進行團")
        assertEquals(CampaignStatus.ONGOING, ongoing.status)
        val ongoingFigures = checkNotNull(ongoing.figures)
        assertEquals(2, ongoingFigures.orderCount)
        assertEquals("1500", ongoingFigures.receivables)
        assertEquals("1200", ongoingFigures.receivedAmount)
        assertEquals(2, ongoingFigures.expectedArrivalCount)
        assertEquals(0, ongoingFigures.arrivedCount)
        assertEquals(0.8, ongoingFigures.receivedRatio)
        assertEquals(0.0, ongoingFigures.arrivalRatio)
        val idleFigures = checkNotNull(rows.getValue("空團").figures)
        assertEquals(0, idleFigures.orderCount)
        assertEquals("0", idleFigures.receivables)
        assertEquals("0", idleFigures.receivedAmount)
    }

    /**
     * 指定開團時間的開團
     *
     * @param name 開團名稱
     * @param openDate ISO 8601 時間
     * @return 仍在收單的開團
     */
    private fun campaignOpened(name: String, openDate: String): Campaign =
        makeCampaign(name).copy(openDate = Instant.parse(openDate))

    /**
     * 計算清單內容
     *
     * @param campaigns 全部開團
     * @param grouping 分組單位
     * @param statusFilter 狀態篩選
     * @param timeZoneId 計算使用的時區
     * @param orders 全部訂單
     * @param nameCollator 名稱的排序規則
     * @return 清單內容
     */
    private fun calculate(
        campaigns: List<Campaign>,
        grouping: CampaignGrouping,
        statusFilter: CampaignStatus? = null,
        timeZoneId: String = "UTC",
        orders: List<LedgerOrder> = emptyList(),
        nameCollator: NameCollator = collator,
    ): CampaignListContent.Loaded = calculateCampaignList(
        ledger = CampaignLedger(campaigns, orders),
        statusFilter = statusFilter,
        grouping = grouping,
        moment = LedgerMoment(
            Instant.parse("2026-05-13T00:00:00Z"),
            LedgerCalendarSettings(timeZoneId = timeZoneId, firstWeekday = 1),
            checkNotNull(LedgerCalendar.from(timeZoneId, 1)),
        ),
        collator = nameCollator,
    )

    /**
     * 每個區段每個子群組的開團名稱
     *
     * @param content 清單內容
     * @return 依顯示順序排列的名稱
     */
    private fun names(content: CampaignListContent.Loaded): List<List<List<String>>> = content.sections.map { section ->
        section.subgroups.map { subgroup -> subgroup.campaigns.map { it.name } }
    }

    /**
     * 預期的標題
     *
     * @param kind 日期格式
     * @param date 區段第一天零點的 ISO 8601 時間
     * @return 標題
     */
    private fun title(kind: CampaignSectionTitleKind, date: String): CampaignSectionTitle =
        CampaignSectionTitle(kind, millis(date))

    /**
     * ISO 8601 時間的毫秒
     *
     * @param date 時間
     * @return Unix 毫秒
     */
    private fun millis(date: String): Long = Instant.parse(date).toEpochMilliseconds()
}
