package com.leoho.buyledger.shared.presentation.orderlist

import com.leoho.buyledger.shared.capabilities.LedgerCalendarSettings
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.presentation.OrderDayKind
import com.leoho.buyledger.shared.presentation.statistics.taipeiCalendar
import com.leoho.buyledger.shared.presentation.statistics.taipeiTime
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotEquals
import kotlin.test.assertNotSame
import kotlin.test.assertSame
import kotlin.time.Instant

/** 測試清單內容的整理、搜尋、篩選與日期分組 */
class OrderListDataTest {

    /** 2026-04-30T00:00Z (週四) */
    private val utcNow: Instant = Instant.fromEpochSeconds(1_777_507_200)

    /** UTC、一週從週日開始的曆法設定 */
    private val utcSettings = LedgerCalendarSettings(timeZoneId = "UTC", firstWeekday = 1)

    /**
     * 距離 [utcNow] 指定秒數的訂單
     *
     * @param id 訂單編號
     * @param offset 秒數
     * @return 訂單
     */
    private fun orderAt(id: String, offset: Long): LedgerOrder =
        makeListOrder(id, date = Instant.fromEpochSeconds(utcNow.epochSeconds + offset))

    /**
     * 套用條件後列出的訂單編號，時間與曆法固定是 [utcNow] 與 [utcSettings]
     *
     * @param orders 全部訂單
     * @param searchText 搜尋文字
     * @param status 狀態篩選
     * @param period 日期區間
     * @param categories 類別
     * @param paymentMethod 付款方式
     * @return 依清單順序的編號
     */
    private fun listed(
        orders: List<LedgerOrder>,
        searchText: String = "",
        status: OrderStatus? = null,
        period: OrderListDatePeriod = OrderListDatePeriod.ALL,
        categories: Set<String> = emptySet(),
        paymentMethod: String? = null,
    ): List<String> = loadedListState(orders, moment = makeListMoment(utcNow, utcSettings))
        .copy(
            searchText = searchText,
            statusFilter = status,
            datePeriod = period,
            selectedCategories = categories,
            selectedPaymentMethod = paymentMethod,
        ).refiltered()
        .listedIds()

    /** 驗證沒有任何條件且搜尋只有空白時，保留帳本的順序，已取消與已合併的訂單也列出 */
    @Test
    fun refiltered_沒有篩選與空白搜尋_保留帳本順序() {
        // Given
        val orders = listOf(
            makeListOrder("z", status = OrderStatus.MERGED),
            makeListOrder("a", status = OrderStatus.CANCELLED),
        )

        // When
        val ids = listed(orders, searchText = " \n\t")

        // Then
        assertEquals(listOf("z", "a"), ids)
    }

    /** 驗證狀態篩選只保留同狀態的訂單 */
    @Test
    fun refiltered_各個狀態_只保留同狀態() {
        // Given
        val orders = OrderStatus.entries.map { makeListOrder(it.name, status = it) }

        // When
        val results = OrderStatus.entries.map { listed(orders, status = it) }

        // Then
        assertEquals(OrderStatus.entries.map { listOf(it.name) }, results)
        assertEquals(OrderStatus.entries.map { it.name }, listed(orders))
    }

    /** 驗證類別與付款方式以完整名稱比對，大小寫不同的值不符合 */
    @Test
    fun refiltered_類別與付款方式_大小寫不同不符合() {
        // Given
        val orders = listOf(
            makeListOrder("match", categories = listOf("Selected"), paymentMethod = "Selected"),
            makeListOrder("other", categories = listOf("Other"), paymentMethod = "Other"),
        )

        // When
        val results = listOf<String?>(null, "Selected", "selected", "missing").map { value ->
            val byCategory = listed(orders, categories = value?.let { setOf(it) } ?: emptySet())
            val byPayment = listed(orders, paymentMethod = value)
            val combined = listed(
                orders,
                status = OrderStatus.CONFIRMED,
                period = OrderListDatePeriod.ALL,
                categories = value?.let { setOf(it) } ?: emptySet(),
                paymentMethod = value,
            )
            Triple(byCategory, byPayment, combined)
        }

        // Then
        val all = listOf("match", "other")
        val match = listOf("match")
        val none = emptyList<String>()
        val nothing = Triple(none, none, none)
        assertEquals(listOf(Triple(all, all, all), Triple(match, match, match), nothing, nothing), results)
    }

    /** 驗證多選類別是任一個符合，空集合保留沒有類別的訂單，並與狀態取交集 */
    @Test
    fun refiltered_多類別與狀態_取交集() {
        // Given
        val orders = listOf(
            makeListOrder("O1", status = OrderStatus.PURCHASED, categories = listOf("beauty")),
            makeListOrder("O2", status = OrderStatus.QUOTING, categories = listOf("beauty", "snacks")),
            makeListOrder("O3", status = OrderStatus.PURCHASED, categories = listOf("snacks")),
            makeListOrder("O4", status = OrderStatus.PURCHASED, categories = listOf("books")),
            makeListOrder("O5", status = OrderStatus.PURCHASED),
        )

        // When
        val results = listOf(
            listed(orders, status = OrderStatus.PURCHASED, categories = setOf("beauty")),
            listed(orders, status = OrderStatus.PURCHASED, categories = setOf("beauty", "snacks")),
            listed(orders, status = OrderStatus.PURCHASED, categories = setOf("books")),
            listed(orders, status = OrderStatus.PURCHASED),
            listed(orders, categories = setOf("snacks")),
        )

        // Then
        assertEquals(
            listOf(
                listOf("O1"),
                listOf("O1", "O3"),
                listOf("O4"),
                listOf("O1", "O3", "O4", "O5"),
                listOf("O2", "O3"),
            ),
            results,
        )
    }

    // spectra-scenario: condition-readability / Existing feature flows remain unchanged
    /** 驗證狀態、日期、類別、付款方式與搜尋同時套用時，只保留每一項都符合的訂單 */
    @Test
    fun refiltered_全部條件同時套用_只保留完整符合() {
        // Given
        fun order(
            id: String,
            status: OrderStatus = OrderStatus.CONFIRMED,
            date: Instant = utcNow,
            category: String = "beauty",
            payment: String = "Card",
        ) = makeListOrder(id, date = date, status = status, categories = listOf(category), paymentMethod = payment)
        val orders = listOf(
            order("match-beauty"),
            order("match-books", category = "books"),
            order("match-other", category = "snacks"),
            order("match-status", status = OrderStatus.PURCHASED),
            order("match-date", date = Instant.fromEpochSeconds(0)),
            order("match-payment", payment = "Cash"),
            order("outside-search"),
        )

        // When
        val ids = listed(
            orders,
            searchText = "match",
            status = OrderStatus.CONFIRMED,
            period = OrderListDatePeriod.THIS_MONTH,
            categories = setOf("beauty", "books"),
            paymentMethod = "Card",
        )

        // Then
        assertEquals(listOf("match-beauty", "match-books"), ids)
    }

    /** 驗證搜尋比對編號、客戶名稱與縮寫、來源、幣別、類別與商品名稱，不含備註、付款方式與開團名稱 */
    @Test
    fun refiltered_搜尋各欄位_只符合可搜尋的欄位() {
        // Given
        val orders = listOf(
            makeListOrder(
                "Alpha-ID",
                customerName = "小明",
                initials = "XM",
                currency = CurrencyCode("JPY"),
                items = listOf(makeListItem("Widget")),
                orderSource = "SourceABC",
                categories = listOf("分類甲"),
                paymentMethod = "只在付款",
                notes = "只在備註",
                campaignNames = listOf("只在開團"),
            ),
        )

        // When
        val found = listOf("  ALPHA-ID\n", "小明", "xm", "sourceabc", "jpy", "分類甲", "widget")
            .map { listed(orders, searchText = it) }
        val missed = listOf("只在備註", "只在付款", "只在開團", "missing").map { listed(orders, searchText = it) }

        // Then
        assertEquals(List(found.size) { listOf("Alpha-ID") }, found)
        assertEquals(List(missed.size) { emptyList<String>() }, missed)
    }

    /** 驗證日期區間包含起點、不含終點，週與月照曆法設定 */
    @Test
    fun refiltered_日期區間端點_包含起點排除終點() {
        // Given
        val boundaries = listOf(
            "feb-end" to -5_184_001L,
            "mar-start" to -5_184_000L,
            "mar-end" to -2_505_601L,
            "apr-start" to -2_505_600L,
            "week-before" to -345_601L,
            "week-start" to -345_600L,
            "apr-end" to 86_399L,
            "may-start" to 86_400L,
            "week-end" to 259_200L,
        )
        val orders = boundaries.map { (id, offset) -> orderAt(id, offset) }

        // When
        val results = OrderListDatePeriod.entries.associateWith { listed(orders, period = it) }

        // Then
        assertEquals(
            mapOf(
                OrderListDatePeriod.ALL to boundaries.map { it.first },
                OrderListDatePeriod.THIS_WEEK to listOf("week-start", "apr-end", "may-start"),
                OrderListDatePeriod.THIS_MONTH to listOf("apr-start", "week-before", "week-start", "apr-end"),
                OrderListDatePeriod.LAST_MONTH to listOf("mar-start", "mar-end"),
            ),
            results,
        )
    }

    /** 驗證週的起始日改成週一時，本週的範圍跟著改變 */
    @Test
    fun refiltered_週一起算_本週從週一開始() {
        // Given
        val orders = listOf(
            makeListOrder("sunday", date = Instant.parse("2026-04-26T12:00:00Z")),
            makeListOrder("monday", date = Instant.parse("2026-04-27T12:00:00Z")),
        )
        val moment = makeListMoment(utcNow, LedgerCalendarSettings(timeZoneId = "UTC", firstWeekday = 2))

        // When
        val ids = loadedListState(orders, moment = moment)
            .copy(datePeriod = OrderListDatePeriod.THIS_WEEK)
            .refiltered()
            .listedIds()

        // Then
        assertEquals(listOf("monday"), ids)
    }

    /** 驗證依日分組：午夜前一秒算昨天、午夜當下算今天，區段與區段內都由新到舊 */
    @Test
    fun sections_午夜邊界與未排序訂單_依日分組並由新到舊() {
        // Given
        val orders = listOf(
            orderAt("yesterday", -1),
            orderAt("today-early", 0),
            orderAt("older", -172_800),
            makeListOrder("previous-year", date = Instant.fromEpochSeconds(1_767_139_200)),
            orderAt("today-late", 43_200),
        )

        // When
        val sections = loadedListState(orders, moment = makeListMoment(utcNow, utcSettings)).sections

        // Then
        assertEquals(
            listOf(1_777_507_200_000, 1_777_420_800_000, 1_777_334_400_000, 1_767_139_200_000),
            sections.map { it.dayStartEpochMillis },
        )
        assertEquals(
            listOf(
                OrderDayKind.TODAY,
                OrderDayKind.YESTERDAY,
                OrderDayKind.SAME_YEAR,
                OrderDayKind.OTHER_YEAR,
            ),
            sections.map { it.dayKind },
        )
        assertEquals(
            listOf(listOf("today-late", "today-early"), listOf("yesterday"), listOf("older"), listOf("previous-year")),
            sections.map { section -> section.rows.map { it.id } },
        )
    }

    // spectra-scenario: ledger-read-order / Saving an order does not leave it in a temporary position
    /** 驗證同一時刻的訂單在區段內依編號排列，和帳本給的順序無關 */
    @Test
    fun sections_同一時刻的訂單_依編號排列() {
        // Given
        val orders = listOf("b", "A", "a10", "a2").map { orderAt(it, 0) }

        // When
        val sections = loadedListState(orders, moment = makeListMoment(utcNow, utcSettings)).sections

        // Then
        assertEquals(listOf(listOf("A", "a10", "a2", "b")), sections.map { section -> section.rows.map { it.id } })
    }

    /** 驗證沒有訂單或篩選沒有命中時沒有任何區段 */
    @Test
    fun sections_沒有列出訂單_沒有區段() {
        // Given
        val empty = loadedListState(emptyList())
        val filtered = loadedListState(listOf(makeListOrder("A", categories = listOf("美妝"))))
            .copy(selectedCategories = setOf("食品"))

        // When
        val results = listOf(empty.sections, filtered.refiltered().sections)

        // Then
        assertEquals(listOf(emptyList<OrderListSection>(), emptyList()), results)
    }

    /** 驗證日期脈絡跨過午夜後，同一筆訂單的區段從今天變成昨天 */
    @Test
    fun receivingData_跨午夜_今天改為昨天() {
        // Given
        val orders = listOf(orderAt("APRIL", 0))
        val before = loadedListState(orders, moment = makeListMoment(utcNow, utcSettings))
        val later = makeListMoment(Instant.fromEpochSeconds(1_777_593_600), utcSettings)
        val data = makeOrderListData(
            orders,
            emptyList(),
            OrderListCatalog(),
            later,
            before.inputs.data,
            listCollator,
        )

        // When
        val after = before.receivingData(data).state

        // Then
        assertEquals(listOf(OrderDayKind.TODAY), before.sections.map { it.dayKind })
        assertEquals(listOf(OrderDayKind.YESTERDAY), after.sections.map { it.dayKind })
        assertSame(before.rows.single(), after.rows.single())
        assertEquals(before.rowsGeneration, after.rowsGeneration)
    }

    /** 驗證相隔兩小時的兩筆訂單，在 UTC 分成兩個日期區段，在台北時區落在同一天 */
    @Test
    fun sections_同一時刻不同時區_依當地日期分段() {
        // Given
        val orders = listOf(
            makeListOrder("LATE", date = Instant.fromEpochSeconds(1_777_597_200)),
            makeListOrder("EARLY", date = Instant.fromEpochSeconds(1_777_590_000)),
        )
        val now = Instant.fromEpochSeconds(1_777_597_200)

        // When
        val utc = loadedListState(orders, moment = makeListMoment(now, utcSettings))
        val taipei = loadedListState(orders, moment = makeListMoment(now, taipeiCalendar))

        // Then
        assertEquals(2, utc.sections.size)
        assertEquals("UTC", utc.timeZoneId)
        assertEquals(listOf(listOf("LATE", "EARLY")), taipei.sections.map { section -> section.rows.map { it.id } })
        assertEquals("Asia/Taipei", taipei.timeZoneId)
    }

    // spectra-scenario: navigation-path-integrity / Date context refresh clears an order excluded by a date filter
    // spectra-scenario: navigation-path-integrity / Date context refresh clears an order excluded by a date filter / current order after a date context refresh
    /** 驗證日期脈絡更新但沒有多排除訂單時不通知：全部時間跨月、本月同月跨日、原本就被狀態排除 */
    @Test
    fun receivingData_沒有多排除訂單_不通知() {
        // Given
        val orders = listOf(makeListOrder("A", date = taipeiTime("2026-05-02T10:00:00")))
        val all = loadedListState(orders)
        val thisMonth = all.copy(datePeriod = OrderListDatePeriod.THIS_MONTH).refiltered()
        val otherStatus = thisMonth.copy(statusFilter = OrderStatus.ARRIVED).refiltered()
        val (nextDay, nextMonth) = listOf("2026-05-13T09:00:00", "2026-06-01T09:00:00").map { time ->
            makeOrderListData(
                orders,
                emptyList(),
                OrderListCatalog(),
                makeListMoment(taipeiTime(time)),
                all.inputs.data,
                listCollator,
            )
        }

        // When
        val results = listOf(
            all.receivingData(nextMonth),
            thisMonth.receivingData(nextDay),
            otherStatus.receivingData(nextMonth),
        )

        // Then
        assertEquals(List(results.size) { emptyList<OrderListOutput>() }, results.map { it.outputs })
        assertEquals(listOf("A"), results[1].state.listedIds())
    }

    /** 驗證只改搜尋文字時沿用原本的列物件 */
    @Test
    fun refiltered_輸入搜尋文字前後_同一列是同一個物件() {
        // Given
        val state = loadedListState(listOf(makeListOrder("alpha"), makeListOrder("beta")))

        // When
        val searched = state.copy(searchText = "alp").refiltered()
        val cleared = searched.copy(searchText = "").refiltered()

        // Then
        assertSame(state.rows.first(), searched.rows.single())
        assertSame(state.rows.first(), cleared.rows.first())
        assertEquals(state.rowsGeneration, cleared.rowsGeneration)
    }

    /** 驗證帳本內容改變時重建列物件並換版本 */
    @Test
    fun makeOrderListData_帳本換了_重建列物件() {
        // Given
        val first = loadedListState(listOf(makeListOrder("A")))
        val orders = listOf(makeListOrder("A"))
        val data = makeOrderListData(
            orders,
            emptyList(),
            OrderListCatalog(),
            makeListMoment(),
            first.inputs.data,
            listCollator,
        )

        // When
        val second = first.receivingData(data).state

        // Then
        assertNotSame(first.rows.single(), second.rows.single())
        assertNotEquals(first.rowsGeneration, second.rowsGeneration)
    }

    /** 驗證列帶有篩選需要的顯示內容，類別去掉頭尾空白與空的項目 */
    @Test
    fun toOrderListRow_訂單內容_整理成列() {
        // Given
        val order = makeListOrder(
            "A",
            categories = listOf(" 美妝 ", "", " \n "),
            items = listOf(makeListItem("口紅", quantity = 2), makeListItem("眼影")),
        )

        // When
        val row = order.toOrderListRow()

        // Then
        assertEquals(listOf("美妝"), row.categories)
        assertEquals("口紅 x2\n眼影 x1", row.itemSummary)
        assertEquals("100", row.revenue)
        assertEquals("100", row.profit)
        assertEquals(order.date.toEpochMilliseconds(), row.orderedAtEpochMillis)
        assertEquals(true, row.canMerge)
    }

    /** 驗證已合併與已取消的訂單不能開始合併 */
    @Test
    fun toOrderListRow_已合併或已取消_不能合併() {
        // Given
        val orders = listOf(OrderStatus.MERGED, OrderStatus.CANCELLED).map { makeListOrder(it.name, status = it) }

        // When
        val results = orders.map { it.toOrderListRow().canMerge }

        // Then
        assertEquals(listOf(false, false), results)
    }

    /** 驗證可選的付款方式是主檔加上訂單用到、主檔沒有的名稱，去掉頭尾空白與空的項目 */
    @Test
    fun availablePaymentMethods_主檔與訂單_合併後排序() {
        // Given
        val orders = listOf(
            makeListOrder("1", paymentMethod = " Cash "),
            makeListOrder("2", paymentMethod = "Card"),
            makeListOrder("3", paymentMethod = " \n "),
        )

        // When
        val methods = availablePaymentMethods(orders, listOf("Transfer", "Card"), listCollator)

        // Then
        assertEquals(listOf("Card", "Cash", "Transfer"), methods)
    }

    /** 驗證類別是主檔加上訂單用到的名稱，去掉頭尾空白後同名只留一個 */
    @Test
    fun mergedCategories_主檔與訂單_合併去重() {
        // Given
        val orders = listOf(
            makeListOrder("1", categories = listOf(" \n書籍\t ", "書籍", " \n\t ", "")),
            makeListOrder("2", categories = listOf("beauty")),
        )

        // When
        val categories = mergedCategories(orders, listOf("catalog-only", "beauty"), listCollator)

        // Then
        assertEquals(listOf("beauty", "catalog-only", "書籍"), categories)
    }

    /** 驗證類別入口在主檔或訂單有類別時顯示，都沒有時不顯示；沒有訂單時不能多選 */
    @Test
    fun options_主檔與訂單都沒有類別_不顯示類別入口() {
        // Given
        val nothing = loadedListState(listOf(makeListOrder("A", categories = listOf(" "))))
        val catalogOnly = loadedListState(emptyList(), catalog = OrderListCatalog(categories = listOf("書籍")))

        // When
        val results = listOf(nothing.options, catalogOnly.options)

        // Then
        assertEquals(listOf(false, true), results.map { it.hasAvailableCategories })
        assertEquals(listOf(true, false), results.map { it.hasOrders })
    }

    /** 驗證台北時間的本月區間以台北的月初為起點 */
    @Test
    fun refiltered_台北時區的本月_以台北月初起算() {
        // Given
        val orders = listOf(
            makeListOrder("may", date = taipeiTime("2026-05-01T00:30:00")),
            makeListOrder("april", date = taipeiTime("2026-04-30T23:30:00")),
        )

        // When
        val ids = loadedListState(orders)
            .copy(datePeriod = OrderListDatePeriod.THIS_MONTH)
            .refiltered()
            .listedIds()

        // Then
        assertEquals(listOf("may"), ids)
    }
}
