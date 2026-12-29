package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.coremodel.LocalizedStandardNameCollator
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlin.math.sign
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** Android 測試用的名稱排序和 iOS 正式排序的比較 */
class NaturalAsciiCollatorFixtureTest {

    /** 驗證對照檔輸入的每兩個名稱，兩種排序的先後都相同；搜尋的對照檔不排序，名稱刻意不用英數 */
    @Test
    fun compare_對照檔的所有名稱_和正式排序相同() {
        // Given
        val sortedFixtures = parityFixtures.filter { it.subject != "order-search-subtotal" }
        val names = sortedFixtures.flatMap { it.cases }.flatMap { names(it.input) }.distinct()
        val asciiCollator = NaturalAsciiCollator()
        val localizedCollator = LocalizedStandardNameCollator()

        // When
        val differences = names.flatMap { lhs -> names.map { rhs -> lhs to rhs } }.filter { (lhs, rhs) ->
            asciiCollator.compare(lhs, rhs).sign != localizedCollator.compare(lhs, rhs).sign
        }

        // Then
        assertEquals(parityFixtures.size - 1, sortedFixtures.size)
        assertTrue(names.size > 20, "只找到 ${names.size} 個名稱")
        assertEquals(emptyList(), differences)
    }

    /**
     * 收集鍵名以 `name` 或 `names` 結尾 (不分大小寫)，或鍵名為 `categories` 的欄位中的字串
     *
     * @param element 要搜尋的 JSON 節點
     * @param isName 目前節點是否位於名稱欄位底下；陣列沿用這個值，物件的子節點依自己的鍵名判斷
     * @return 名稱欄位中的字串，依 JSON 中出現的順序；非字串的值略過，沒有時是空清單
     */
    private fun names(element: JsonElement, isName: Boolean = false): List<String> = when (element) {
        is JsonObject -> element.flatMap { (key, value) ->
            names(value, isName = key.lowercase().removeSuffix("s").endsWith("name") || key == "categories")
        }

        is JsonArray -> element.flatMap { names(it, isName) }

        is JsonPrimitive -> if (isName && element.isString) listOf(element.content) else emptyList()
    }
}
