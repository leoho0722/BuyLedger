package com.leoho.buyledger.guards

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** 掃描兩份字串資源能從文字看出來的規則；缺少的翻譯與數量由 Lint 檢查 */
class LocalizedTextScanTest {

    /** 驗證正體中文與英文的每則文字都符合規則 */
    @Test
    fun problems_兩份字串資源_沒有違反規則的文字() {
        // Given
        val texts = readAllTexts()

        // When
        val problems = texts.flatMap { it.problems }

        // Then
        assertTrue(texts.isNotEmpty(), "沒有讀到字串資源")
        assertEquals("", problems.joinToString("\n"))
    }

    /** 驗證會超過 999 的筆數都以格式化後的文字帶入；`%d` 不會加上千分位，只有允許清單的變數可以使用 */
    @Test
    fun integerVariables_兩份字串資源_只有允許清單的變數() {
        // When
        val variables = readAllTexts().flatMap { it.integerVariables }.toSet()

        // Then
        assertEquals(emptySet(), variables - integerAllowances.keys, "改用 %s 並傳入 formatCount 的結果")
    }

    /** 驗證允許清單的每一項都還有文字使用，不留下用不到的例外 */
    @Test
    fun integerAllowances_兩份字串資源_每一項都有使用() {
        // When
        val variables = readAllTexts().flatMap { it.integerVariables }.toSet()

        // Then
        assertEquals(emptySet(), integerAllowances.keys - variables)
    }

    /** 驗證以整數帶入的變數指出資源名稱與位置，複數資源的每個數量算同一個，以文字帶入的不算 */
    @Test
    fun integerVariables_整數與文字的變數_只指出整數的位置() {
        // Given
        val texts = read(
            """
            <string name="unpositioned">共 %d 筆</string>
            <string name="text">共 %1${'$'}s 筆</string>
            <plurals name="mixed">
                <item quantity="one">%1${'$'}s, %2${'$'}d order</item>
                <item quantity="other">%1${'$'}s, %2${'$'}d orders</item>
            </plurals>
            """,
        )

        // When
        val variables = texts.flatMap { it.integerVariables }.toSet()

        // Then
        assertEquals(setOf("unpositioned:1", "mixed:2"), variables)
    }

    /** 驗證英文的變數和正體中文相同 */
    @Test
    fun variableDifferences_英文和正體中文_變數相同() {
        // Given
        val base = readLocalizedTexts(traditionalChineseResources.inputStream())
        val english = readLocalizedTexts(englishResources.inputStream())

        // When
        val differences = english.variableDifferences(base)

        // Then
        assertEquals("", differences.joinToString("\n"))
    }

    // spectra-scenario: android-app / A percentage written in a resource
    /** 驗證數字或變數後面寫死百分比時指出資源名稱，數字後面接變數不算 */
    @Test
    fun problems_寫死的百分比_指出資源名稱() {
        // Given
        val texts = read(
            """
            <string name="written">折扣 20%</string>
            <string name="escaped">折扣 %1${'$'}s%%</string>
            <string name="rate">1 %1${'$'}s = %2${'$'}s TWD</string>
            """,
        )

        // When
        val problems = texts.flatMap { it.problems }

        // Then
        assertEquals(listOf("written", "escaped"), problems.map { it.substringBefore(' ') })
    }

    // spectra-scenario: android-app / Two variables without positions
    /** 驗證兩個變數有一個沒有位置時指出資源名稱與數量，只有一個變數時不需要位置 */
    @Test
    fun problems_兩個變數有一個沒有位置_指出資源名稱() {
        // Given
        val texts = read(
            """
            <string name="single">共 %d 筆</string>
            <plurals name="mixed"><item quantity="other">%1${'$'}d 筆，%s</item></plurals>
            """,
        )

        // When
        val problems = texts.flatMap { it.problems }

        // Then
        assertEquals(listOf("mixed (other)"), problems.map { it.substringBefore(" 有") })
    }

    /** 驗證翻譯少一個變數時指出資源名稱，順序不同不算；多出來的數量和 `other` 比較 */
    @Test
    fun variableDifferences_少一個變數_指出資源名稱() {
        // Given
        val base = read(
            """
            <string name="reordered">%1${'$'}s 的 %2${'$'}s</string>
            <plurals name="count"><item quantity="other">%1${'$'}d 筆</item></plurals>
            """,
        )
        val translation = read(
            """
            <string name="reordered">%2${'$'}s of %1${'$'}s</string>
            <plurals name="count">
                <item quantity="one">An order</item>
                <item quantity="other">%1${'$'}d orders</item>
            </plurals>
            """,
        )

        // When
        val differences = translation.variableDifferences(base)

        // Then
        assertEquals(listOf("count (one)"), differences.map { it.substringBefore(" 的變數") })
    }

    /**
     * 讀出兩份字串資源的全部文字
     *
     * @return 正體中文在前，英文在後
     */
    private fun readAllTexts(): List<LocalizedText> = listOf(traditionalChineseResources, englishResources)
        .flatMap { readLocalizedTexts(it.inputStream()) }

    /**
     * 讀出測試用的字串資源
     *
     * @param resources `<resources>` 裡面的內容
     * @return 依順序的文字
     */
    private fun read(resources: String): List<LocalizedText> =
        readLocalizedTexts("<resources>$resources</resources>".byteInputStream())

    /** 可以用 `%d` 的變數 */
    private companion object {

        /** 照片張數不需要千分位的理由 */
        const val PHOTO_REASON = "一筆訂單的照片張數有上限"

        /** 圖表資料的數量不需要千分位的理由 */
        const val CHART_REASON = "圖表的期數與區段不會超過 999"

        /** 週數不需要千分位的理由 */
        const val WEEK_REASON = "熱度圖的週數固定"

        /** 狀態碼不需要千分位的理由 */
        const val STATUS_REASON = "HTTP 狀態碼不是數量"

        /** 資源名稱與位置，以及不需要千分位的理由 */
        val integerAllowances = mapOf(
            "customers_list_label_top_count:1" to "固定的前幾名",
            "customers_rank:1" to "固定的前幾名",
            "orders_detail_label_quantity:1" to "一項商品的數量最多 999",
            "orders_edit_label_order_photos_count:1" to PHOTO_REASON,
            "orders_edit_label_order_photos_count:2" to PHOTO_REASON,
            "orders_edit_message_photo_import_failed_notice:1" to PHOTO_REASON,
            "orders_edit_message_photo_limit_notice:1" to PHOTO_REASON,
            "orders_edit_message_photos_unavailable_notice:1" to PHOTO_REASON,
            "orders_merge_message_photo_limit_notice:1" to PHOTO_REASON,
            "orders_merge_message_photo_limit_notice:2" to PHOTO_REASON,
            "orders_merge_message_photo_limit_notice:3" to PHOTO_REASON,
            "orders_merge_message_photo_limit_notice:4" to PHOTO_REASON,
            "common_ui_accessibility_bar_chart_summary:1" to CHART_REASON,
            "common_ui_accessibility_donut_chart_summary:1" to CHART_REASON,
            "dashboard_overview_accessibility_trend_up:1" to CHART_REASON,
            "dashboard_overview_accessibility_trend_down:1" to CHART_REASON,
            "dashboard_overview_accessibility_trend_flat:1" to CHART_REASON,
            "insights_chart_label_heatmap_past_weeks:1" to WEEK_REASON,
            "insights_chart_accessibility_heatmap_empty:1" to WEEK_REASON,
            "insights_chart_accessibility_heatmap_summary:1" to WEEK_REASON,
            "insights_chart_accessibility_weekday_week:2" to WEEK_REASON,
            "fx_rates_message_http_error_code:1" to STATUS_REASON,
            "quote_calculator_message_http_error_code:1" to STATUS_REASON,
            "ai_summary_message_server_error_status_code:1" to STATUS_REASON,
        )
    }
}
