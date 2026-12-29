package com.leoho.buyledger.platform

import androidx.test.platform.app.InstrumentationRegistry
import org.json.JSONArray
import org.json.JSONObject
import java.util.Locale
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** 測試以系統的 ICU 規則排序名稱；JVM 測試沒有 `android.icu`，只能在裝置上執行 */
class IcuNameCollatorTest {

    /** 依台灣中文排序的規則 */
    private val collator = IcuNameCollator(locale = { Locale.forLanguageTag("zh-TW") })

    /** 中文與英文的規則；英數名稱在兩種語言的順序要相同 */
    private val collators = listOf("zh-TW", "en-US").map { tag -> IcuNameCollator { Locale.forLanguageTag(tag) } }

    // spectra-scenario: android-app / Ordering the recorded ASCII names
    /** 驗證三份對照檔中由名稱決定先後的列，中文與英文語言都排出記錄的順序 */
    @Test
    fun compare_對照檔的名稱_和記錄的順序相同() {
        // Given
        val recorded = readRecordedOrders()

        // When / Then
        recorded.forEach { (fixture, orders) ->
            assertTrue(orders.isNotEmpty(), "$fixture 沒有由名稱決定先後的列")
            orders.forEach { names ->
                collators.forEach { assertEquals(names, names.asReversed().sortedWith(it::compare), fixture) }
            }
        }
    }

    // spectra-scenario: android-app / Ordering the recorded ASCII names / numbers and letter case
    /** 驗證數字依數值比較，大小寫不影響不同名稱的先後 */
    @Test
    fun compare_數字與大小寫混合_依數值排序() {
        // Given
        val names = listOf("Item 10", "item 2", "Item 1")

        // When
        val sorted = names.sortedWith(collator::compare)

        // Then
        assertEquals(listOf("Item 1", "item 2", "Item 10"), sorted)
    }

    /** 驗證共用模組測試排序時使用的名稱，中文與英文語言都排出和那裡相同的順序 */
    @Test
    fun compare_共用模組測試的名稱_和共用模組的順序相同() {
        // Given
        val names = listOf("Item 10", "banana", "Item", "Apple", "item", "Item 2")

        // When
        val sorted = collators.map { names.sortedWith(it::compare) }

        // Then
        val expected = listOf("Apple", "banana", "item", "Item", "Item 2", "Item 10")
        assertEquals(List(collators.size) { expected }, sorted)
    }

    // spectra-scenario: android-app / Names that differ only in letter case
    /** 驗證只差大小寫時小寫在前，和原本的順序無關 */
    @Test
    fun compare_只差大小寫_小寫在前() {
        // Given
        val names = listOf("amy", "Amy")

        // When
        val sorted = listOf(names, names.asReversed()).map { it.sortedWith(collator::compare) }

        // Then
        assertEquals(listOf(names, names), sorted)
    }

    /** 驗證規則視為相同的不同名稱依字碼排序，和原本的順序無關 */
    @Test
    fun compare_規則視為相同的不同名稱_依字碼排序() {
        // Given
        val decomposed = "Cafe\u0301"
        val precomposed = "Caf\u00E9"
        val names = listOf(decomposed, precomposed)

        // When
        val sorted = listOf(names, names.asReversed()).map { it.sortedWith(collator::compare) }

        // Then
        assertEquals(listOf(names, names), sorted)
    }

    /** 驗證執行中更改 App 語言後，同一個物件改用新語言的規則：台灣中文依筆畫，中國中文依拼音 */
    @Test
    fun compare_更改語言_改用新語言的規則() {
        // Given
        var locale = Locale.forLanguageTag("zh-TW")
        val collator = IcuNameCollator(locale = { locale })
        val names = listOf("丁", "一")

        // When
        val byStroke = names.sortedWith(collator::compare)
        locale = Locale.forLanguageTag("zh-CN")
        val byPinyin = names.sortedWith(collator::compare)

        // Then
        assertEquals(listOf("一", "丁"), byStroke)
        assertEquals(listOf("丁", "一"), byPinyin)
    }

    /**
     * 讀取三份對照檔中由名稱決定先後的列
     *
     * @return 對照檔的名稱，以及每一組要依序排列的名稱
     */
    private fun readRecordedOrders(): Map<String, List<List<String>>> = mapOf(
        "customer-rows" to readOrders("customer-rows") { expected ->
            tiedNames(expected.getJSONArray("rows"), nameKey = "name", amountKey = "totalSpent")
        },
        "campaign-summary" to readOrders("campaign-summary") { expected ->
            listOf(expected.getJSONArray("distribution").objects().map { it.getString("customerName") })
        },
        "insights-stats" to readOrders("insights-stats") { expected ->
            val fees = expected
                .getJSONArray("costSegments")
                .objects()
                .map { it.getString("id") }
                .filter { it.startsWith(FEE_PREFIX) }
                .map { it.removePrefix(FEE_PREFIX) }
            tiedNames(expected.getJSONArray("categories"), nameKey = "name", amountKey = "profit") +
                tiedNames(expected.getJSONArray("campaignRanking"), nameKey = "campaignName", amountKey = "profit") +
                listOf(fees)
        },
    )

    /**
     * 讀取一份對照檔
     *
     * @param fixture 對照檔的名稱，不含副檔名
     * @param read 從一個案例的預期結果取出每一組名稱
     * @return 每個案例的每一組名稱，只留下兩個以上的
     */
    private fun readOrders(fixture: String, read: (JSONObject) -> List<List<String>>): List<List<String>> {
        val assets = InstrumentationRegistry.getInstrumentation().context.assets
        val text = assets.open("$fixture.json").bufferedReader().use { it.readText() }
        return JSONObject(text)
            .getJSONArray("cases")
            .objects()
            .flatMap { read(it.getJSONObject("expected")) }
            .filter { it.size > 1 }
    }

    /**
     * 取出金額相同、改由名稱決定先後的列
     *
     * @param rows 先依金額再依名稱排序的列
     * @param nameKey 名稱的欄位
     * @param amountKey 金額的欄位
     * @return 金額相同的每一組名稱
     */
    private fun tiedNames(
        rows: JSONArray,
        nameKey: String,
        amountKey: String,
    ): List<List<String>> = rows
        .objects()
        .groupBy { it.getString(amountKey) }
        .values
        .map { tied -> tied.map { it.getString(nameKey) } }

    /**
     * 把陣列轉成清單
     *
     * @receiver 每一個元素都是物件的陣列
     * @return 依原本順序的物件
     */
    private fun JSONArray.objects(): List<JSONObject> = List(length()) { getJSONObject(it) }

    /** 測試共用的常數 */
    private companion object {

        /** 費用列的識別碼開頭，後面接費用項目的名稱 */
        const val FEE_PREFIX = "fee:"
    }
}
