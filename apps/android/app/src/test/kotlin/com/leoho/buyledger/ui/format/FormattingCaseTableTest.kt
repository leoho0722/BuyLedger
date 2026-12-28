package com.leoho.buyledger.ui.format

import java.util.Locale
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** 以 iOS 錄製的案例表驗證 Android 的顯示格式，並測試平台差異的判定 */
class FormattingCaseTableTest {

    // spectra-scenario: android-app / Formatting a recorded amount
    /** 驗證每個案例在兩種語言都和 iOS 錄製的文字相同 */
    @Test
    fun problems_錄製的每個案例_和iOS的文字相同() {
        // Given
        val cases = FormattingCaseTable.read().cases

        // When
        val problems = cases.flatMap { it.problems() }

        // Then
        assertTrue(cases.isNotEmpty(), "案例表沒有案例，要先由 iOS 的 FormattingCaseTests 錄製")
        assertEquals("", problems.joinToString("\n"))
    }

    /** 驗證字串裡的筆數取自字串資源，兩種語言都有千分位 */
    @Test
    fun problems_字串裡的筆數_取自字串資源而且有千分位() {
        // Given
        val thousands = FormattingCase(
            name = "thousands",
            input = FormattingInput(style = "countInText", count = 1_234),
            expected = RecordedLanguage.entries.associateWith { "1,234" },
        )

        // When
        val problems = thousands.problems()

        // Then
        assertEquals(emptyList(), problems)
    }

    // spectra-scenario: android-app / An amount marked as a platform difference
    /** 驗證金額與百分比標成平台差異時失敗並指出案例 */
    @Test
    fun problems_金額與百分比標成平台差異_指出案例() {
        for (style in listOf("twd", "percent")) {
            // Given
            val marked = englishCase(style, recorded = "NT$1", android = "NT$ 1")

            // When
            val problems = marked.problems { _, locale -> marked.androidText(locale) }

            // Then
            assertEquals(listOf("「marked case」(en)：只有日期可以標成平台差異"), problems)
        }
    }

    // spectra-scenario: android-app / A date that differs only in punctuation
    /** 驗證日期只有標點不同而且寫了理由時通過 */
    @Test
    fun problems_日期只有標點不同_沒有問題() {
        // Given
        val marked = englishCase("shortDate", recorded = "Dec 22", android = "Dec. 22")

        // When
        val problems = marked.problems { _, locale -> marked.androidText(locale) }

        // Then
        assertEquals(emptyList(), problems)
    }

    // spectra-scenario: android-app / A date in a different order
    /** 驗證日期的月日對調時失敗並指出案例 */
    @Test
    fun problems_日期的月日對調_指出案例() {
        // Given
        val marked = englishCase("monthDay", recorded = "12/22", android = "22/12")

        // When
        val problems = marked.problems { _, locale -> marked.androidText(locale) }

        // Then
        assertEquals(
            listOf("「marked case」(en)：平台差異超出空白與標點：錄製「12/22」，Android「22/12」"),
            problems,
        )
    }

    /** 驗證平台差異沒有理由時失敗並指出案例 */
    @Test
    fun problems_平台差異沒有理由_指出案例() {
        // Given
        val marked = englishCase("shortDate", recorded = "Dec 22", android = "Dec. 22", reason = " ")

        // When
        val problems = marked.problems { _, locale -> marked.androidText(locale) }

        // Then
        assertEquals(listOf("「marked case」(en)：平台差異沒有寫理由"), problems)
    }

    /** 驗證標示的文字和 iOS 相同時失敗，不會留下用不到的差異 */
    @Test
    fun problems_標示的文字和iOS相同_指出案例() {
        // Given
        val marked = englishCase("shortDate", recorded = "Dec 22", android = "Dec 22")

        // When
        val problems = marked.problems { _, locale -> marked.androidText(locale) }

        // Then
        assertEquals(listOf("「marked case」(en)：兩個平台的文字相同，不需要標成平台差異"), problems)
    }

    /** 驗證 Android 實際的文字和標示的不同時失敗，訊息寫出看不見的空白 */
    @Test
    fun problems_實際的文字和標示的不同_指出兩段文字() {
        // Given
        val marked = englishCase("shortDate", recorded = "Dec 22", android = "Dec. 22")

        // When
        val problems = marked.problems { _, locale ->
            if (locale.language == "en") "Dec.\u00A022" else marked.androidText(locale)
        }

        // Then
        assertEquals(listOf("「marked case」(en)：預期「Dec. 22」，實際「Dec.\\u00a022」"), problems)
    }

    /**
     * 建立英文標成平台差異的案例；正體中文沒有差異
     *
     * @param style 顯示樣式
     * @param recorded iOS 錄製的英文
     * @param android Android 顯示的英文
     * @param reason 差異的理由
     * @return 測試用的案例
     */
    private fun englishCase(
        style: String,
        recorded: String,
        android: String,
        reason: String = "系統的縮寫有句點",
    ): FormattingCase {
        val difference = AndroidDifference(RecordedLanguage.ENGLISH, android, reason)
        return FormattingCase(
            name = "marked case",
            input = FormattingInput(style = style, androidDifferences = listOf(difference)),
            expected = mapOf(
                RecordedLanguage.TRADITIONAL_CHINESE to "錄製的文字",
                RecordedLanguage.ENGLISH to recorded,
            ),
        )
    }

    /**
     * 案例要求 Android 顯示的文字
     *
     * @receiver 測試用的案例
     * @param locale 畫面使用的語言
     * @return 英文是標示的差異，正體中文是錄製的文字
     */
    private fun FormattingCase.androidText(locale: Locale): String {
        val language = RecordedLanguage.entries.single { it.locale == locale }
        return input.androidDifferences.find { it.language == language }?.text ?: expected.getValue(language)
    }
}
