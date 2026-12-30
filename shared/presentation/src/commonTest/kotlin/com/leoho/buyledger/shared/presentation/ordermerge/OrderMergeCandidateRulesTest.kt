package com.leoho.buyledger.shared.presentation.ordermerge

import com.leoho.buyledger.shared.capabilities.LedgerCalendarSettings
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LedgerOrderItem
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.presentation.OrderDayKind
import com.leoho.buyledger.shared.presentation.orderdetail.amount
import com.leoho.buyledger.shared.presentation.orderdetail.testOrder
import com.leoho.buyledger.shared.presentation.statistics.LedgerMoment
import com.leoho.buyledger.shared.presentation.statistics.taipeiTime
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlin.time.Instant

/** 測試合併候選的資格、列的內容、搜尋與日期分組 */
class OrderMergeCandidateRulesTest {

    /** 目前時間：台北 2026-05-12 中午 */
    private val now = taipeiTime("2026-05-12T12:00:00")

    /** 主訂單 */
    private val primary = testOrder(
        id = "O1",
        customerName = "Alice",
        status = OrderStatus.SHIPPING,
        currency = CurrencyCode("JPY"),
        date = now,
    )

    // spectra-scenario: order-merge / Candidate eligibility filtering
    // spectra-scenario: condition-readability / Existing feature flows remain unchanged
    /** 驗證只列出同幣別、同客戶而且沒有合併或取消的其他訂單 */
    @Test
    fun buildOrderMergeBoard_各種訂單_只列出可合併的() {
        // Given
        val orders = listOf(
            primary,
            candidate("O2", status = OrderStatus.PURCHASED),
            candidate("O3", status = OrderStatus.MERGED),
            candidate("O4", status = OrderStatus.CANCELLED),
            candidate("O5", currency = CurrencyCode("KRW")),
            candidate("O6", customerName = "Bob"),
        )

        // When
        val board = board(orders)

        // Then
        assertEquals(listOf("O2"), board.rows.map { it.candidate.id })
    }

    /** 驗證客戶名稱寫法不同但內容相同時仍是同一位客戶 */
    @Test
    fun buildOrderMergeBoard_名稱組合方式不同_視為同一客戶() {
        // Given
        // 同一個字的兩種寫法：一個字元，或基本字加上濁點
        val composed = primary.copy(customer = primary.customer.copy(name = "\u304C"))
        val decomposed = candidate("O2", customerName = "\u304B\u3099")

        // When
        val board = buildOrderMergeBoard(composed, listOf(composed, decomposed), moment(now))

        // Then
        assertEquals(listOf("O2"), board.rows.map { it.candidate.id })
    }

    // spectra-scenario: order-merge / Candidate row shows the item summary
    /** 驗證候選列帶商品摘要、去除空白的類別與收款金額 */
    @Test
    fun buildOrderMergeBoard_有商品與類別_列出摘要與金額() {
        // Given
        val order = candidate("O2").copy(
            items = listOf(
                LedgerOrderItem("1", "藍牙耳機", 2, amount("100")),
                LedgerOrderItem("2", "保護殼", 1, amount("50")),
            ),
            categories = listOf(" 3C ", "", "配件"),
            chargedAmount = amount("1200"),
        )

        // When
        val row = board(listOf(order)).rows.single().candidate

        // Then
        assertEquals("藍牙耳機 x2\n保護殼 x1", row.itemSummary)
        assertEquals(listOf("3C", "配件"), row.categories)
        assertEquals("1200", row.chargedAmount)
        assertEquals("Alice", row.customerName)
        assertEquals(now.toEpochMilliseconds(), row.dateEpochMillis)
    }

    /** 驗證沒有商品時沒有摘要 */
    @Test
    fun buildOrderMergeBoard_沒有商品_沒有摘要() {
        // Given
        val orders = listOf(candidate("O2"))

        // When
        val row = board(orders).rows.single().candidate

        // Then
        assertNull(row.itemSummary)
    }

    /** 驗證搜尋比對訂單編號、類別與商品名稱 */
    @Test
    fun sections_搜尋不同欄位_只留符合的列() {
        // Given
        val orders = listOf(
            candidate("O2").copy(items = listOf(LedgerOrderItem("1", "藍牙耳機", 1, amount("1")))),
            candidate("X9").copy(categories = listOf("零食")),
        )
        val board = board(orders)

        // When / Then
        assertEquals(listOf("O2"), ids(board.sections("耳機")))
        assertEquals(listOf("X9"), ids(board.sections("零食")))
        assertEquals(listOf("X9"), ids(board.sections("x9")))
        assertEquals(listOf("O2", "X9"), ids(board.sections("Alice")))
    }

    /** 驗證搜尋忽略大小寫與變音符號，全形與半形視為不同 */
    @Test
    fun sections_大小寫與變音符號不同_仍符合() {
        // Given
        val board = board(listOf(candidate("O2").copy(categories = listOf("Café"))))

        // When / Then
        assertEquals(listOf("O2"), ids(board.sections("CAFE")))
        assertEquals(emptyList(), ids(board.sections("ｃａｆｅ")))
    }

    // spectra-scenario: condition-readability / Existing feature flows remain unchanged
    // spectra-scenario: condition-readability / Existing feature flows remain unchanged / Existing flow outputs
    /** 驗證只有空白的搜尋文字不篩選，前後空白不影響比對 */
    @Test
    fun sections_搜尋文字含空白_去除後比對() {
        // Given
        val board = board(listOf(candidate("O2"), candidate("O3")))

        // When / Then
        assertEquals(listOf("O2", "O3"), ids(board.sections("  \n ")))
        assertEquals(listOf("O3"), ids(board.sections(" O3 ")))
    }

    // spectra-scenario: order-merge / Candidates are grouped by date sections
    /** 驗證候選依日期分區段，區段與區段內都由新到舊 */
    @Test
    fun sections_兩個日期_由新到舊分組() {
        // Given
        val orders = listOf(
            candidate("O4", date = taipeiTime("2026-05-11T09:00:00")),
            candidate("O2", date = taipeiTime("2026-05-12T08:00:00")),
            candidate("O3", date = taipeiTime("2026-05-12T11:00:00")),
        )

        // When
        val sections = board(orders).sections("")

        // Then
        assertEquals(listOf(OrderDayKind.TODAY, OrderDayKind.YESTERDAY), sections.map { it.dayKind })
        assertEquals(listOf(listOf("O3", "O2"), listOf("O4")), sections.map { day -> day.candidates.map { it.id } })
        assertEquals(
            listOf(taipeiTime("2026-05-12T00:00:00"), taipeiTime("2026-05-11T00:00:00"))
                .map { it.toEpochMilliseconds() },
            sections.map { it.dayStartEpochMillis },
        )
    }

    /** 驗證搜尋後只分組符合的列 */
    @Test
    fun sections_搜尋後分組_沒有符合的日期不出現() {
        // Given
        val orders = listOf(
            candidate("O2", date = taipeiTime("2026-05-12T08:00:00")),
            candidate("O4", date = taipeiTime("2026-05-11T09:00:00")),
        )

        // When
        val sections = board(orders).sections("O4")

        // Then
        assertEquals(listOf(OrderDayKind.YESTERDAY), sections.map { it.dayKind })
    }

    /** 驗證依曆法時區判斷跨午夜的訂單屬於哪一天 */
    @Test
    fun sections_時區跨午夜_依當地日期分組() {
        // Given
        val settings = LedgerCalendarSettings(timeZoneId = "Pacific/Kiritimati", firstWeekday = 1)
        val reference = Instant.fromEpochSeconds(1_777_458_600)
        val orders = listOf(
            candidate("YESTERDAY", date = Instant.fromEpochSeconds(1_777_456_740)),
            candidate("EARLIER", date = Instant.fromEpochSeconds(1_777_309_200)),
            candidate("TODAY", date = Instant.fromEpochSeconds(1_777_457_100)),
        )

        // When
        val sections = buildOrderMergeBoard(primary, orders, moment(reference, settings)).sections("")

        // Then
        assertEquals(
            listOf(listOf("TODAY"), listOf("YESTERDAY"), listOf("EARLIER")),
            sections.map { day -> day.candidates.map { it.id } },
        )
        assertEquals(
            listOf(1_777_456_800_000L, 1_777_370_400_000L, 1_777_284_000_000L),
            sections.map { it.dayStartEpochMillis },
        )
    }

    /** 驗證今年較早的日子與其他年份各有自己的種類 */
    @Test
    fun sections_較早的日期_區分今年與其他年份() {
        // Given
        val orders = listOf(
            candidate("O2", date = taipeiTime("2026-01-03T09:00:00")),
            candidate("O3", date = taipeiTime("2025-12-31T09:00:00")),
        )

        // When
        val sections = board(orders).sections("")

        // Then
        assertEquals(listOf(OrderDayKind.SAME_YEAR, OrderDayKind.OTHER_YEAR), sections.map { it.dayKind })
    }

    /** 驗證篩選說明只在最後一個區段，帶主訂單的幣別與客戶名稱 */
    @Test
    fun sections_多個區段_只有最後一段有說明() {
        // Given
        val named = primary.copy(customer = primary.customer.copy(name = "common.date.today"))
        val orders = listOf(
            candidate("O2", customerName = "common.date.today", date = taipeiTime("2026-05-12T08:00:00")),
            candidate("O4", customerName = "common.date.today", date = taipeiTime("2026-05-11T09:00:00")),
        )

        // When
        val sections = buildOrderMergeBoard(named, orders, moment(now)).sections("")

        // Then
        assertEquals(
            listOf(null, OrderMergeFilterNotice("JPY", "common.date.today")),
            sections.map { it.filterNotice },
        )
    }

    // spectra-scenario: order-merge / Empty state when no eligible order exists
    /** 驗證沒有可合併的訂單時沒有區段 */
    @Test
    fun sections_沒有可合併的訂單_是空清單() {
        // Given
        val orders = listOf(primary, candidate("O6", customerName = "Bob"))

        // When
        val sections = board(orders).sections("")

        // Then
        assertTrue(sections.isEmpty())
    }

    /**
     * 建立一筆和主訂單同客戶、同幣別的訂單
     *
     * @param id 訂單編號
     * @param customerName 客戶名稱
     * @param status 狀態
     * @param currency 幣別
     * @param date 日期
     * @return 測試訂單
     */
    private fun candidate(
        id: String,
        customerName: String = "Alice",
        status: OrderStatus = OrderStatus.PURCHASED,
        currency: CurrencyCode = CurrencyCode("JPY"),
        date: Instant = now,
    ): LedgerOrder = testOrder(
        id = id,
        customerName = customerName,
        status = status,
        currency = currency,
        date = date,
    )

    /**
     * 以台北時區建立候選列
     *
     * @param orders 全部訂單
     * @return 候選列
     */
    private fun board(orders: List<LedgerOrder>): OrderMergeBoard = buildOrderMergeBoard(primary, orders, moment(now))

    /**
     * 建立指定時間與曆法的時間點
     *
     * @param instant 目前時間
     * @param settings 曆法設定
     * @return 時間與曆法
     */
    private fun moment(
        instant: Instant,
        settings: LedgerCalendarSettings = LedgerCalendarSettings("Asia/Taipei", 1),
    ): LedgerMoment = LedgerMoment(
        now = instant,
        calendarSettings = settings,
        calendar = checkNotNull(LedgerCalendar.from(settings.timeZoneId, settings.firstWeekday)),
    )

    /**
     * 依畫面順序列出區段裡的訂單編號
     *
     * @param sections 候選區段
     * @return 訂單編號
     */
    private fun ids(sections: List<OrderMergeSection>): List<String> =
        sections.flatMap { section -> section.candidates.map { it.id } }
}
