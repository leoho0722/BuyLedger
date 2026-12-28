package com.leoho.buyledger.ui.format

import java.time.Instant
import java.time.ZoneId
import java.util.Locale
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試案例表以外的顯示格式：讀不懂的內容、裝置上的其他語言與日期的區段標題 */
class LedgerFormatsTest {

    /** 台北時區 */
    private val taipei = ZoneId.of("Asia/Taipei")

    /** 驗證不是數字時顯示佔位符號，畫面才不會顯示成 0 */
    @Test
    fun format_不是數字_顯示佔位符號() {
        for (text in listOf("", "abc", "12,000", "NaN")) {
            // When
            val results = listOf(
                formatTwd(text, Locale.TAIWAN),
                formatTwd(text, Locale.TAIWAN, AmountSign.ALWAYS),
                formatDeduction(text, Locale.TAIWAN),
                formatCurrency(text, "JPY", Locale.TAIWAN),
                formatPercent(text, 1..1),
                formatPercentPoints(text, 1..1),
                formatFeePercent(text),
                formatNumber(text),
                formatRate(text),
                formatTrendPercent(text),
            )

            // Then
            assertEquals(List(results.size) { "—" }, results, "輸入：$text")
        }
    }

    /** 驗證字型無法顯示貨幣符號時改用代碼，不會把方框放在金額前面 */
    @Test
    fun formatCurrency_字型沒有符號_改用代碼() {
        for (locale in listOf(Locale.TAIWAN, Locale.US)) {
            // When
            val text = formatCurrency("1234", "SAR", locale, hasGlyph = { it != '\u20C1' })

            // Then
            assertEquals("SAR\u00A01,234", text)
        }
    }

    /** 驗證浮點數不是有限的數字時顯示佔位符號 */
    @Test
    fun format_浮點數不是有限的數字_顯示佔位符號() {
        for (value in listOf(Double.NaN, Double.POSITIVE_INFINITY, Double.NEGATIVE_INFINITY)) {
            // When
            val results = listOf(formatTwd(value, Locale.TAIWAN), formatPercent(value, 0..0))

            // Then
            assertEquals(listOf("—", "—"), results, "輸入：$value")
        }
    }

    /** 驗證裝置是其他語言時採用正體中文的格式，和預設的字串資源一致；英文不受地區影響 */
    @Test
    fun format_裝置上的其他語言_格式和字串資源一致() {
        // Given
        val epochMillis = Instant.parse("2026-12-24T04:00:00Z").toEpochMilli()
        val locales = listOf(Locale.JAPAN, Locale.CHINA, Locale.TAIWAN, Locale.UK, Locale.US)

        // When
        val texts = locales.map { locale ->
            formatTwd("1234", locale) + " " + formatDate(epochMillis, DateStyle.MONTH_DAY, taipei, locale)
        }

        // Then
        assertEquals(List(3) { "$1,234 12/24" } + List(2) { "NT$1,234 12/24" }, texts)
    }

    /** 驗證裝置是其他語言時，日期與時間採用正體中文的格式；英文不受地區影響 */
    @Test
    fun formatDate_日期與時間而且裝置是其他語言_格式和字串資源一致() {
        // Given
        val epochMillis = Instant.parse("2026-12-24T07:05:00Z").toEpochMilli()
        val locales = listOf(Locale.FRANCE, Locale.JAPAN, Locale.KOREA, Locale.TAIWAN, Locale.UK, Locale.US)

        // When
        val texts = locales.map { formatDate(epochMillis, DateStyle.DATE_TIME, taipei, it) }

        // Then
        val expected = List(4) { "2026年12月24日 下午3:05" } + List(2) { "Dec 24, 2026 at 3:05\u202FPM" }
        assertEquals(expected, texts)
    }

    /** 驗證正體中文的日期與時間標出凌晨、中午與晚上，不只分上午與下午 */
    @Test
    fun formatDate_日期與時間在不同時段_正體中文標出時段() {
        // Given
        val times = listOf("2026-12-23T16:05:00Z", "2026-12-24T04:00:00Z", "2026-12-24T11:05:00Z")
            .map { Instant.parse(it).toEpochMilli() }

        // When
        val texts = times.map { formatDate(it, DateStyle.DATE_TIME, taipei, Locale.TAIWAN) }

        // Then
        assertEquals(
            listOf("2026年12月24日 凌晨12:05", "2026年12月24日 中午12:00", "2026年12月24日 晚上7:05"),
            texts,
        )
    }

    // spectra-scenario: android-app / One moment in two time zones
    /** 驗證同一個時間依指定的時區決定日期：台北是 4 月 26 日，UTC 是 4 月 25 日 */
    @Test
    fun formatDate_同一個時間在兩個時區_顯示各自的日期() {
        // Given
        val epochMillis = Instant.parse("2026-04-25T16:30:00Z").toEpochMilli()
        val zones = listOf("Asia/Taipei", "UTC").map(::zoneIdOrNull)
        val styles = listOf(DateStyle.MONTH_DAY, DateStyle.SHORT_DATE)

        // When
        val texts = zones.map { zone -> styles.map { formatDate(epochMillis, it, zone, Locale.TAIWAN) } }

        // Then
        assertEquals(listOf(listOf("4/26", "4月26日"), listOf("4/25", "4月25日")), texts)
    }

    // spectra-scenario: android-app / A device that uses another calendar
    /** 驗證裝置使用民國曆時，訂單的時間仍顯示西元年 */
    @Test
    fun formatDate_裝置使用民國曆_顯示西元年() {
        // Given
        val epochMillis = Instant.parse("2026-04-26T06:30:00Z").toEpochMilli()
        val locale = Locale.forLanguageTag("zh-TW-u-ca-roc")

        // When
        val texts = listOf(DateStyle.FULL_TIMESTAMP, DateStyle.DATE_TIME)
            .map { formatDate(epochMillis, it, taipei, locale) }

        // Then
        assertEquals(listOf("2026/04/26 14:30:00", "2026年4月26日 下午2:30"), texts)
    }

    /** 驗證認得的時區讀得出來，不認得、空白或沒有時區時是 `null` 而不會丟出例外 */
    @Test
    fun zoneIdOrNull_各種識別碼_只讀出系統認得的時區() {
        // When
        val zones = listOf("Asia/Taipei", "Mars/Phobos", "not a zone", "", null).map(::zoneIdOrNull)

        // Then
        assertEquals(listOf(taipei, null, null, null, null), zones)
    }

    /** 驗證沒有時區時日期與區段標題都顯示佔位符號，不改用裝置的時區 */
    @Test
    fun format_沒有時區_顯示佔位符號() {
        // When
        val date = formatDate(epochMillis = 0L, DateStyle.OVERVIEW, timeZone = null, Locale.TAIWAN)
        val title = daySectionTitle(epochMillis = 0L, nowEpochMillis = 0L, timeZone = null, Locale.TAIWAN)

        // Then
        assertEquals("—", date)
        assertEquals(DaySectionTitle.Day("—"), title)
    }

    /** 驗證只顯示時間時，正體中文標出時段，英文標出上午與下午 */
    @Test
    fun formatDate_只顯示時間_依語言標出時段() {
        // Given
        val times = listOf("2026-12-23T16:05:00Z", "2026-12-24T04:00:00Z", "2026-12-24T07:05:00Z")
            .map { Instant.parse(it).toEpochMilli() }

        // When
        val texts = listOf(Locale.TAIWAN, Locale.US).map { locale ->
            times.map { formatDate(it, DateStyle.TIME, taipei, locale) }
        }

        // Then
        val expected = listOf(
            listOf("凌晨12:05", "中午12:00", "下午3:05"),
            listOf("12:05\u202FAM", "12:00\u202FPM", "3:05\u202FPM"),
        )
        assertEquals(expected, texts)
    }

    /** 驗證今天、昨天、今年與其他年份依指定的時區決定 */
    @Test
    fun daySectionTitle_不同的日期_依時區決定標題() {
        // Given
        // 台北是 2026 年 1 月 2 日凌晨 0:30，UTC 還是 1 月 1 日
        val now = Instant.parse("2026-01-01T16:30:00Z").toEpochMilli()
        val days = listOf(
            "2026-01-01T16:00:00Z",
            "2026-01-01T15:59:59.999Z",
            "2025-12-31T16:00:00Z",
            "2026-01-02T16:00:00Z",
            "2025-12-31T15:59:59.999Z",
        )

        // When
        val titles = days.map { day ->
            daySectionTitle(Instant.parse(day).toEpochMilli(), now, taipei, Locale.TAIWAN)
        }

        // Then
        val expected = listOf(
            DaySectionTitle.Today,
            DaySectionTitle.Yesterday,
            DaySectionTitle.Yesterday,
            DaySectionTitle.Day("1月3日週六"),
            DaySectionTitle.Day("2025年12月31日"),
        )
        assertEquals(expected, titles)
    }
}
