package com.leoho.buyledger.ui.format

import com.leoho.buyledger.guards.englishResources
import com.leoho.buyledger.guards.readLocalizedTexts
import com.leoho.buyledger.guards.traditionalChineseResources
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import java.io.File
import java.util.Locale

/** 案例表的位置；單元測試的工作目錄是模組的目錄 */
private val tableFile = File("../../../shared/fixtures/platform/formatting-cases.json")

/** 連續的數字或連續的文字，用來判定兩段日期是否只有空白或標點不同 */
private val textRun = Regex("""\p{Nd}+|\p{L}+""")

/** 案例表的日期樣式；只有這些樣式可以標成平台差異 */
private val dateStyles = mapOf(
    "monthDay" to DateStyle.MONTH_DAY,
    "shortDate" to DateStyle.SHORT_DATE,
    "shortDateTime" to DateStyle.SHORT_DATE_TIME,
    "shortDateWeekday" to DateStyle.SHORT_DATE_WEEKDAY,
    "rateTime" to DateStyle.RATE_TIME,
    "dayTitle" to DateStyle.DAY_TITLE,
    "dayTitleWithYear" to DateStyle.DAY_TITLE_WITH_YEAR,
    "yearMonthTitle" to DateStyle.YEAR_MONTH_TITLE,
    "yearTitle" to DateStyle.YEAR_TITLE,
    "monthTitle" to DateStyle.MONTH_TITLE,
    "overviewDate" to DateStyle.OVERVIEW,
    "fullTimestamp" to DateStyle.FULL_TIMESTAMP,
)

/**
 * 由 iOS 的顯示格式錄製的案例表
 *
 * @property formatVersion 檔案格式的版本
 * @property subject 主題名稱
 * @property cases 全部案例
 */
@Serializable
internal data class FormattingCaseTable(
    val formatVersion: Int,
    val subject: String,
    val cases: List<FormattingCase>,
) {

    /** 讀取案例表 */
    companion object {

        /**
         * 讀出 repo 內的案例表；有不認得的欄位時失敗
         *
         * @return 案例表的內容
         */
        fun read(): FormattingCaseTable = Json.decodeFromString(tableFile.readText())
    }
}

/**
 * 一個案例
 *
 * @property name 案例名稱
 * @property input 要格式化的內容
 * @property expected iOS 在兩種語言顯示的文字
 */
@Serializable
internal data class FormattingCase(
    val name: String,
    val input: FormattingInput,
    val expected: Map<RecordedLanguage, String>,
)

/**
 * 錄製的語言
 *
 * @property locale 交給 Android 格式化的語言
 */
@Serializable
internal enum class RecordedLanguage(val locale: Locale) {

    /** 正體中文 */
    @SerialName("zh-Hant")
    TRADITIONAL_CHINESE(Locale.forLanguageTag("zh-Hant")),

    /** 英文 */
    @SerialName("en")
    ENGLISH(Locale.forLanguageTag("en")),
}

/**
 * 要格式化的內容；只有樣式需要的欄位，金額、比值、筆數與時間不存在時代表讀不懂或沒有資料
 *
 * @property style 顯示樣式，名稱由錄製的 Swift 測試決定
 * @property decimal 金額、比值或數字的十進位字串
 * @property profit 收款與獲利的獲利
 * @property double 浮點數，寫成能讀回同一個值的字串
 * @property count 筆數、已完成的筆數，或月目標的整數百分比
 * @property total 全部的筆數
 * @property minimumFractionDigits 最少的小數位數
 * @property maximumFractionDigits 最多的小數位數
 * @property currencyCode 幣別代碼
 * @property names 要連接的名稱
 * @property epochMillis 時間，Unix 毫秒
 * @property timeZone 判定日期採用的時區；可以是系統不認得的時區
 * @property androidDifferences Android 顯示的文字和 iOS 不同的語言
 */
@Serializable
internal data class FormattingInput(
    val style: String,
    val decimal: String? = null,
    val profit: String? = null,
    val double: String? = null,
    val count: Int? = null,
    val total: Int? = null,
    val minimumFractionDigits: Int? = null,
    val maximumFractionDigits: Int? = null,
    val currencyCode: String? = null,
    val names: List<String> = emptyList(),
    val epochMillis: Long? = null,
    val timeZone: String? = null,
    val androidDifferences: List<AndroidDifference> = emptyList(),
)

/**
 * 一種語言可以接受的平台差異
 *
 * @property language 有差異的語言
 * @property text Android 顯示的文字
 * @property reason 不和 iOS 相同的理由
 */
@Serializable
internal data class AndroidDifference(
    val language: RecordedLanguage,
    val text: String,
    val reason: String,
)

/**
 * 檢查一個案例在兩種語言顯示的文字
 *
 * @receiver 要檢查的案例
 * @param format 依內容與語言產生 Android 的文字
 * @return 每個問題一則說明，包含案例名稱與語言；沒有問題時是空清單
 */
internal fun FormattingCase.problems(format: (FormattingInput, Locale) -> String = ::androidText): List<String> =
    RecordedLanguage.entries.mapNotNull { language ->
        val recorded = expected[language]
        val problem = if (recorded == null) {
            "沒有錄製的文字"
        } else {
            val difference = input.androidDifferences.singleOrNull { it.language == language }
            difference?.problem(input.style, recorded)
                ?: mismatch(expected = difference?.text ?: recorded, actual = format(input, language.locale))
        }
        problem?.let { "「$name」(${language.locale.toLanguageTag()})：$it" }
    }

/**
 * 檢查平台差異是否可以接受
 *
 * @receiver 案例標示的差異
 * @param style 案例的顯示樣式
 * @param recorded iOS 錄製的文字
 * @return 不能接受的原因；可以接受時為 `null`
 */
private fun AndroidDifference.problem(style: String, recorded: String): String? = when {
    style !in dateStyles -> "只有日期可以標成平台差異"

    reason.isBlank() -> "平台差異沒有寫理由"

    text == recorded -> "兩個平台的文字相同，不需要標成平台差異"

    text.runs() != recorded.runs() ->
        "平台差異超出空白與標點：錄製「${recorded.escaped()}」，Android「${text.escaped()}」"

    else -> null
}

/**
 * 比對 Android 實際顯示的文字
 *
 * @param expected 應該顯示的文字
 * @param actual 實際顯示的文字
 * @return 兩段文字；相同時為 `null`
 */
private fun mismatch(expected: String, actual: String): String? =
    if (actual == expected) null else "預期「${expected.escaped()}」，實際「${actual.escaped()}」"

/**
 * 拆成連續的數字與連續的文字，略過空白與標點
 *
 * @receiver 日期的文字
 * @return 依出現順序的片段
 */
private fun String.runs(): List<String> = textRun.findAll(this).map { it.value }.toList()

/**
 * 把一般空格以外的空白與文字方向的記號寫成跳脫字元，失敗訊息才看得出差別
 *
 * @receiver 要寫進訊息的文字
 * @return 例如「CHF\u00a01,234」
 */
private fun String.escaped(): String = map {
    val isInvisible = it != ' ' && (it.isWhitespace() || it.category == CharCategory.FORMAT)
    if (isInvisible) "\\u%04x".format(it.code) else it.toString()
}.joinToString("")

/**
 * 以 Android 的格式化產生文字
 *
 * @param input 要格式化的內容
 * @param locale 畫面使用的語言
 * @return 顯示的文字
 */
private fun androidText(input: FormattingInput, locale: Locale): String {
    val decimal = input.decimal
    return when (input.style) {
        "twd" -> formatTwd(decimal, locale)

        "twdAlwaysSigned" -> formatTwd(decimal, locale, AmountSign.ALWAYS)

        "twdSignedExceptZero" -> formatTwd(decimal, locale, AmountSign.EXCEPT_ZERO)

        "twdDeduction" -> formatDeduction(decimal, locale)

        "twdFromDouble" -> formatTwd(input.required("double") { double }.toDouble(), locale)

        "currency" -> formatCurrency(
            amount = decimal,
            currencyCode = input.required("currencyCode") { currencyCode },
            locale = locale,
            hasGlyph = { true },
        )

        "revenueAndProfit" -> formatRevenueAndProfit(decimal, input.profit, locale)

        "goalProgress" -> formatGoalProgress(input.required("count") { count }, decimal, locale)

        "percent" -> formatPercent(decimal, input.fractionDigits())

        "percentFromDouble" -> formatPercent(input.required("double") { double }.toDouble(), input.fractionDigits())

        "percentUpToOneFractionDigit" -> formatPercent(decimal, 0..1)

        "percentPoints" -> formatPercentPoints(decimal, input.fractionDigits())

        "feePercent" -> formatFeePercent(decimal)

        "trendPercent" -> formatTrendPercent(decimal)

        "monthOverMonthArrow" -> formatMonthOverMonth(decimal, MonthOverMonthStyle.ARROW_PERCENT)

        "monthOverMonthPercent" -> formatMonthOverMonth(decimal, MonthOverMonthStyle.SIGNED_PERCENT)

        "monthOverMonthPoints" -> formatMonthOverMonth(decimal, MonthOverMonthStyle.SIGNED_POINTS)

        "number" -> formatNumber(decimal, input.fractionDigits())

        "rate" -> formatRate(decimal)

        "defaultNumber" -> formatNumber(decimal)

        "inputNumber" -> formatNumber(decimal, input.fractionDigits(), isGrouped = false)

        "numberUpToOneFractionDigit" -> formatNumber(decimal, 0..1)

        "count" -> formatCount(input.count)

        "countInText" -> countInText(input.required("count") { count }, locale)

        "progressCount" -> formatProgress(input.required("count") { count }, input.required("total") { total })

        "names" -> joinNames(input.names)

        "namesOmittingBlank" -> joinNames(input.names, omitsBlank = true)

        "conjunction" -> formatConjunction(input.names, locale)

        "currencyName" -> currencyName(input.required("currencyCode") { currencyCode }, locale)

        "currencySearchName" -> currencySearchName(input.required("currencyCode") { currencyCode }, locale)

        "weekdayInitials" -> formatWeekdayInitials(locale).joinToString(" ")

        else -> {
            val style = requireNotNull(dateStyles[input.style]) { "沒有對應 ${input.style} 的 Android 格式" }
            formatDate(input.epochMillis, style, zoneIdOrNull(input.required("timeZone") { timeZone }), locale)
        }
    }
}

/**
 * 客戶筆數的文字裡數字的部分，和 iOS 錄製時一樣取第一個空格之前
 *
 * 讀出真正的字串資源，再帶入畫面傳給它的文字；字串改成以 `%d` 帶入時會丟出例外
 *
 * @param count 筆數
 * @param locale 畫面使用的語言
 * @return 例如「1,234」
 */
private fun countInText(count: Int, locale: Locale): String {
    val isEnglish = DisplayLanguage.of(locale) == DisplayLanguage.ENGLISH
    val resources = if (isEnglish) englishResources else traditionalChineseResources
    val name = "customers_list_label_order_count (${if (isEnglish && count == 1) "one" else "other"})"
    val template = readLocalizedTexts(resources.inputStream()).single { it.name == name }.text
    return template.format(locale, formatCount(count)).substringBefore(' ')
}

/**
 * 案例指定的小數位數
 *
 * @receiver 要格式化的內容
 * @return 最少與最多的小數位數
 */
private fun FormattingInput.fractionDigits(): IntRange {
    val minimum = required("minimumFractionDigits") { minimumFractionDigits }
    val maximum = required("maximumFractionDigits") { maximumFractionDigits }
    return minimum..maximum
}

/**
 * 取得樣式需要的欄位
 *
 * @receiver 要格式化的內容
 * @param field 欄位名稱，寫進失敗訊息
 * @param value 讀出欄位
 * @return 欄位的值；案例沒有這個欄位時失敗
 */
private fun <T : Any> FormattingInput.required(field: String, value: FormattingInput.() -> T?): T =
    requireNotNull(value()) { "$style 的案例需要 $field" }
