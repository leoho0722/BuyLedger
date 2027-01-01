package com.leoho.buyledger.ui.format

import java.time.DateTimeException
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.format.DateTimeFormatterBuilder
import java.time.temporal.ChronoField
import java.util.Locale

/** 正體中文由週一到週日的星期縮寫 */
private val chineseWeekdayInitials = listOf("一", "二", "三", "四", "五", "六", "日")

/** 英文由週一到週日的星期縮寫 */
private val englishWeekdayInitials = listOf("M", "T", "W", "T", "F", "S", "S")

/**
 * 日期的顯示樣式，欄位的順序與分隔和 iOS 相同
 *
 * 不使用系統依語言產生的樣式：它依 Android 版本而異，也會依裝置的地區換掉順序
 *
 * @property chinese 正體中文的格式
 * @property english 英文的格式
 */
class DateStyle private constructor(private val chinese: DateTimeFormatter, private val english: DateTimeFormatter) {

    /**
     * 以兩種語言的樣式文字建立
     *
     * @param chinese 正體中文的樣式文字
     * @param english 英文的樣式文字
     */
    private constructor(chinese: String, english: String) : this(chineseFormatter(chinese), englishFormatter(english))

    /**
     * 取得一種語言的格式
     *
     * @param language 格式採用的語言
     * @return 還沒有指定時區的格式
     */
    internal fun formatter(language: DisplayLanguage): DateTimeFormatter = when (language) {
        DisplayLanguage.TRADITIONAL_CHINESE -> chinese
        DisplayLanguage.ENGLISH -> english
    }

    /** 畫面使用的各種日期樣式 */
    companion object {

        /** 月與日，例如「12/24」 */
        val MONTH_DAY = DateStyle(chinese = "M/d", english = "M/d")

        /** 縮寫的月與日，例如「12月24日」與「Dec 24」 */
        val SHORT_DATE = DateStyle(chinese = "M月d日", english = "MMM d")

        /** 縮寫的月、日與時間，例如「12月24日 下午3:05」與「Dec 24 at 3:05 PM」 */
        val SHORT_DATE_TIME = DateStyle(chineseDateTime("M月d日 "), englishFormatter("MMM d 'at' h:mm\u202Fa"))

        /** 年、縮寫的月、日與時間，例如「2026年12月24日 下午3:05」與「Dec 24, 2026 at 3:05 PM」 */
        val DATE_TIME = DateStyle(chineseDateTime("y年M月d日 "), englishFormatter("MMM d, y 'at' h:mm\u202Fa"))

        /** 時間，例如「下午3:05」與「3:05 PM」 */
        val TIME = DateStyle(chineseTime(), englishFormatter("h:mm\u202Fa"))

        /** 縮寫的月、日與星期，例如「12月24日 週四」與「Dec 24 Thu」 */
        val SHORT_DATE_WEEKDAY = DateStyle(chinese = "M月d日 EEE", english = "MMM d EEE")

        /** 匯率的更新時間，二十四小時制，兩種語言相同，例如「4/26 14:05」 */
        val RATE_TIME = DateStyle(chinese = "M/d HH:mm", english = "M/d HH:mm")

        /** 同一年的日期標題，例如「12月24日週四」與「Thu, December 24」 */
        val DAY_TITLE = DateStyle(chinese = "M月d日EEE", english = "EEE, MMMM d")

        /** 其他年份的日期標題，例如「2025年12月24日」與「December 24, 2025」 */
        val DAY_TITLE_WITH_YEAR = DateStyle(chinese = "y年M月d日", english = "MMMM d, y")

        /** 月份標題，例如「2026年12月」與「Dec 2026」 */
        val YEAR_MONTH_TITLE = DateStyle(chinese = "y年M月", english = "MMM y")

        /** 年份標題，例如「2026年」與「2026」 */
        val YEAR_TITLE = DateStyle(chinese = "y年", english = "y")

        /** 年份之下的月份標題，例如「12月」與「December」 */
        val MONTH_TITLE = DateStyle(chinese = "M月", english = "MMMM")

        /** 總覽標題上方的日期，例如「12月24日星期四」與「Thursday, December 24」 */
        val OVERVIEW = DateStyle(chinese = "M月d日EEEE", english = "EEEE, MMMM d")

        /** 完整的日期與時間，兩種語言相同，例如「2026/12/24 15:05:09」 */
        val FULL_TIMESTAMP = DateStyle(chinese = "yyyy/MM/dd HH:mm:ss", english = "yyyy/MM/dd HH:mm:ss")
    }
}

/** 依日期決定的區段標題 */
sealed interface DaySectionTitle {

    /** 今天，文字在字串資源 */
    data object Today : DaySectionTitle

    /** 昨天，文字在字串資源 */
    data object Yesterday : DaySectionTitle

    /**
     * 其他日期
     *
     * @property text 已經格式化的日期
     */
    data class Day(val text: String) : DaySectionTitle
}

/**
 * 讀出共用模組以文字提供的時區
 *
 * @param id 時區識別碼，例如 `Asia/Taipei`；還沒有資料時為 `null`
 * @return 時區；系統不認得時為 `null`，交給 [formatDate] 與 [daySectionTitle] 會顯示「—」
 */
fun zoneIdOrNull(id: String?): ZoneId? = try {
    id?.let { ZoneId.of(it) }
} catch (_: DateTimeException) {
    null
}

/**
 * 顯示日期或時間
 *
 * @param epochMillis Unix 毫秒；沒有時間時為 `null`
 * @param style 顯示樣式
 * @param timeZone 判定日期採用的時區；系統不認得時為 `null`
 * @param locale 畫面使用的語言
 * @return 依語言格式化的文字；沒有時間或時區時為「—」
 */
fun formatDate(
    epochMillis: Long?,
    style: DateStyle,
    timeZone: ZoneId?,
    locale: Locale,
): String {
    if (epochMillis == null || timeZone == null) return UNAVAILABLE_TEXT
    return style.formatter(DisplayLanguage.of(locale)).format(Instant.ofEpochMilli(epochMillis).atZone(timeZone))
}

/**
 * 決定日期的區段標題：今天與昨天是相對日期，今年顯示月日與星期，其他年份顯示年月日
 *
 * @param epochMillis 區段的日期，Unix 毫秒
 * @param nowEpochMillis 判斷今天、昨天與今年的時間，Unix 毫秒
 * @param timeZone 判定日期採用的時區；系統不認得時為 `null`
 * @param locale 畫面使用的語言
 * @return 區段標題；沒有時區時的文字是「—」
 */
fun daySectionTitle(
    epochMillis: Long,
    nowEpochMillis: Long,
    timeZone: ZoneId?,
    locale: Locale,
): DaySectionTitle {
    if (timeZone == null) return DaySectionTitle.Day(UNAVAILABLE_TEXT)
    val day = Instant.ofEpochMilli(epochMillis).atZone(timeZone).toLocalDate()
    val today = Instant.ofEpochMilli(nowEpochMillis).atZone(timeZone).toLocalDate()
    return when {
        day == today -> DaySectionTitle.Today

        day == today.minusDays(1) -> DaySectionTitle.Yesterday

        day.year == today.year ->
            DaySectionTitle.Day(formatDate(epochMillis, DateStyle.DAY_TITLE, timeZone, locale))

        else -> DaySectionTitle.Day(formatDate(epochMillis, DateStyle.DAY_TITLE_WITH_YEAR, timeZone, locale))
    }
}

/**
 * 取得熱度圖標示的星期縮寫，由週一排到週日
 *
 * @param locale 畫面使用的語言
 * @return 七個縮寫，例如「一」與「M」
 */
fun formatWeekdayInitials(locale: Locale): List<String> = when (DisplayLanguage.of(locale)) {
    DisplayLanguage.TRADITIONAL_CHINESE -> chineseWeekdayInitials
    DisplayLanguage.ENGLISH -> englishWeekdayInitials
}

/**
 * 建立正體中文的格式
 *
 * @param pattern 樣式文字
 * @return 以正體中文顯示星期的格式
 */
private fun chineseFormatter(pattern: String): DateTimeFormatter =
    DateTimeFormatter.ofPattern(pattern, DisplayLanguage.TRADITIONAL_CHINESE.nameLocale)

/**
 * 建立英文的格式
 *
 * @param pattern 樣式文字
 * @return 以英文顯示月份與星期的格式
 */
private fun englishFormatter(pattern: String): DateTimeFormatter =
    DateTimeFormatter.ofPattern(pattern, DisplayLanguage.ENGLISH.nameLocale)

/**
 * 建立正體中文的日期與時間
 *
 * @param datePattern 日期的樣式文字，包含和時間之間的空格
 * @return 例如「12月24日 下午3:05」的格式
 */
private fun chineseDateTime(datePattern: String): DateTimeFormatter = DateTimeFormatterBuilder()
    .appendPattern(datePattern)
    .append(chineseTime())
    .toFormatter(DisplayLanguage.TRADITIONAL_CHINESE.nameLocale)

/**
 * 建立正體中文的時間
 *
 * 時段逐時對照，不使用樣式文字的時段：分段依系統的語言資料，可能和 iOS 不同
 *
 * @return 例如「下午3:05」的格式
 */
private fun chineseTime(): DateTimeFormatter {
    val periods = (0L..23L).associateWith { hour ->
        when (hour) {
            in 0L..4L -> "凌晨"
            in 5L..7L -> "清晨"
            in 8L..11L -> "上午"
            12L -> "中午"
            in 13L..18L -> "下午"
            else -> "晚上"
        }
    }
    return DateTimeFormatterBuilder()
        .appendText(ChronoField.HOUR_OF_DAY, periods)
        .appendPattern("h:mm")
        .toFormatter(DisplayLanguage.TRADITIONAL_CHINESE.nameLocale)
}
