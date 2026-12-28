package com.leoho.buyledger.guards

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 比對兩個平台同名的文字；文字以 iOS 為準，只改其中一邊時失敗 */
class CrossPlatformTextTest {

    /** Android 在每種語言顯示的文字；沒有翻譯的資源和系統一樣顯示正體中文 */
    private val androidTexts: Map<String, Map<String, QuantityTexts>> = run {
        val base = readLocalizedTexts(traditionalChineseResources.inputStream()).byQuantity()
        val english = readLocalizedTexts(englishResources.inputStream()).byQuantity()
        mapOf(TRADITIONAL_CHINESE to base, ENGLISH to base + english)
    }

    /** iOS 在每種語言顯示的文字 */
    private val iosTexts: Map<String, Map<String, QuantityTexts>> =
        androidTexts.keys.associateWith { readStringCatalog(iosStringCatalog.readText(), it) }

    /** 目前全部的差異，包含允許清單的 */
    private val currentDifferences: List<TextDifference> =
        androidTexts.flatMap { (language, texts) -> textDifferences(language, texts, iosTexts.getValue(language)) }

    /** 驗證同名的文字在兩種語言都相同，只有允許清單的可以不同 */
    @Test
    fun textDifferences_兩個平台的字串_只有允許清單的差異() {
        // When
        val unexpected = currentDifferences.filterNot { difference -> allowances.any { it.covers(difference) } }

        // Then
        assertEquals("", unexpected.joinToString("\n"), "兩個平台的文字要一起改，刻意不同時在 allowances 寫理由")
    }

    /** 驗證允許清單的每一項都還有差異，不留下用不到的例外 */
    @Test
    fun allowances_兩個平台的字串_每一項都有使用() {
        // When
        val unused = allowances.filter { allowance -> currentDifferences.none { allowance.covers(it) } }

        // Then
        assertEquals("", unused.joinToString("\n"))
    }

    /** 驗證同名的文字沒有少於下限；名稱對不起來的文字不會比對，全部對不起來時其他測試仍會通過 */
    @Test
    fun resourceNames_兩個平台的字串_同名的不少於下限() {
        // When
        val names = androidTexts.getValue(TRADITIONAL_CHINESE).keys intersect
            iosTexts.getValue(TRADITIONAL_CHINESE).keys

        // Then
        assertTrue(names.size >= MINIMUM_SHARED_NAMES, "同名的文字只剩 ${names.size} 則，確認兩個平台的命名是否改變")
    }

    /** 驗證 iOS 已經有的文字都使用對應的名稱，否則不會比對 */
    @Test
    fun misnamedResources_兩個平台的字串_文字相同時名稱也相同() {
        // When
        val misnamed = misnamedResources(androidTexts, iosTexts)

        // Then
        assertEquals("", misnamed.joinToString("\n"), "改用 iOS 的鍵對應的名稱")
    }

    /** 驗證兩種語言都相同才算同一則文字，指出應該使用的名稱 */
    @Test
    fun misnamedResources_兩種語言都相同_指出應該使用的名稱() {
        // Given
        val android = mapOf(
            TRADITIONAL_CHINESE to mapOf("retry" to mapOf("other" to "重試"), "again" to mapOf("other" to "重試")),
            ENGLISH to mapOf("retry" to mapOf("other" to "Retry"), "again" to mapOf("other" to "Again")),
        )
        val ios = mapOf(
            TRADITIONAL_CHINESE to mapOf("common_action_retry" to mapOf("other" to "重試")),
            ENGLISH to mapOf("common_action_retry" to mapOf("other" to "Retry")),
        )

        // When
        val misnamed = misnamedResources(android, ios)

        // Then
        assertEquals(listOf("retry → common_action_retry"), misnamed)
    }

    /** 驗證 iOS 的鍵換成 Android 的資源名稱，數字不和前面的單字分開 */
    @Test
    fun readStringCatalog_小駝峰的鍵_換成資源名稱() {
        // Given
        val catalog = """{"strings": {"orders.edit.label.addOrder": {}, "common.general.label.ldOrders2": {}}}"""

        // When
        val names = readStringCatalog(catalog, ENGLISH).keys

        // Then
        assertEquals(setOf("orders_edit_label_add_order", "common_general_label_ld_orders2"), names)
    }

    /** 驗證變數的型別與跳脫字元只是寫法不同，不算差異 */
    @Test
    fun textDifferences_只有寫法不同_沒有差異() {
        // Given
        val android = readResources("""<string name="$NAME">%1${'$'}s orders can\'t use %2${'$'}s</string>""")
        val ios = readCatalog(unit("%lld orders can't use %@"))

        // When
        val differences = textDifferences(ENGLISH, android, ios)

        // Then
        assertEquals(emptyList(), differences)
    }

    /** 驗證文字不同時指出語言、名稱與兩邊的文字 */
    @Test
    fun textDifferences_文字不同_指出兩邊的文字() {
        // Given
        val android = readResources("""<string name="$NAME">Order Total</string>""")
        val ios = readCatalog(unit("Total"))

        // When
        val differences = textDifferences(ENGLISH, android, ios)

        // Then
        assertEquals(listOf("en $NAME (other)：Android「Order Total」，iOS「Total」"), differences.map { it.toString() })
    }

    /** 驗證變數的順序不同也算差異，兩邊帶入的內容才會在相同的位置 */
    @Test
    fun textDifferences_變數的順序不同_算差異() {
        // Given
        val android = readResources("""<string name="$NAME">%2${'$'}s of %1${'$'}s</string>""")
        val ios = readCatalog(unit("%@ of %@"))

        // When
        val differences = textDifferences(ENGLISH, android, ios)

        // Then
        assertEquals(listOf(NAME), differences.map { it.name })
    }

    /** 驗證只有一個平台分數量時，指出另一個平台缺少的數量 */
    @Test
    fun textDifferences_只有一個平台分數量_指出缺少的數量() {
        // Given
        val plain = """<string name="$NAME">%1${'$'}s orders</string>"""
        val plural = """
            <plurals name="$NAME">
                <item quantity="one">%1${'$'}s order</item>
                <item quantity="other">%1${'$'}s orders</item>
            </plurals>
        """
        val iosPlain = unit("%lld orders")
        val iosPlural = """{"variations": {"plural": {"one": ${unit("%lld order")}, "other": $iosPlain}}}"""

        // When
        val onlyAndroid = textDifferences(ENGLISH, readResources(plural), readCatalog(iosPlain))
        val onlyIos = textDifferences(ENGLISH, readResources(plain), readCatalog(iosPlural))
        val both = textDifferences(ENGLISH, readResources(plural), readCatalog(iosPlural))

        // Then
        assertEquals(listOf(TextDifference(ENGLISH, NAME, "one", android = "%1\$s order", ios = null)), onlyAndroid)
        assertEquals(listOf(TextDifference(ENGLISH, NAME, "one", android = null, ios = "%lld order")), onlyIos)
        assertEquals(emptyList(), both)
    }

    /** 驗證 iOS 只把句子的一部分依數量分開時，代回整句再比對 */
    @Test
    fun textDifferences_iOS句子的一部分分數量_和整句分數量相同() {
        // Given
        val android = readResources(
            """
            <plurals name="$NAME">
                <item quantity="one">%1${'$'}d weeks, up to %2${'$'}s order a day</item>
                <item quantity="other">%1${'$'}d weeks, up to %2${'$'}s orders a day</item>
            </plurals>
            """,
        )
        val plural = """{"plural": {"one": ${unit("%arg order")}, "other": ${unit("%arg orders")}}}"""
        val ios = readCatalog(
            """
            {
                "stringUnit": {"value": "%1${'$'}lld weeks, up to %#@orders@ a day"},
                "substitutions": {"orders": {"argNum": 2, "formatSpecifier": "lld", "variations": $plural}}
            }
            """,
        )

        // When
        val differences = textDifferences(ENGLISH, android, ios)

        // Then
        assertEquals(emptyList(), differences)
        assertEquals(setOf("one", "other"), ios.getValue(NAME).keys)
    }

    /** 驗證 iOS 缺少一種語言的翻譯時算差異，不會當成只有 Android 有的文字 */
    @Test
    fun textDifferences_iOS沒有這種語言_算差異() {
        // Given
        val android = readResources("""<string name="$NAME">訂單</string>""")
        val ios = readStringCatalog(catalog(unit("Orders")), TRADITIONAL_CHINESE)

        // When
        val differences = textDifferences(TRADITIONAL_CHINESE, android, ios)

        // Then
        val missing = TextDifference(TRADITIONAL_CHINESE, NAME, "other", android = "訂單", ios = null)
        assertEquals(listOf(missing), differences)
    }

    /** 驗證 iOS 的文字和決定時不同之後，例外不再適用，要重新判斷 */
    @Test
    fun covers_iOS的文字改變_不再適用() {
        // Given
        val allowance = TextAllowance(ENGLISH, NAME, "one", ios = null, reason = "測試")
        val difference = TextDifference(ENGLISH, NAME, "one", android = "%s order", ios = null)

        // When
        val isCovered = allowance.covers(difference)
        val isCoveredAfterChange = allowance.covers(difference.copy(ios = "One order"))

        // Then
        assertTrue(isCovered)
        assertFalse(isCoveredAfterChange)
    }

    /**
     * 讀出測試用的字串資源
     *
     * @param resources `<resources>` 裡面的內容
     * @return 以資源名稱為鍵的文字
     */
    private fun readResources(resources: String): Map<String, QuantityTexts> =
        readLocalizedTexts("<resources>$resources</resources>".byteInputStream()).byQuantity()

    /**
     * 讀出測試用的 String Catalog
     *
     * @param english 英文的內容
     * @return 以資源名稱為鍵的英文文字
     */
    private fun readCatalog(english: String): Map<String, QuantityTexts> = readStringCatalog(catalog(english), ENGLISH)

    /**
     * 只有一個鍵的 String Catalog，對應的資源名稱是 [NAME]
     *
     * @param english 英文的內容
     * @return `.xcstrings` 的內容
     */
    private fun catalog(english: String): String =
        """{"strings": {"orders.list.label.orderCount": {"localizations": {"en": $english}}}}"""

    /**
     * String Catalog 的一則文字
     *
     * @param text 文字的內容
     * @return 一種語言或一個數量的內容
     */
    private fun unit(text: String): String = """{"stringUnit": {"state": "translated", "value": "$text"}}"""

    /** 比對的語言、下限與刻意不同的文字 */
    private companion object {

        /** 正體中文在 String Catalog 的寫法 */
        const val TRADITIONAL_CHINESE = "zh-Hant"

        /** 英文在 String Catalog 的寫法 */
        const val ENGLISH = "en"

        /** 測試用的資源名稱 */
        const val NAME = "orders_list_label_order_count"

        /**
         * 兩個平台同名文字的下限
         *
         * 訂下時有 509 則，AI 摘要與匯率各 13 則；即使只有其中一組的名稱整批對不起來，也會低於下限；
         * 真的移除文字而低於下限時再調低
         */
        const val MINIMUM_SHARED_NAMES = 497

        /** 刻意和 iOS 不同的文字 */
        val allowances: List<TextAllowance> = emptyList()
    }
}
